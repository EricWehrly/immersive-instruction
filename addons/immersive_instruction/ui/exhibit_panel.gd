class_name ExhibitPanel
extends CanvasLayer
## The side panel: mode and design, the power trace, the build steps or the take-apart controls with the
## design's numbers, the entry of the selected part or of the last answer, and the box to ask in. It only
## raises MachineEvents and shows what MachineEvents and AskEvents report.

const WIDTH := 440.0
const COLORS := {
	"panel": Color(0.055, 0.065, 0.085, 0.92),
	"panel_alt": Color(0.11, 0.13, 0.17),
	"border": Color(0.22, 0.26, 0.33),
	"text": Color(0.9, 0.92, 0.95),
	"text_dim": Color(0.58, 0.63, 0.72),
	"accent": Color(0.55, 0.75, 1.0),
	"accent_text": Color(0.04, 0.06, 0.1),
	"hover": Color(0.16, 0.19, 0.25),
	"disabled": Color(0.4, 0.43, 0.48),
}
const VARIANT_LABELS := {&"iter": "ITER", &"sparc": "SPARC", &"spherical": "Spherical",
	&"fission": "Fission"}
const MODE_LABELS := {
	MachineEvents.Mode.TRACE: "Trace power",
	MachineEvents.Mode.BUILD: "Build",
	MachineEvents.Mode.TAKE_APART: "Take apart",
	MachineEvents.Mode.CHANGE: "Change",
	MachineEvents.Mode.START: "Start up",
}
const LOOK_HINT := "Drag to look round, scroll to zoom."

var mode_buttons: Dictionary = {}
var variant_buttons: Dictionary = {}
var progress_label := Label.new()
var need_label := Label.new()
var carousel := PartCarousel.new()
var step_button := Button.new()
var whole_button := Button.new()
var spread_slider := HSlider.new()
var put_back_button := Button.new()
var cutaway_label := Label.new()
var cutaway_slider := HSlider.new()
var plant_check := CheckButton.new()
var trace_block := PowerTraceBlock.new()
var change_block := DesignChangeBlock.new()
var start_block := StartUpBlock.new()
var title_label := Label.new()
var part_title := Label.new()
var part_text := SpokenLabel.new()
var numbers := GridContainer.new()
var walk_button := Button.new()
var visit_block := VisitBlock.new()
var question_block := QuestionBlock.new()

var _design: MachineDesign
var _frame := PanelContainer.new()

var _part_scroll := ScrollContainer.new()
var _build_box := VBoxContainer.new()
var _numbers_rule := HSeparator.new()
var _hint := Label.new()
var _complete := false


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(MachineEvents.PartPresented, _on_part_presented)
	EventBus.subscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.subscribe(MachineEvents.PlantChanged, _on_plant_changed)
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.EntryPicked, _on_entry_picked)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(MachineEvents.PartPresented, _on_part_presented)
	EventBus.unsubscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.unsubscribe(MachineEvents.PlantChanged, _on_plant_changed)
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.EntryPicked, _on_entry_picked)


func _ready() -> void:
	var root := Control.new()
	root.theme = UiBaseTheme.build(COLORS)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(visit_block)
	root.add_child(FeatureBlock.new())
	_frame.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_frame.offset_left = -WIDTH
	# Without this the wheel falls through the panel and zooms the camera.
	_frame.mouse_force_pass_scroll_events = false
	root.add_child(_frame)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_frame.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(choices(MODE_LABELS, mode_buttons, _ask_mode))
	_heading(title_label, 26)
	column.add_child(title_label)
	column.add_child(choices(VARIANT_LABELS, variant_buttons, _ask_variant))
	walk_button.text = "Walk"
	walk_button.focus_mode = Control.FOCUS_NONE
	walk_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	walk_button.pressed.connect(_ask_walk)
	var places := HBoxContainer.new()
	places.add_child(walk_button)
	_set_up_check(plant_check, "Power plant", _ask_plant)
	places.add_child(plant_check)
	column.add_child(places)

	column.add_child(trace_block)
	column.add_child(change_block)
	column.add_child(start_block)
	_build_box.add_theme_constant_override("separation", 8)
	column.add_child(_build_box)
	progress_label.theme_type_variation = UiBaseTheme.NOTE
	_build_box.add_child(progress_label)
	need_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	need_label.add_theme_font_size_override("font_size", 20)
	need_label.add_theme_color_override("font_color", COLORS["accent"])
	_build_box.add_child(need_label)
	step_button.text = "Take it apart"
	step_button.focus_mode = Control.FOCUS_NONE
	_build_box.add_child(carousel)
	step_button.pressed.connect(_ask_take_apart)
	_build_box.add_child(step_button)
	var story := Label.new()
	story.text = "This order tells the story. The real one goes together differently."
	story.theme_type_variation = UiBaseTheme.NOTE
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_box.add_child(story)

	spread_slider.max_value = 1.0
	spread_slider.step = 0.001
	spread_slider.focus_mode = Control.FOCUS_NONE
	spread_slider.custom_minimum_size.y = 24.0
	spread_slider.value_changed.connect(_ask_spread)
	column.add_child(spread_slider)
	var actions := HBoxContainer.new()
	put_back_button.text = "Put it back together"
	put_back_button.focus_mode = Control.FOCUS_NONE
	put_back_button.pressed.connect(_ask_put_back)
	actions.add_child(put_back_button)
	cutaway_label.theme_type_variation = UiBaseTheme.NOTE
	column.add_child(cutaway_label)
	cutaway_slider.max_value = 100.0
	cutaway_slider.step = 1.0
	cutaway_slider.focus_mode = Control.FOCUS_NONE
	cutaway_slider.custom_minimum_size.y = 24.0
	cutaway_slider.value_changed.connect(_ask_cutaway)
	column.add_child(cutaway_slider)
	column.add_child(actions)
	column.add_child(MachineRunControl.new())

	column.add_child(_numbers_rule)
	numbers.columns = 2
	numbers.add_theme_constant_override("h_separation", 18)
	column.add_child(numbers)
	column.add_child(HSeparator.new())

	_heading(part_title, 20)
	column.add_child(part_title)
	whole_button.text = "Show the whole machine"
	whole_button.focus_mode = Control.FOCUS_NONE
	whole_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	whole_button.visible = false
	whole_button.pressed.connect(_ask_whole)
	column.add_child(whole_button)
	_part_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_part_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_part_scroll)
	part_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	part_text.add_theme_font_size_override("normal_font_size", 16)
	part_text.add_theme_color_override("default_color", COLORS["text"])
	_part_scroll.add_child(part_text)
	column.add_child(question_block)
	_hint.theme_type_variation = UiBaseTheme.NOTE
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)


## A row of buttons of which one is down, one for each key of `labels`, kept in `into`.
static func choices(labels: Dictionary, into: Dictionary, ask: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for key: Variant in labels:
		var button := Button.new()
		button.text = labels[key]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(ask.bind(key))
		into[key] = button
		row.add_child(button)
	return row


# set_pressed_no_signal does not release the rest of a ButtonGroup.
static func show_choice(buttons: Dictionary, chosen: Variant) -> void:
	for key: Variant in buttons:
		buttons[key].set_pressed_no_signal(key == chosen)


func _set_up_check(check: CheckButton, label: String, ask: Callable) -> void:
	check.text = label
	check.focus_mode = Control.FOCUS_NONE
	# The theme fills a pressed button with the accent, under text of nearly the same colour.
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		check.add_theme_color_override(state, COLORS["accent_text"])
	check.toggled.connect(ask)


func _heading(label: Label, size: int) -> void:
	label.theme_type_variation = UiThemeBuilder.HEADING
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _ask_mode(mode: MachineEvents.Mode) -> void:
	EventBus.emit(MachineEvents.ModeAsked.new(mode))


func _ask_plant(on: bool) -> void:
	EventBus.emit(MachineEvents.PlantAsked.new(on))


func _on_plant_changed(event: MachineEvents.PlantChanged) -> void:
	plant_check.set_pressed_no_signal(event.shown)


func _ask_walk() -> void:
	EventBus.emit(MachineEvents.VisitAsked.new(MachineEvents.Place.HALL))


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	_frame.visible = not event.on_foot


func _ask_take_apart() -> void:
	_ask_mode(MachineEvents.Mode.TAKE_APART)


func _ask_variant(variant: StringName) -> void:
	EventBus.emit(MachineEvents.VariantAsked.new(variant))


func _ask_spread(value: float) -> void:
	EventBus.emit(MachineEvents.SpreadAsked.new(value))


func _ask_put_back() -> void:
	EventBus.emit(MachineEvents.PutBackAsked.new())


func _ask_cutaway(percent: float) -> void:
	EventBus.emit(MachineEvents.CutawayAsked.new(percent / 100.0))


func _on_exhibit_shown(event: MachineEvents.ExhibitShown) -> void:
	_design = event.design
	title_label.text = _design.spec.title
	show_choice(variant_buttons, _design.id)
	walk_button.tooltip_text = "" if _design.can_walk else "Only the tokamaks can be walked through so far."
	for child in numbers.get_children():
		numbers.remove_child(child)
		child.queue_free()
	for row in _design.spec.key_numbers():
		var label := Label.new()
		label.text = row["label"]
		label.theme_type_variation = UiBaseTheme.NOTE
		label.add_theme_font_size_override("font_size", 15)
		numbers.add_child(label)
		var value := Label.new()
		value.text = row["value"] + ("  (estimated)" if row["estimated"] else "")
		numbers.add_child(value)


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	var building := event.mode == MachineEvents.Mode.BUILD
	var apart := event.mode == MachineEvents.Mode.TAKE_APART
	var starting := event.mode == MachineEvents.Mode.START
	show_choice(mode_buttons, event.mode)
	walk_button.disabled = event.mode == MachineEvents.Mode.CHANGE or not _design.can_walk
	_build_box.visible = building
	for control: Control in [spread_slider, put_back_button, _numbers_rule, numbers]:
		control.visible = apart
	cutaway_label.visible = event.mode != MachineEvents.Mode.TRACE
	cutaway_slider.visible = cutaway_label.visible
	# A start-up always has the plant there.
	plant_check.visible = cutaway_label.visible and not starting
	_hint.text = LOOK_HINT
	if apart:
		_hint.text = "Click a part to pull it out. " + LOOK_HINT
	elif starting:
		_hint.text = "Flip the switches in order. " + LOOK_HINT
	_complete = event.waiting == &""
	progress_label.text = "%d of %d parts in" % [event.step, event.total]
	if not building:
		return
	carousel.show_step(event.parts, event.step, COLORS["accent"])
	step_button.visible = _complete
	if _complete:
		need_label.text = "The machine is complete."
		return
	_hint.text = "Turn the cards, or click the waiting part to put it in. " + LOOK_HINT
	var next := KnowledgeEntry.load_entry(event.waiting)
	need_label.text = next.need
	# With one part in there is no problem yet to have solved: its own line opens the story.
	if event.step == 1:
		need_label.text = "%s\n\n%s" % [KnowledgeEntry.load_entry(_design.heart).need, next.need]


func _ask_whole() -> void:
	EventBus.emit(MachineEvents.PresentAsked.new(&""))


func _on_part_presented(event: MachineEvents.PartPresented) -> void:
	whole_button.visible = event.id != &""


func _on_part_chosen(event: MachineEvents.PartChosen) -> void:
	var id := event.id if event.id != &"" else _design.whole
	var entry := KnowledgeEntry.load_entry(id)
	if entry != null:
		_show_entry(entry)
		return
	part_title.text = String(id)
	part_text.said = ""


func _on_answer_found(event: AskEvents.AnswerFound) -> void:
	_show_entry(event.entries[0])


func _on_entry_picked(event: AskEvents.EntryPicked) -> void:
	_show_entry(event.entry)


func _show_entry(entry: KnowledgeEntry) -> void:
	part_title.text = entry.title
	part_text.said = entry.prose()
	_part_scroll.scroll_vertical = 0


func _on_disassembly_changed(event: MachineEvents.DisassemblyChanged) -> void:
	spread_slider.set_value_no_signal(event.spread)
	cutaway_slider.set_value_no_signal(event.front * 100.0)
	cutaway_label.text = "Front of the machine drawn at %d%%" % roundi(event.front * 100.0)
