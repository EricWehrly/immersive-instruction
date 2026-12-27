class_name SpokenLabel
extends RichTextLabel
## A text that lights up word by word while the voice says it. It follows AskEvents.WordSpoken by itself:
## set `said` to the words and they are lit when their turn comes.

const NOW := "9fd0ff"
const LATER := "7d869a"
const FOLLOW_SECONDS := 0.4

## Shown ahead of the words and never lit.
var prefix := ""
var said := "":
	set(value):
		said = value
		_show(0, 0)


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.WordSpoken, _on_word_spoken)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.WordSpoken, _on_word_spoken)


func _show(from: int, to: int) -> void:
	var out := _plain(prefix)
	if to <= 0:
		out += _plain(said)
	else:
		out += "%s[color=#%s][u]%s[/u][/color][color=#%s]%s[/color]" % [_plain(said.substr(0, from)), NOW,
				_plain(said.substr(from, to - from)), LATER, _plain(said.substr(to))]
	text = out
	var scroll := get_parent() as ScrollContainer
	if scroll != null and to > 0:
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
