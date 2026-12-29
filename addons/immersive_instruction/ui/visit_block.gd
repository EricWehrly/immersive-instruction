class_name VisitBlock
extends Control
## What is on screen while on foot: the three places, Leave, the keys, what was asked, the described part or
## answer, and the dot that shows the aim. Only raises MachineEvents and shows what they and AskEvents report.

const WIDTH := 360.0
const PLACE_LABELS := {MachineEvents.Place.HALL: "1 Hall", MachineEvents.Place.MAGNETS: "2 Magnets",
		MachineEvents.Place.CHAMBER: "3 Chamber"}
const PLACE_KEYS := {KEY_1: MachineEvents.Place.HALL, KEY_2: MachineEvents.Place.MAGNETS,
		KEY_3: MachineEvents.Place.CHAMBER}
const FLY_KEYS := "WASD fly   E up   Q down   Shift faster"
const WALK_KEYS := "WASD walk   Shift run   Ctrl crouch"
const OTHER_KEYS := "   click: what is that   Space pause   P pause voice   G ground   Esc frees the mouse   Backspace leave"

var place_buttons: Dictionary = {}
var leave_button := Button.new()
var grounded_check := CheckButton.new()
var keys_label := Label.new()
var part_title := Label.new()
var part_text := SpokenLabel.new()
var question_block := QuestionBlock.new()


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.subscribe(MachineEvents.GroundedAsked, _on_grounded_asked)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.EntryPicked, _on_entry_picked)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.unsubscribe(MachineEvents.GroundedAsked, _on_grounded_asked)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.EntryPicked, _on_entry_picked)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dot := ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.7)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -2.0
	dot.offset_top = -2.0
	dot.offset_right = 2.0
	dot.offset_bottom = 2.0
	add_child(dot)

	var block := PanelContainer.new()
	block.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	block.offset_left = -WIDTH - 12.0
	block.offset_right = -12.0
	block.offset_top = 12.0
	add_child(block)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	block.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for place: MachineEvents.Place in PLACE_LABELS:
		var button := Button.new()
		button.text = PLACE_LABELS[place]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_ask_place.bind(place))
		place_buttons[place] = button
		row.add_child(button)
	column.add_child(row)
	leave_button.text = "Leave"
	leave_button.focus_mode = Control.FOCUS_NONE
	leave_button.pressed.connect(_ask_leave)
	column.add_child(leave_button)
	grounded_check.text = "Feet on the ground"
	grounded_check.focus_mode = Control.FOCUS_NONE
	grounded_check.toggled.connect(_ask_grounded)
	column.add_child(grounded_check)
	keys_label.text = _keys(FLY_KEYS)
	keys_label.theme_type_variation = UiBaseTheme.NOTE
	keys_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys_label.add_theme_font_size_override("font_size", 13)
	column.add_child(keys_label)
	# Nothing to type in: the keys are for walking.
	question_block.edit.visible = false
	column.add_child(question_block)
	part_title.theme_type_variation = UiThemeBuilder.HEADING
	part_title.add_theme_font_size_override("font_size", 18)
	part_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(part_title)
	part_text.add_theme_font_size_override("normal_font_size", 14)
	column.add_child(part_text)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key == null or not key.pressed or key.echo or FreeFlyCamera.is_typing(get_viewport()):
		return
	if PLACE_KEYS.has(key.physical_keycode):
		_ask_place(PLACE_KEYS[key.physical_keycode])
	elif key.physical_keycode == KEY_BACKSPACE:
		_ask_leave()
	elif key.physical_keycode == KEY_G:
		_ask_grounded(not grounded_check.button_pressed)


func _ask_place(place: MachineEvents.Place) -> void:
	EventBus.emit(MachineEvents.VisitAsked.new(place))


func _ask_grounded(on: bool) -> void:
	EventBus.emit(MachineEvents.GroundedAsked.new(on))


func _on_grounded_asked(event: MachineEvents.GroundedAsked) -> void:
	grounded_check.set_pressed_no_signal(event.on)
	keys_label.text = _keys(WALK_KEYS if event.on else FLY_KEYS)


static func _keys(moving: String) -> String:
	return moving + OTHER_KEYS + ("   hold V: ask" if WhisperServer.available() else "")


func _ask_leave() -> void:
	EventBus.emit(MachineEvents.VisitEndAsked.new())


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	visible = event.on_foot
	for place: MachineEvents.Place in place_buttons:
		place_buttons[place].set_pressed_no_signal(place == event.place)


# Nothing selected leaves the block small, so the view stays open.
func _on_part_chosen(event: MachineEvents.PartChosen) -> void:
	var entry := KnowledgeEntry.load_entry(event.id) if event.id != &"" else null
	_show_entry(entry, entry.text if entry != null else "")


func _on_answer_found(event: AskEvents.AnswerFound) -> void:
	_show_entry(event.entries[0], event.entries[0].prose())


func _on_entry_picked(event: AskEvents.EntryPicked) -> void:
	_show_entry(event.entry, event.entry.prose())


func _show_entry(entry: KnowledgeEntry, words: String) -> void:
	part_title.visible = entry != null
	part_text.visible = entry != null
	part_title.text = entry.title if entry != null else ""
	part_text.said = words
