class_name QuestionBlock
extends VBoxContainer
## The box a visitor types a question in, what was asked (typed or heard), what the guide says when it has no
## answer, and the closest entries to pick from when it is not sure. The entry itself is shown by whoever holds
## this. Also the button and the key that pause the voice. Only raises AskEvents.

const LONGEST_QUESTION := 200
const LOOKING := "Looking it up..."
const CLOSEST := "I'm not sure that answers it. The closest I have:"
const GAP := "I don't know that one. I've written your question down, so that the answer can be added."
const FAILED := "The guide can't answer just now."
const LISTENING := "Listening... let go of V when you're done."
const HEARING := "Working out what you said..."
const SPEECH_LABELS := {AskEvents.Speech.SPEAKING: "Pause voice  (P)", AskEvents.Speech.PAUSED: "Resume voice  (P)",
		AskEvents.Speech.DONE: "Say it again  (P)"}

var edit := LineEdit.new()
var asked_label := SpokenLabel.new()
var note_label := Label.new()
var closest_buttons := HFlowContainer.new()
var speech_button := Button.new()


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.GapFound, _on_gap_found)
	EventBus.subscribe(AskEvents.AnswerFailed, _on_answer_failed)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.subscribe(AskEvents.Listening, _on_listening)
	EventBus.subscribe(AskEvents.NothingHeard, _on_nothing_heard)
	EventBus.subscribe(AskEvents.SpeechChanged, _on_speech_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.GapFound, _on_gap_found)
	EventBus.unsubscribe(AskEvents.AnswerFailed, _on_answer_failed)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.unsubscribe(AskEvents.Listening, _on_listening)
	EventBus.unsubscribe(AskEvents.NothingHeard, _on_nothing_heard)
	EventBus.unsubscribe(AskEvents.SpeechChanged, _on_speech_changed)


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	edit.placeholder_text = "Type and press Enter, or hold V and speak" if WhisperServer.available() \
			else "Type a question and press Enter"
	edit.max_length = LONGEST_QUESTION
	edit.text_submitted.connect(_ask)
	add_child(edit)
	asked_label.prefix = "You: "
	asked_label.add_theme_font_size_override("normal_font_size", 15)
	asked_label.visible = false
	add_child(asked_label)
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.add_theme_font_size_override("font_size", 16)
	add_child(note_label)
	add_child(closest_buttons)
	speech_button.focus_mode = Control.FOCUS_NONE
	speech_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	speech_button.visible = false
	speech_button.pressed.connect(_ask_speech_toggle)
	add_child(speech_button)
	_say("")


# A click on the machine does not take the focus by itself, and the keys would go on being typed here.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and edit.has_focus():
		edit.release_focus()


# There is one of these per view; only the one on screen answers the key.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.physical_keycode != KEY_P or not key.pressed or key.echo or not speech_button.is_visible_in_tree() \
			or FreeFlyCamera.is_typing(get_viewport()):
		return
	get_viewport().set_input_as_handled()
	_ask_speech_toggle()


func _ask_speech_toggle() -> void:
	EventBus.emit(AskEvents.SpeechToggleAsked.new("", 0))


func _on_speech_changed(event: AskEvents.SpeechChanged) -> void:
	speech_button.visible = SPEECH_LABELS.has(event.state)
	speech_button.text = SPEECH_LABELS.get(event.state, "")


func _ask(question: String) -> void:
	if question.strip_edges() == "":
		return
	edit.release_focus()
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


func _show_asked(question: String) -> void:
	asked_label.said = question
	asked_label.visible = question != ""


func _on_question_asked(event: AskEvents.QuestionAsked) -> void:
	_show_asked(event.question.strip_edges())
	edit.editable = false
	_say(LOOKING)


func _on_listening(event: AskEvents.Listening) -> void:
	if event.on:
		_show_asked("")
	_say(LISTENING if event.on else HEARING)


func _on_nothing_heard(event: AskEvents.NothingHeard) -> void:
	edit.editable = true
	_say(event.why)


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
		_show_asked("")
