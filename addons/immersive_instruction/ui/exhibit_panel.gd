class_name ExhibitPanel
extends CanvasLayer
## The side panel: design, take-apart controls, the current design's numbers and the selected part's
## text. It only raises MachineEvents and shows what MachineEvents report.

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
const VARIANT_LABELS := {&"iter": "ITER", &"sparc": "SPARC", &"spherical": "Spherical"}
## Shown while nothing is selected.
const WHOLE_MACHINE := &"tokamak"

var variant_buttons: Dictionary = {}
var spread_slider := HSlider.new()
var put_back_button := Button.new()
var cutaway_check := CheckButton.new()
var title_label := Label.new()
var part_title := Label.new()
var part_text := Label.new()
var numbers := GridContainer.new()

var _part_scroll := ScrollContainer.new()


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(MachineEvents.DisassemblyChanged, _on_disassembly_changed)


func _ready() -> void:
	var root := Control.new()
	root.theme = UiBaseTheme.build(COLORS)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	frame.offset_left = -WIDTH
	# Without this the wheel falls through the panel and zooms the camera.
	frame.mouse_force_pass_scroll_events = false
	root.add_child(frame)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	frame.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	_heading(title_label, 26)
	column.add_child(title_label)

	var designs := HBoxContainer.new()
	var group := ButtonGroup.new()
	for variant: StringName in TokamakSpec.VARIANTS:
		var button := Button.new()
		button.text = VARIANT_LABELS[variant]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_ask_variant.bind(variant))
		variant_buttons[variant] = button
		designs.add_child(button)
	column.add_child(designs)

	var label := Label.new()
	label.text = "Take it apart"
	label.theme_type_variation = UiBaseTheme.NOTE
	column.add_child(label)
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
	cutaway_check.text = "Cut away the front"
	cutaway_check.focus_mode = Control.FOCUS_NONE
	# The theme fills a pressed button with the accent, under text of nearly the same colour.
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		cutaway_check.add_theme_color_override(state, COLORS["accent_text"])
	cutaway_check.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	cutaway_check.toggled.connect(_ask_cutaway)
	actions.add_child(cutaway_check)
	column.add_child(actions)
	column.add_child(MachineRunControl.new())

	column.add_child(HSeparator.new())
	numbers.columns = 2
	numbers.add_theme_constant_override("h_separation", 18)
	column.add_child(numbers)
	column.add_child(HSeparator.new())

	_heading(part_title, 20)
	column.add_child(part_title)
	_part_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_part_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_part_scroll)
	part_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	part_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	part_text.add_theme_font_size_override("font_size", 16)
	_part_scroll.add_child(part_text)
	var hint := Label.new()
	hint.text = "Click a part to pull it out. Drag to look round, scroll to zoom."
	hint.theme_type_variation = UiBaseTheme.NOTE
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)


func _heading(label: Label, size: int) -> void:
	label.theme_type_variation = UiThemeBuilder.HEADING
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _ask_variant(variant: StringName) -> void:
	EventBus.emit(MachineEvents.VariantAsked.new(variant))


func _ask_spread(value: float) -> void:
	EventBus.emit(MachineEvents.SpreadAsked.new(value))


func _ask_put_back() -> void:
	EventBus.emit(MachineEvents.PutBackAsked.new())


func _ask_cutaway(on: bool) -> void:
	EventBus.emit(MachineEvents.CutawayAsked.new(on))


func _on_exhibit_shown(event: MachineEvents.ExhibitShown) -> void:
	title_label.text = event.title
	# set_pressed_no_signal does not release the rest of a ButtonGroup.
	for variant: StringName in variant_buttons:
		variant_buttons[variant].set_pressed_no_signal(variant == event.variant)
	for child in numbers.get_children():
		numbers.remove_child(child)
		child.queue_free()
	for row in event.numbers:
		var label := Label.new()
		label.text = row["label"]
		label.theme_type_variation = UiBaseTheme.NOTE
		label.add_theme_font_size_override("font_size", 15)
		numbers.add_child(label)
		var value := Label.new()
		value.text = row["value"] + ("  (estimated)" if row["estimated"] else "")
		numbers.add_child(value)


func _on_part_chosen(event: MachineEvents.PartChosen) -> void:
	var id := event.id if event.id != &"" else WHOLE_MACHINE
	var entry := KnowledgeEntry.load_entry(id)
	part_title.text = entry.title if entry != null else String(id)
	part_text.text = entry.text if entry != null else ""
	_part_scroll.scroll_vertical = 0


func _on_disassembly_changed(event: MachineEvents.DisassemblyChanged) -> void:
	spread_slider.set_value_no_signal(event.spread)
	cutaway_check.set_pressed_no_signal(event.cutaway)
