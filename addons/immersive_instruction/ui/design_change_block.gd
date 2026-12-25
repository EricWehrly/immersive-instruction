class_name DesignChangeBlock
extends VBoxContainer
## The panel's part for turning one design into another: which one to turn it into, what the last step
## swapped and why, on to the next and back.

var target_buttons: Dictionary = {}
var progress_label := Label.new()
var swapped_label := Label.new()
var reason_label := Label.new()
var size_label := Label.new()
var next_button := Button.new()
var back_button := Button.new()

var _to: StringName
var _is_last := false


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.SwapChanged, _on_swap_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.SwapChanged, _on_swap_changed)


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var heading := Label.new()
	heading.text = "Turn it into"
	add_child(heading)
	add_child(ExhibitPanel.choices(ExhibitPanel.VARIANT_LABELS, target_buttons, _ask_target))
	_text(progress_label).theme_type_variation = UiBaseTheme.NOTE
	_text(swapped_label).add_theme_font_size_override("font_size", 20)
	swapped_label.add_theme_color_override("font_color", ExhibitPanel.COLORS["accent"])
	_text(reason_label).add_theme_font_size_override("font_size", 16)
	_text(size_label).theme_type_variation = UiBaseTheme.NOTE
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.pressed.connect(_ask_next)
	add_child(next_button)
	back_button.text = "Back"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(_ask_back)
	add_child(back_button)


func _text(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label


func _ask_target(id: StringName) -> void:
	EventBus.emit(MachineEvents.SwapAsked.new(id))


# The mode first: the new machine then arrives ready to take apart, as if it had been picked directly.
func _ask_next() -> void:
	if not _is_last:
		EventBus.emit(MachineEvents.NextStepAsked.new())
		return
	var to := _to
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
	EventBus.emit(MachineEvents.VariantAsked.new(to))


func _ask_back() -> void:
	EventBus.emit(MachineEvents.StepBackAsked.new())


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	visible = event.mode == MachineEvents.Mode.CHANGE


func _on_swap_changed(event: MachineEvents.SwapChanged) -> void:
	var from_name: String = ExhibitPanel.VARIANT_LABELS[event.from]
	var to_name: String = ExhibitPanel.VARIANT_LABELS[event.to]
	_to = event.to
	_is_last = event.step == event.steps.size()
	for id: StringName in target_buttons:
		target_buttons[id].disabled = id == event.from
	ExhibitPanel.show_choice(target_buttons, event.to)
	progress_label.text = "Step %d of %d, from %s to %s" % [event.step, event.steps.size(), from_name, to_name]
	reason_label.visible = event.step > 0
	if event.step == 0:
		swapped_label.text = "Swap one part at a time and see what changes, and why."
	else:
		var last: DesignDiffStep = event.steps[event.step - 1]
		swapped_label.text = _swapped(last)
		reason_label.text = last.text
	size_label.visible = not is_equal_approx(event.scale, 1.0)
	if event.scale > 1.0:
		size_label.text = "To match in size, the %s parts are drawn %.1f times too big." % [to_name, event.scale]
	else:
		size_label.text = "To match in size, the %s parts are drawn %.1f times too small." % [to_name, 1.0 / event.scale]
	next_button.text = "Take the %s machine apart" % to_name
	if not _is_last:
		var next: DesignDiffStep = event.steps[event.step]
		next_button.text = "Next: %s" % _title(next.leaves if next.leaves != &"" else next.arrives)
	back_button.disabled = event.step == 0


static func _swapped(step: DesignDiffStep) -> String:
	if step.arrives == &"":
		return "%s: out" % _title(step.leaves)
	if step.leaves == &"":
		return "%s: in" % _title(step.arrives)
	if step.leaves == step.arrives:
		return "%s: swapped" % _title(step.leaves)
	return "%s out, %s in" % [_title(step.leaves), _title(step.arrives).to_lower()]


static func _title(id: StringName) -> String:
	return KnowledgeEntry.load_entry(id).title
