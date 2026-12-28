class_name SpokenLabel
extends RichTextLabel
## A text that lights up word by word while the voice says it. It follows AskEvents.WordSpoken by itself:
## set `said` to the words and they are lit when their turn comes. A click asks the voice to pause or go on;
## a drag takes it back or forward to the word under the mouse.

const NOW := "9fd0ff"
const LATER := "7d869a"
const FOLLOW_SECONDS := 0.4
## Pixels the mouse moves, held down, before a click is a drag.
const DRAG_FROM := 6.0

## Shown ahead of the words and never lit.
var prefix := ""
var said := "":
	set(value):
		said = value
		_show(0, 0)

var _pressed_at := Vector2.INF
var _dragging := false


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# PASS, so the wheel still scrolls what holds this.
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.WordSpoken, _on_word_spoken)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.WordSpoken, _on_word_spoken)


## The character of `said` under `point`, which is in this label's own coordinates.
func character_at(point: Vector2) -> int:
	var line := 0
	while line + 1 < get_line_count() and point.y >= get_line_offset(line + 1):
		line += 1
	var span := get_line_range(line)
	var shown := get_parsed_text()
	var font := get_theme_font("normal_font")
	var font_size := get_theme_font_size("normal_font_size")
	var at := span.x
	while at + 1 < span.y and font.get_string_size(shown.substr(span.x, at + 1 - span.x),
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x < point.x:
		at += 1
	return clampi(at - prefix.length(), 0, maxi(said.length() - 1, 0))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if button.pressed:
			_pressed_at = button.position
			_dragging = false
			return
		if _pressed_at == Vector2.INF:
			return
		if _dragging:
			EventBus.emit(AskEvents.SpeechSeekAsked.new(said, character_at(button.position), false))
		else:
			EventBus.emit(AskEvents.SpeechToggleAsked.new(said, character_at(button.position)))
		_pressed_at = Vector2.INF
		_dragging = false
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressed_at != Vector2.INF \
			and (_dragging or motion.position.distance_to(_pressed_at) > DRAG_FROM):
		_dragging = true
		EventBus.emit(AskEvents.SpeechSeekAsked.new(said, character_at(motion.position), true))


func _show(from: int, to: int) -> void:
	var out := _plain(prefix)
	if to <= 0:
		out += _plain(said)
	else:
		out += "%s[color=#%s][u]%s[/u][/color][color=#%s]%s[/color]" % [_plain(said.substr(0, from)), NOW,
				_plain(said.substr(from, to - from)), LATER, _plain(said.substr(to))]
	text = out
	var scroll := get_parent() as ScrollContainer
	if scroll != null and to > 0 and not _dragging:
		_follow(scroll, prefix.length() + from)


func _follow(scroll: ScrollContainer, character: int) -> void:
	var top := get_line_offset(get_character_line(character))
	if top >= scroll.scroll_vertical and top <= scroll.scroll_vertical + scroll.size.y * 0.75:
		return
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
			.tween_property(scroll, "scroll_vertical", int(top - scroll.size.y * 0.25), FOLLOW_SECONDS)


static func _plain(words: String) -> String:
	return words.replace("[", "[lb]")


func _on_word_spoken(event: AskEvents.WordSpoken) -> void:
	if event.text == said:
		_show(event.from, event.to)
