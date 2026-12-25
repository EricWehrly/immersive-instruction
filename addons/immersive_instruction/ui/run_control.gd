class_name MachineRunControl
extends VBoxContainer
## The panel's Pause / Run button (also the space bar) and the label of the drawing being shown.

var run_button := Button.new()
var caption_label := Label.new()

var _running := true


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.RunChanged, _on_run_changed)
	EventBus.subscribe(MachineEvents.WorkingsChanged, _on_workings_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.RunChanged, _on_run_changed)
	EventBus.unsubscribe(MachineEvents.WorkingsChanged, _on_workings_changed)


func _ready() -> void:
	run_button.text = "Pause  (space)"
	run_button.focus_mode = Control.FOCUS_NONE
	run_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	run_button.pressed.connect(_ask_toggle)
	add_child(run_button)
	caption_label.theme_type_variation = UiBaseTheme.NOTE
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_label.visible = false
	add_child(caption_label)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.keycode != KEY_SPACE or not key.pressed or key.echo or FreeFlyCamera.is_typing(get_viewport()):
		return
	get_viewport().set_input_as_handled()
	_ask_toggle()


func _ask_toggle() -> void:
	EventBus.emit(MachineEvents.RunAsked.new(not _running))


func _on_run_changed(event: MachineEvents.RunChanged) -> void:
	_running = event.running
	run_button.text = "Pause  (space)" if _running else "Run  (space)"


func _on_workings_changed(event: MachineEvents.WorkingsChanged) -> void:
	var lines := PackedStringArray()
	for caption in event.captions:
		lines.append("Drawing: " + caption)
	caption_label.text = "\n".join(lines)
	caption_label.visible = not lines.is_empty()
