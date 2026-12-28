class_name StartUpBlock
extends VBoxContainer
## The panel's start-up switches, a button down for each one on, and what the last one did.

## How faint a switch is while it waits for those before it.
const WAITING := 0.55

var buttons: Array[Button] = []
var says_label := Label.new()


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.StartUpChanged, _on_start_up_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.StartUpChanged, _on_start_up_changed)


func _ready() -> void:
	visible = false
	add_theme_constant_override("separation", 8)
	var grid := GridContainer.new()
	grid.columns = 2
	add_child(grid)
	for i in StartUp.SWITCHES.size():
		var button := Button.new()
		button.text = "%d  %s" % [i + 1, StartUp.SWITCHES[i]["name"]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_ask.bind(i))
		buttons.append(button)
		grid.add_child(button)
	says_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	says_label.add_theme_font_size_override("font_size", 18)
	says_label.add_theme_color_override("font_color", ExhibitPanel.COLORS["accent"])
	add_child(says_label)


func _ask(index: int) -> void:
	EventBus.emit(MachineEvents.SwitchAsked.new(index))


func _on_start_up_changed(event: MachineEvents.StartUpChanged) -> void:
	visible = event.active
	says_label.text = event.says
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i < event.level)
		buttons[i].disabled = not event.available
		buttons[i].modulate.a = WAITING if i > event.level else 1.0
