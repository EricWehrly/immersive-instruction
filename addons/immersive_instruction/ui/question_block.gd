class_name QuestionBlock
extends VBoxContainer
## The box a visitor types a question in, and the answer under it with the entry it came from. Only raises
## AskEvents.QuestionAsked and shows what the other AskEvents report.

const LONGEST_QUESTION := 200
const LOOKING := "Looking it up..."
const GAP := "I don't know that one. I've written your question down, so that the answer can be added."
const FAILED := "The guide can't answer just now."

var edit := LineEdit.new()
var answer_label := Label.new()
var source_label := Label.new()


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.GapFound, _on_gap_found)
	EventBus.subscribe(AskEvents.AnswerFailed, _on_answer_failed)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.GapFound, _on_gap_found)
	EventBus.unsubscribe(AskEvents.AnswerFailed, _on_answer_failed)


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	edit.placeholder_text = "Ask a question, then press Enter"
	edit.max_length = LONGEST_QUESTION
	edit.text_submitted.connect(_ask)
	add_child(edit)
	answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_label.add_theme_font_size_override("font_size", 16)
	add_child(answer_label)
	source_label.theme_type_variation = UiBaseTheme.NOTE
	source_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(source_label)
	_show("", "")


# A click on the machine does not take the focus by itself, and the keys would go on being typed here.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and edit.has_focus():
		edit.release_focus()


func _ask(question: String) -> void:
	if question.strip_edges() == "":
		return
	edit.editable = false
	edit.release_focus()
	_show(LOOKING, "")
	EventBus.emit(AskEvents.QuestionAsked.new(question))


func _show(answer: String, source: String) -> void:
	answer_label.text = answer
	answer_label.visible = answer != ""
	source_label.text = source
	source_label.visible = source != ""


func _on_answer_found(event: AskEvents.AnswerFound) -> void:
	edit.editable = true
	_show(event.answer, "From: %s" % event.cites.title)


func _on_gap_found(_event: AskEvents.GapFound) -> void:
	edit.editable = true
	_show(GAP, "")


func _on_answer_failed(_event: AskEvents.AnswerFailed) -> void:
	edit.editable = true
	_show(FAILED, "")
