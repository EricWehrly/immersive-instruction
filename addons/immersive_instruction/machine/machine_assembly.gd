class_name MachineAssembly
extends Node
## The mode, and building a machine up one part at a time: the order, how many parts are in, and what that
## makes of each part in the disassembly (in, waiting outside, or not here yet).

var mode := MachineEvents.Mode.TRACE
var building: bool:
	get:
		return mode == MachineEvents.Mode.BUILD
## How many parts are in while building, the first included. Kept while taking apart and across designs.
var step := 1

var _disassembly: MachineDisassembly
var _order: Array[StringName] = []
# A click on foot only describes.
var _on_foot := false


func _init(disassembly: MachineDisassembly) -> void:
	_disassembly = disassembly


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.ModeAsked, _on_mode_asked)
	EventBus.subscribe(MachineEvents.StepAsked, _on_step_asked)
	EventBus.subscribe(MachineEvents.NextStepAsked, _on_next_step_asked)
	EventBus.subscribe(MachineEvents.StepBackAsked, _on_step_back_asked)
	EventBus.subscribe(InteractivePartActivated, _on_part_activated)
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.ModeAsked, _on_mode_asked)
	EventBus.unsubscribe(MachineEvents.StepAsked, _on_step_asked)
	EventBus.unsubscribe(MachineEvents.NextStepAsked, _on_next_step_asked)
	EventBus.unsubscribe(MachineEvents.StepBackAsked, _on_step_back_asked)
	EventBus.unsubscribe(InteractivePartActivated, _on_part_activated)
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)


## Call once the disassembly holds a new machine. Ids in `order` the machine lacks are skipped.
func set_machine(order: Array[StringName]) -> void:
	var here: Array = _disassembly.parts().map(func(part: MachinePart) -> StringName: return part.id)
	_order.assign(order.filter(func(id: StringName) -> bool: return id in here))
	step = clampi(step, 1, _order.size())
	_apply(true)


## The part that comes next, empty when there is none.
func waiting() -> StringName:
	return _order[step] if building and step < _order.size() else &""


func _apply(at_once: bool) -> void:
	_disassembly.click_toggles = mode == MachineEvents.Mode.TAKE_APART
	_disassembly.clear_at_rest = mode == MachineEvents.Mode.TAKE_APART
	_disassembly.put_together()
	var next := waiting()
	for part in _disassembly.parts():
		var appearing := not part.present
		_disassembly.set_present(part.id, not building or part.id == next or _order.find(part.id) < step)
		if part.id == next:
			_disassembly.set_out(next, true, at_once or appearing)
	if building:
		_disassembly.select(_order[step - 1])
	# Moves what was sent somewhere at once, so that whoever hears the event reads true positions.
	_disassembly.step(0.0)
	var in_order: Array[MachinePart] = []
	for id in _order:
		for part in _disassembly.parts():
			if part.id == id:
				in_order.append(part)
	EventBus.emit(MachineEvents.AssemblyChanged.new(mode, in_order, step, next))


func _go(to: int) -> void:
	if not building or to < 1 or to > _order.size():
		return
	step = to
	_apply(false)


func _on_mode_asked(event: MachineEvents.ModeAsked) -> void:
	if event.mode != mode:
		mode = event.mode
		_apply(false)


func _on_step_asked(event: MachineEvents.StepAsked) -> void:
	_go(event.step)


func _on_next_step_asked(_event: MachineEvents.NextStepAsked) -> void:
	_go(step + 1)


func _on_step_back_asked(_event: MachineEvents.StepBackAsked) -> void:
	_go(step - 1)


func _on_part_activated(event: InteractivePartActivated) -> void:
	if not _on_foot and event.part.id == waiting():
		_go(step + 1)


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	_on_foot = event.on_foot
