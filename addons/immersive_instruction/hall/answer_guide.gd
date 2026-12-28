class_name AnswerGuide
extends Node
## Takes the visitor to what an answer is about: a part of the machine is shown on its own, and a stop on
## the way to the socket is traced to. Add it ahead of whoever shows or says the answer: what changes on the
## way there must be over before they start.

var _disassembly: MachineDisassembly
var _mode := MachineEvents.Mode.TRACE
var _on_foot := false


func _init(disassembly: MachineDisassembly) -> void:
	_disassembly = disassembly


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)


func _show(id: StringName) -> void:
	if _disassembly.parts().any(func(part: MachinePart) -> bool: return part.id == id):
		if not _on_foot and _mode != MachineEvents.Mode.TAKE_APART:
			EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
		_disassembly.present(id)
		return
	_disassembly.present(&"")
	if not _on_foot:
		EventBus.emit(MachineEvents.StopAsked.new(id))


# An unsure answer offers a few, and the visitor has yet to say which.
func _on_answer_found(event: AskEvents.AnswerFound) -> void:
	if event.sure:
		_show(event.entries[0].id)


func _on_entry_picked(event: AskEvents.EntryPicked) -> void:
	_show(event.entry.id)


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	_mode = event.mode


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	_on_foot = event.on_foot
