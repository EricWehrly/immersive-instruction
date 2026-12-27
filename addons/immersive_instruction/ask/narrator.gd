class_name Narrator
extends Node
## Says the question back and then the answer, a word at a time: plays the recording of an entry when there
## is one, else keeps a speaking pace in silence. Raises AskEvents.WordSpoken for the text and
## MachineEvents.PartSpokenOf for the part being talked about.

const VOICE := "res://addons/immersive_instruction/voice"
const CHARACTERS_PER_SECOND := 15.0
const SENTENCE_PAUSE := 0.35
const CLAUSE_PAUSE := 0.15

var _player := AudioStreamPlayer.new()
## Waiting and current lines: {text, words: [[start, end, from, to]], audio, part}. The first is being said.
var _lines: Array[Dictionary] = []
var _clock := 0.0
var _word := -1


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.subscribe(AskEvents.SubjectHeard, _on_subject_heard)
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.unsubscribe(AskEvents.SubjectHeard, _on_subject_heard)
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)


func _ready() -> void:
	add_child(_player)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _lines.is_empty():
		return
	var line := _lines[0]
	var words: Array = line["words"]
	if _word == -1:
		_clock = 0.0
		if line["audio"] != null:
			_player.stream = line["audio"]
			_player.play()
		if line["part"] != &"":
			EventBus.emit(MachineEvents.PartSpokenOf.new(line["part"]))
	else:
		_clock += delta
	var reached := maxi(_word, 0)
	while reached + 1 < words.size() and _clock >= words[reached + 1][0]:
		reached += 1
	if reached != _word and not words.is_empty():
		_word = reached
		EventBus.emit(AskEvents.WordSpoken.new(line["text"], words[reached][2], words[reached][3]))
	if words.is_empty() or _clock >= words[-1][1]:
		_lines.pop_front()
		_word = -1
		EventBus.emit(AskEvents.WordSpoken.new(line["text"], 0, 0))
		if _lines.is_empty():
			EventBus.emit(MachineEvents.PartSpokenOf.new(&""))


## [start, end, from, to] for each word of `text` at a speaking pace, in seconds and character offsets.
static func paced(text: String) -> Array:
	var words := []
	var at := 0.0
	for found in RegEx.create_from_string("\\S+").search_all(text):
		var word := found.get_string()
		var end := at + (word.length() + 1) / CHARACTERS_PER_SECOND
		words.append([at, end, found.get_start(), found.get_end()])
		at = end
		if word.right(1) in [".", "?", "!"]:
			at += SENTENCE_PAUSE
		elif word.right(1) in [",", ";", ":"]:
			at += CLAUSE_PAUSE
	return words


## The line that says an entry, with its recording when one was made of the text as it is now.
static func line_for(entry: KnowledgeEntry) -> Dictionary:
	var text := entry.prose()
	var line := {"text": text, "words": [], "audio": null, "part": entry.id}
	var timings := "%s/%s.json" % [VOICE, entry.id]
	var recording := "%s/%s.ogg" % [VOICE, entry.id]
	if ResourceLoader.exists(timings) and ResourceLoader.exists(recording):
		var made: Variant = (load(timings) as JSON).data
		if made is Dictionary and made.get("text") == text:
			line["words"] = made["words"]
			line["audio"] = load(recording)
	if line["audio"] == null:
		line["words"] = paced(text)
	return line


func _say(entry: KnowledgeEntry) -> void:
	_lines.append(line_for(entry))


# The part stays lit: what comes next replaces it, and it goes out when there is nothing left to say.
func _hush() -> void:
	_player.stop()
	_lines.clear()
	_word = -1


func _on_question_asked(event: AskEvents.QuestionAsked) -> void:
	_hush()
	var question := event.question.strip_edges()
	_lines.append({"text": question, "words": paced(question), "audio": null, "part": &""})


func _on_subject_heard(event: AskEvents.SubjectHeard) -> void:
	EventBus.emit(MachineEvents.PartSpokenOf.new(event.id))


func _on_answer_found(event: AskEvents.AnswerFound) -> void:
	_say(event.entries[0])


func _on_entry_picked(event: AskEvents.EntryPicked) -> void:
	_hush()
	_say(event.entry)


# The visitor has turned to something else.
func _on_part_chosen(_event: MachineEvents.PartChosen) -> void:
	_hush()
	EventBus.emit(MachineEvents.PartSpokenOf.new(&""))
