class_name MachineChange
extends Node
## Turns the machine on show into another design one part at a time, while the mode is CHANGE: builds the
## second machine, steps the DesignSwap between the two, and drops both when the mode ends. MachineAssembly
## puts the first machine's own parts back as the next mode begins.

## What holds the parts while they change, null when nothing is changing.
var swap: DesignSwap

var _into: Node3D
var _disassembly: MachineDisassembly
var _machine: Node3D
var _design: MachineDesign
var _target: StringName
var _steps: Array[DesignDiffStep] = []
var _done := 0
var _active := false
var _at_true_size := false
var _yard := MachineYard.new()


## `into` is where the first machine stands, and the second is built.
func _init(into: Node3D, disassembly: MachineDisassembly) -> void:
	_into = into
	_disassembly = disassembly


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.SwapAsked, _on_swap_asked)
	EventBus.subscribe(MachineEvents.NextStepAsked, _on_next_step_asked)
	EventBus.subscribe(MachineEvents.StepBackAsked, _on_step_back_asked)
	EventBus.subscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.SwapAsked, _on_swap_asked)
	EventBus.unsubscribe(MachineEvents.NextStepAsked, _on_next_step_asked)
	EventBus.unsubscribe(MachineEvents.StepBackAsked, _on_step_back_asked)
	EventBus.unsubscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)
	_yard.close()


## Takes over a freshly built machine as the one to change. Call before its parts go to the disassembly.
func set_machine(machine: Node3D, design: MachineDesign) -> void:
	_drop()
	_machine = machine
	_design = design
	_target = &"iter" if design.id in [&"spherical", DesignDiff.FISSION] else &"spherical"


func _process(_delta: float) -> void:
	if not _active:
		return
	if swap == null:
		# Parts still on their way home from the last mode belong to the disassembly until they arrive.
		var second := _yard.collect() as Node3D if _disassembly.is_settled() else null
		if second != null:
			_begin(second)
	elif _done == _steps.size() and not _at_true_size and swap.is_settled():
		_at_true_size = true
		swap.settle_true_size()
		_report()


func _start() -> void:
	if swap != null:
		_drop()
		_disassembly.show_finished()
	_steps = DesignDiff.between(_design.id, _target)
	_done = 0
	_at_true_size = false
	var id := _target
	_yard.ask(id, func() -> Node3D: return MachineDesign.of(id).build())
	_report()


func _begin(second: Node3D) -> void:
	# It writes every part's place each frame, and would fight the swap for them.
	_disassembly.set_process(false)
	swap = DesignSwap.new()
	_into.add_child(swap)
	swap.make(_machine, second, _steps)
	swap.set_cutaway(_disassembly.cutaway)
	swap.set_step(_done)
	_report()


func _drop() -> void:
	if swap == null:
		return
	_into.remove_child(swap)
	swap.queue_free()
	swap = null
	_disassembly.set_process(true)


func _go(count: int) -> void:
	count = clampi(count, 0, _steps.size())
	if not _active or count == _done:
		return
	_done = count
	_at_true_size = false
	if swap != null:
		swap.set_step(_done)
	_disassembly.select(&"")
	_report()
	if _done > 0:
		var last := _steps[_done - 1]
		EventBus.emit(MachineEvents.PartChosen.new(last.arrives if last.arrives != &"" else last.leaves))


func _report() -> void:
	EventBus.emit(MachineEvents.SwapChanged.new(_design.id, _target, _done, _steps,
			swap.asked_scale() if swap != null else 1.0))


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	_active = event.mode == MachineEvents.Mode.CHANGE
	if _active:
		_start()
	else:
		_drop()


func _on_swap_asked(event: MachineEvents.SwapAsked) -> void:
	if event.to == _target or event.to == _design.id:
		return
	_target = event.to
	if _active:
		_start()


func _on_next_step_asked(_event: MachineEvents.NextStepAsked) -> void:
	_go(_done + 1)


func _on_step_back_asked(_event: MachineEvents.StepBackAsked) -> void:
	_go(_done - 1)


func _on_disassembly_changed(event: MachineEvents.DisassemblyChanged) -> void:
	if swap != null:
		swap.set_cutaway(event.cutaway)
