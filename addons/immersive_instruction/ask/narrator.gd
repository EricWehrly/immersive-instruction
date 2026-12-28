class_name Narrator
extends Node
## Says the question back and then the answer, a word at a time: plays the recording of an entry when there
## is one, else keeps a speaking pace in silence. Pauses and goes back as asked. Raises AskEvents.WordSpoken for
## the text, AskEvents.SpeechChanged and MachineEvents.PartSpokenOf for the part being talked about.

const VOICE := "res://addons/immersive_instruction/voice"
const CHARACTERS_PER_SECOND := 15.0
const SENTENCE_PAUSE := 0.35
const CLAUSE_PAUSE := 0.15

var _player := AudioStreamPlayer.new()
## Waiting and current lines: {text, words: [[start, end, from, to]], audio, part}. The first is being said.
var _lines: Array[Dictionary] = []
var _clock := 0.0
var _word := -1
var _paused := false
## The last line said to its end, to be gone back over.
var _done: Dictionary = {}


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.subscribe(AskEvents.SubjectHeard, _on_subject_heard)
	EventBus.subscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.subscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(AskEvents.SpeechToggleAsked, _on_toggle_asked)
	EventBus.subscribe(AskEvents.SpeechSeekAsked, _on_seek_asked)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.unsubscribe(AskEvents.SubjectHeard, _on_subject_heard)
	EventBus.unsubscribe(AskEvents.AnswerFound, _on_answer_found)
	EventBus.unsubscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(AskEvents.SpeechToggleAsked, _on_toggle_asked)
	EventBus.unsubscribe(AskEvents.SpeechSeekAsked, _on_seek_asked)


func _ready() -> void:
	add_child(_player)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _paused or _lines.is_empty():
		return
	var line := _lines[0]
	var words: Array = line["words"]
	if _word == -1:
		_clock = 0.0
		_play()
		_light(line)
	else:
		_clock += delta
	var reached := maxi(_word, 0)
	while reached + 1 < words.size() and _clock >= words[reached + 1][0]:
		reached += 1
	if reached != _word and not words.is_empty():
		_word = reached
		EventBus.emit(AskEvents.WordSpoken.new(line["text"], words[reached][2], words[reached][3]))
	if words.is_empty() or _clock >= words[-1][1]:
		_done = _lines.pop_front()
		_word = -1
		EventBus.emit(AskEvents.WordSpoken.new(line["text"], 0, 0))
		if _lines.is_empty():
			EventBus.emit(MachineEvents.PartSpokenOf.new(&""))
			_tell()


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
	_tell()


# The current line's recording, from where the clock is.
func _play() -> void:
	if _lines[0]["audio"] != null:
		_player.stream = _lines[0]["audio"]
		_player.play(_clock)


func _light(line: Dictionary) -> void:
	if line["part"] != &"":
		EventBus.emit(MachineEvents.PartSpokenOf.new(line["part"]))


func _tell() -> void:
	var state := AskEvents.Speech.PAUSED if _paused else AskEvents.Speech.SPEAKING
	if _lines.is_empty():
		state = AskEvents.Speech.NONE if _done.is_empty() else AskEvents.Speech.DONE
	EventBus.emit(AskEvents.SpeechChanged.new(state))


# Where `text` waits to be said, "" meaning the current line. -1 if it does not.
func _waiting(text: String) -> int:
	for i in _lines.size():
		if text == "" or _lines[i]["text"] == text:
			return i
	return -1


func _finished(text: String) -> bool:
	return not _done.is_empty() and (text == "" or _done["text"] == text)


func _seek(text: String, at: int, held: bool) -> void:
	var index := _waiting(text)
	if index == -1:
		if not _lines.is_empty() or not _finished(text):
			return
		_lines.append(_done)
		index = 0
	_lines = _lines.slice(index)
	var line := _lines[0]
	var words: Array = line["words"]
	if words.is_empty():
		return
	var reached := 0
	while reached + 1 < words.size() and at >= words[reached + 1][2]:
		reached += 1
	_player.stop()
	_paused = held
	_word = reached
	_clock = words[reached][0]
	if not held:
		_play()
	EventBus.emit(AskEvents.WordSpoken.new(line["text"], words[reached][2], words[reached][3]))
	_light(line)
	_tell()


func _on_toggle_asked(event: AskEvents.SpeechToggleAsked) -> void:
	if _lines.is_empty():
		_seek(event.text, event.at, false)
		return
	if _waiting(event.text) == -1:
		return
	_paused = not _paused
	if _paused:
		_player.stop()
	elif _word != -1:
		_play()
	_tell()


func _on_seek_asked(event: AskEvents.SpeechSeekAsked) -> void:
	_seek(event.text, event.at, event.held)


# The part stays lit: what comes next replaces it, and it goes out when there is nothing left to say.
func _hush() -> void:
	_player.stop()
	_lines.clear()
	_done = {}
	_paused = false
	_word = -1


func _on_question_asked(event: AskEvents.QuestionAsked) -> void:
	_hush()
	var question := event.question.strip_edges()
	_lines.append({"text": question, "words": paced(question), "audio": null, "part": &""})
	_tell()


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
	_tell()
	EventBus.emit(MachineEvents.PartSpokenOf.new(&""))
