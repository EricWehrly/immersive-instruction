class_name QuestionBlock
extends VBoxContainer
## The box a visitor types a question in, what the guide says when it has no answer, and the closest entries
## to pick from when it is not sure. The entry itself is shown by the panel. Only raises AskEvents.

const LONGEST_QUESTION := 200
const LOOKING := "Looking it up..."
const CLOSEST := "I'm not sure that answers it. The closest I have:"
const GAP := "I don't know that one. I've written your question down, so that the answer can be added."
const FAILED := "The guide can't answer just now."

var edit := LineEdit.new()
var note_label := Label.new()
var closest_buttons := HFlowContainer.new()


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.GapFound, _on_gap_found)
	EventBus.subscribe(AskEvents.AnswerFailed, _on_answer_failed)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.GapFound, _on_gap_found)
	EventBus.unsubscribe(AskEvents.AnswerFailed, _on_answer_failed)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	edit.placeholder_text = "Ask a question, then press Enter"
	edit.max_length = LONGEST_QUESTION
	edit.text_submitted.connect(_ask)
	add_child(edit)
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.add_theme_font_size_override("font_size", 16)
	add_child(note_label)
	add_child(closest_buttons)
	_say("")


# A click on the machine does not take the focus by itself, and the keys would go on being typed here.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and edit.has_focus():
		edit.release_focus()


func _ask(question: String) -> void:
	if question.strip_edges() == "":
		return
	edit.editable = false
	edit.release_focus()
	_say(LOOKING)
	EventBus.emit(AskEvents.QuestionAsked.new(question))


## Shows `note`, and a button for each of `entries`, the first one down.
func _say(note: String, entries: Array[KnowledgeEntry] = []) -> void:
	note_label.text = note
	note_label.visible = note != ""
	closest_buttons.visible = not entries.is_empty()
	for button in closest_buttons.get_children():
		closest_buttons.remove_child(button)
		button.queue_free()
	var group := ButtonGroup.new()
	for entry in entries:
		var button := Button.new()
		button.text = entry.title
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.set_pressed_no_signal(entry == entries[0])
		button.pressed.connect(_pick.bind(entry))
		closest_buttons.add_child(button)


func _pick(entry: KnowledgeEntry) -> void:
	EventBus.emit(AskEvents.EntryPicked.new(entry))


func _on_answer_found(event: AskEvents.AnswerFound) -> void:
	edit.editable = true
	if event.sure:
		_say("")
	else:
		_say(CLOSEST, event.entries)


func _on_gap_found(_event: AskEvents.GapFound) -> void:
	edit.editable = true
	_say(GAP)


func _on_answer_failed(_event: AskEvents.AnswerFailed) -> void:
	edit.editable = true
	_say(FAILED)


# The panel shows that part now, so the picks would belong to nothing.
func _on_part_chosen(_event: MachineEvents.PartChosen) -> void:
	if edit.editable:
		_say("")
