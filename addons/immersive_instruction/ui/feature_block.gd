class_name FeatureBlock
extends PanelContainer
## The list shown at start of what works and what does not (AskEvents.FeatureChecked). Goes away by itself
## when all is well, and stays with the reason when it is not.

const SHOWN_WHEN_WELL := 8.0
const WORKS := Color(0.55, 0.9, 0.6)
const BROKEN := Color(1.0, 0.6, 0.45)
const EXPECTED := 4

var lines: Dictionary = {}

var _column := VBoxContainer.new()
var _failed := false


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.FeatureChecked, _on_feature_checked)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.FeatureChecked, _on_feature_checked)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(12.0, 12.0)
	custom_minimum_size.x = 380.0
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	margin.add_child(_column)


func _on_feature_checked(event: AskEvents.FeatureChecked) -> void:
	var line := Label.new()
	line.text = "%s: %s  %s" % [event.feature, "OK" if event.works else "no", event.detail]
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 14)
	line.add_theme_color_override("font_color", WORKS if event.works else BROKEN)
	_column.add_child(line)
	lines[event.feature] = line
	visible = true
	_failed = _failed or not event.works
	if lines.size() == EXPECTED and not _failed:
		get_tree().create_timer(SHOWN_WHEN_WELL).timeout.connect(hide)
