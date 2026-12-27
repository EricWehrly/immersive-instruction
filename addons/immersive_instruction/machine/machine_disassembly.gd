class_name MachineDisassembly
extends Node
## How far apart a machine is, and which part is selected. Parts arrive outside-in: each takes its own
## overlapping slice of the 0..1 spread, and a part can be out on its own as well, or not there at all.

const STAGE_LENGTH := 0.28
const SPREAD_RATE := 5.0
const TOGGLE_RATE := 3.5
const SETTLED := 0.0005

var spread_asked := 0.0
var cutaway := false
var selected: StringName = &""
## Whether clicking a part pulls it out or puts it back, as well as selecting it.
var click_toggles := true
## Whether what a part passes through stays clear while that part rests outside, or only as it goes by.
var clear_at_rest := true

var _parts: Array[MachinePart] = []
var _spread := 0.0
var _spread_ease := MotionEase.new()
var _out: Dictionary = {}
var _out_value: Dictionary = {}
var _out_ease: Dictionary = {}
var _highlight: Material
## The part being talked about, which glows in place of the selected one while it is.
var _spoken := &""


func _init(highlight: Material = null) -> void:
	_highlight = highlight


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.SpreadAsked, _on_spread_asked)
	EventBus.subscribe(MachineEvents.PutBackAsked, _on_put_back_asked)
	EventBus.subscribe(MachineEvents.CutawayAsked, _on_cutaway_asked)
	EventBus.subscribe(InteractivePartActivated, _on_part_activated)
	EventBus.subscribe(MachineEvents.PartSpokenOf, _on_part_spoken_of)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.SpreadAsked, _on_spread_asked)
	EventBus.unsubscribe(MachineEvents.PutBackAsked, _on_put_back_asked)
	EventBus.unsubscribe(MachineEvents.CutawayAsked, _on_cutaway_asked)
	EventBus.unsubscribe(InteractivePartActivated, _on_part_activated)
	EventBus.unsubscribe(MachineEvents.PartSpokenOf, _on_part_spoken_of)


## Takes over a freshly built, assembled machine.
func set_machine(parts: Array[MachinePart], cut: bool) -> void:
	_parts = parts
	spread_asked = 0.0
	_spread = 0.0
	_spread_ease.reset()
	_out.clear()
	_out_value.clear()
	_out_ease.clear()
	for part in _parts:
		_out[part.id] = false
		_out_value[part.id] = 0.0
		_out_ease[part.id] = MotionEase.new()
	selected = &""
	_spoken = &""
	click_toggles = true
	_set_cutaway(cut)
	EventBus.emit(MachineEvents.DisassemblyChanged.new(spread_asked, cutaway))
	EventBus.emit(MachineEvents.PartChosen.new(selected))


func parts() -> Array[MachinePart]:
	return _parts


## 0 home, 1 fully out.
func progress_of(part_id: StringName) -> float:
	var index := 0
	var moving := _moving_parts()
	for i in moving.size():
		if moving[i].id == part_id:
			index = i
			return maxf(stage_progress(_spread, index, moving.size()), _out_value[part_id])
	return 0.0


static func stage_progress(spread: float, index: int, stage_count: int) -> float:
	var start := 0.0 if stage_count < 2 else index * (1.0 - STAGE_LENGTH) / (stage_count - 1)
	return smoothstep(start, start + STAGE_LENGTH, spread)


## Every part home and none selected. The cutaway stays as it is.
func put_together() -> void:
	spread_asked = 0.0
	for part in _parts:
		_out[part.id] = false
	select(&"")
	EventBus.emit(MachineEvents.DisassemblyChanged.new(spread_asked, cutaway))


## Takes one part out on its own, or brings it home. `at_once` skips the travel.
func set_out(part_id: StringName, out: bool, at_once: bool = false) -> void:
	_out[part_id] = out
	if at_once:
		_out_value[part_id] = 1.0 if out else 0.0
		_out_ease[part_id].reset()


## An absent part is also sent home, so it arrives from wherever it is next put.
func set_present(part_id: StringName, on: bool) -> void:
	for part in _parts:
		if part.id == part_id:
			part.set_present(on)
	if not on:
		set_out(part_id, false, true)


func select(part_id: StringName) -> void:
	selected = part_id
	_glow()
	EventBus.emit(MachineEvents.PartChosen.new(selected))


## How the machine is shown now, for `restore`.
func state() -> Dictionary:
	var present: Dictionary = {}
	for part in _parts:
		present[part.id] = part.present
	return {"spread": spread_asked, "out": _out.duplicate(), "present": present, "selected": selected,
			"click_toggles": click_toggles}


## The finished machine at once: every part there and home, none selected, clicks only selecting.
func show_finished() -> void:
	for part in _parts:
		set_present(part.id, true)
	click_toggles = false
	_snap(0.0, {})
	select(&"")


func restore(saved: Dictionary) -> void:
	for part in _parts:
		set_present(part.id, saved["present"][part.id])
	click_toggles = saved["click_toggles"]
	_snap(saved["spread"], saved["out"])
	select(saved["selected"])


func is_settled() -> bool:
	if _spread != spread_asked:
		return false
	for part in _parts:
		if _out_value[part.id] != (1.0 if _out[part.id] else 0.0):
			return false
	return true


func step(delta: float) -> void:
	_spread = _approach(_spread_ease, _spread, spread_asked, SPREAD_RATE, delta)
	for part in _parts:
		var target := 1.0 if _out[part.id] else 0.0
		var was: float = _out_value[part.id]
		_out_value[part.id] = _approach(_out_ease[part.id], was, target, TOGGLE_RATE, delta)
		if (was == 0.0) != (_out_value[part.id] == 0.0) and part.can_move():
			EventBus.emit(MachineEvents.PartMoved.new(part, was != 0.0))
	for part in _parts:
		part.set_progress(progress_of(part.id))
		part.set_ghost(_ghost_of(part.id))


## The boxes of every part that is there.
func boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for part in _parts:
		if part.present:
			out.append_array(part.boxes())
	return out


func _process(delta: float) -> void:
	step(delta)


func _glow() -> void:
	var lit := _spoken if _spoken != &"" else selected
	for part in _parts:
		part.set_highlight(_highlight if part.id == lit else null)


func _on_part_spoken_of(event: MachineEvents.PartSpokenOf) -> void:
	_spoken = event.id
	_glow()


# Puts everything where it is asked to be without the travel.
func _snap(spread: float, out: Dictionary) -> void:
	spread_asked = spread
	_spread = spread
	_spread_ease.reset()
	for part in _parts:
		set_out(part.id, out.get(part.id, false), true)
	step(0.0)
	EventBus.emit(MachineEvents.DisassemblyChanged.new(spread_asked, cutaway))


func _approach(ease_state: MotionEase, current: float, target: float, rate: float, delta: float) -> float:
	var next: float = ease_state.toward(current, target, rate, delta)
	if absf(next - target) < SETTLED:
		ease_state.reset()
		return target
	return next


# How far a part must fade so that one pulled out through it, on its own, can be seen.
func _ghost_of(part_id: StringName) -> float:
	var out := 0.0
	for part in _parts:
		if part_id in part.passes_through:
			var value: float = _out_value[part.id]
			out = maxf(out, value if clear_at_rest else 1.0 - pow(2.0 * value - 1.0, 4.0))
	return out * (1.0 - progress_of(part_id)) if out > 0.0 else 0.0


# A part that goes nowhere (the plasma) takes no slice of the spread.
func _moving_parts() -> Array[MachinePart]:
	return _parts.filter(func(part: MachinePart) -> bool: return part.can_move())


func _set_cutaway(on: bool) -> void:
	cutaway = on
	for part in _parts:
		part.set_cutaway(on)


func _on_spread_asked(event: MachineEvents.SpreadAsked) -> void:
	spread_asked = clampf(event.spread, 0.0, 1.0)
	EventBus.emit(MachineEvents.DisassemblyChanged.new(spread_asked, cutaway))


func _on_put_back_asked(_event: MachineEvents.PutBackAsked) -> void:
	_set_cutaway(false)
	put_together()


func _on_cutaway_asked(event: MachineEvents.CutawayAsked) -> void:
	_set_cutaway(event.on)
	EventBus.emit(MachineEvents.DisassemblyChanged.new(spread_asked, cutaway))


func _on_part_activated(event: InteractivePartActivated) -> void:
	var part := event.part as MachinePart
	if part != null and part.get_parent() is MachinePart:
		part = part.get_parent()
	if part not in _parts:
		# Something else in the hall, or a second machine's part: it has a text to show, and nowhere to go.
		select(event.part.id)
		return
	if not part.present:
		return
	if click_toggles:
		set_out(part.id, not _out[part.id])
	select(part.id)
