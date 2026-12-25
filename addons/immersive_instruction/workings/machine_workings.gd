class_name MachineWorkings
extends Node3D
## The current machine's workings: draws those asked for, fading in and out, while their part is home.

const FADE_RATE := 6.0
## A part further out than this (0 home, 1 fully out) is not drawn working.
const HOME := 0.05
const SETTLED := 0.005

var _workings: Array[PartWorking] = []
var _machine: MachineDisassembly
var _asked: Array[StringName] = []
var _eases: Dictionary = {}
var _shown: Array[StringName] = []


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)


## Takes over the workings of a machine `of` has just been given.
func set_machine(workings: Array[PartWorking], of: MachineDisassembly) -> void:
	for working in _workings:
		remove_child(working)
		working.queue_free()
	_workings = workings
	_machine = of
	_eases.clear()
	for working in _workings:
		add_child(working)
		working.set_strength(0.0)
		working.set_cutaway(of.cutaway)
		_eases[working.part_id] = MotionEase.new()


func show_for(ids: Array[StringName]) -> void:
	_asked.assign(ids)


func workings() -> Array[PartWorking]:
	return _workings


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var shown: Array[StringName] = []
	var captions := PackedStringArray()
	for working in _workings:
		var wanted := working.part_id in _asked and _is_ready(working)
		if wanted:
			shown.append(working.part_id)
			captions.append(working.caption)
		var target := 1.0 if wanted else 0.0
		if working.strength == target:
			continue
		var ease_state: MotionEase = _eases[working.part_id]
		var next: float = ease_state.toward(working.strength, target, FADE_RATE, delta)
		if absf(next - target) < SETTLED:
			ease_state.reset()
			next = target
		working.set_strength(next)
	if shown != _shown:
		_shown = shown
		EventBus.emit(MachineEvents.WorkingsChanged.new(shown, captions))


func _is_ready(working: PartWorking) -> bool:
	if working.drawn_on != null:
		return working.drawn_on.is_visible_in_tree()
	return _is_home(working.part_id) and working.needs.all(_is_home)


func _is_home(part_id: StringName) -> bool:
	for part in _machine.parts():
		if part.id == part_id:
			return part.visible and _machine.progress_of(part_id) <= HOME
	return false


func _on_disassembly_changed(event: MachineEvents.DisassemblyChanged) -> void:
	for working in _workings:
		working.set_cutaway(event.cutaway)
