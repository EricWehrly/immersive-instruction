class_name PowerTraceBlock
extends VBoxContainer
## The panel's part for following the power: which stop, what it leaves open, on to the next and back, and
## at the socket what else the monitor can measure.

const BUILD_IT := "Build the machine"
const IMAGINED := "A power plant would add this"
## Short enough for three in a row. The monitor itself gives each its full name.
const SOURCE_LABELS := {
	&"socket": "Wall socket", &"diesel": "Diesel engine", &"sparc": "SPARC", &"iter": "ITER",
	&"arc": "ARC", &"fission": "Fission plant", &"hoover": "Hoover Dam", &"aa": "AA battery",
	&"uranium_pellet": "Uranium pellet", &"fusion_gram": "Fusion fuel, 1 g", &"spherical": "Spherical",
}

var progress_label := Label.new()
var imagined_label := Label.new()
var question_label := Label.new()
var next_button := Button.new()
var back_button := Button.new()
var source_buttons: Dictionary = {}

var _socket_box := VBoxContainer.new()
var _is_last := false


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.TraceStopChanged, _on_trace_stop_changed)
	EventBus.subscribe(MachineEvents.SourceChanged, _on_source_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.TraceStopChanged, _on_trace_stop_changed)
	EventBus.unsubscribe(MachineEvents.SourceChanged, _on_source_changed)


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_note(progress_label, self)
	imagined_label.text = IMAGINED
	_note(imagined_label, self)
	question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question_label.add_theme_font_size_override("font_size", 20)
	question_label.add_theme_color_override("font_color", ExhibitPanel.COLORS["accent"])
	add_child(question_label)
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.pressed.connect(_ask_next)
	add_child(next_button)
	back_button.text = "Back"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(_ask_back)
	add_child(back_button)

	_socket_box.add_theme_constant_override("separation", 8)
	add_child(_socket_box)
	var story := Label.new()
	story.text = "Fission plants power sockets every day. No fusion machine has yet. The transformers and the grid are left out."
	_note(story, _socket_box)
	var heading := Label.new()
	heading.text = "Compare on the monitor"
	_socket_box.add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 3
	_socket_box.add_child(grid)
	var group := ButtonGroup.new()
	for source in EnergySource.all():
		var button := Button.new()
		button.text = SOURCE_LABELS[source.id]
		button.tooltip_text = source.title
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_ask_source.bind(source.id))
		source_buttons[source.id] = button
		grid.add_child(button)


func _note(label: Label, into: Control) -> void:
	label.theme_type_variation = UiBaseTheme.NOTE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	into.add_child(label)


func _ask_next() -> void:
	if _is_last:
		EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.BUILD))
	else:
		EventBus.emit(MachineEvents.NextStepAsked.new())


func _ask_back() -> void:
	EventBus.emit(MachineEvents.StepBackAsked.new())


func _ask_source(id: StringName) -> void:
	EventBus.emit(MachineEvents.SourceAsked.new(id))


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	visible = event.mode == MachineEvents.Mode.TRACE


func _on_trace_stop_changed(event: MachineEvents.TraceStopChanged) -> void:
	_is_last = event.next == &""
	progress_label.text = "Stop %d of %d, following the power back" % [event.index + 1, event.total]
	imagined_label.visible = event.imagined
	question_label.text = event.question
	next_button.text = BUILD_IT if _is_last else "Next: %s" % KnowledgeEntry.load_entry(event.next).title
	back_button.disabled = event.index == 0
	_socket_box.visible = event.index == 0


# set_pressed_no_signal does not release the rest of a ButtonGroup.
func _on_source_changed(event: MachineEvents.SourceChanged) -> void:
	for id: StringName in source_buttons:
		source_buttons[id].set_pressed_no_signal(id == event.id)
