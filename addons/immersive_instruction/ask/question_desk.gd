class_name QuestionDesk
extends Node
## Takes a visitor's question and gives the entry that answers it, or the closest few, or admits it has none
## and logs the question. It remembers which design and entry are on show, for "what does this do?".

## How sure the matcher has to be to show an entry as the answer, and to show any at all. Measured for
## all-minilm (docs/plans/ask-the-machine.md): another model, or many more `asks`, needs them measured again.
const SURE := 0.89
const CLOSE := 0.55
const CLOSEST_SHOWN := 3

var vectors := SentenceVectors.new()
var log_path := GapLog.PATH

var _matcher: EntryMatcher
var _design := &""
## The part chosen, or the entry last given as an answer: the panel shows whichever came last.
var _entry := &""
var _pointed := &""
## What was pointed at when the talk key was let go: the mouse may have moved on by the time it is heard.
var _pointed_when_talking := &""
var _busy := false

## A word for whatever is on show, with the noun people put after it.
static var _pointing := RegEx.create_from_string("(?i)\\b(?:it|this|that|these|those)\\b(?: (?:one|bit|part|piece|thing)\\b)?")
## The words that go with a pointing finger. "it" goes with what was said before.
static var _demonstrative := RegEx.create_from_string(
		"(?i)\\b(?:this|that|these|those)\\b(?! (?:machine|tokamak|reactor|place)\\b)")


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.subscribe(MachineEvents.PointedAt, _on_pointed_at)
	EventBus.subscribe(AskEvents.Listening, _on_listening)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(AskEvents.EntryPicked, _on_entry_picked)
	EventBus.unsubscribe(MachineEvents.PointedAt, _on_pointed_at)
	EventBus.unsubscribe(AskEvents.Listening, _on_listening)


func _ready() -> void:
	add_child(vectors)
	_matcher = EntryMatcher.new(KnowledgeEntry.load_all(), vectors)


## {entries (the closest few, best first), sureness}, or {error} when the model could not be reached.
## `design` and `entry` are what is on show, `entry` empty for the whole machine.
func answer(question: String, design: StringName, entry: StringName) -> Dictionary:
	var found := await _matcher.find(question, CLOSEST_SHOWN)
	var pointing := _pointing.search(question)
	if found.has("error") or pointing == null:
		return found
	# "it" may as well mean something the question names itself, so the surer reading wins.
	var named := question.substr(0, pointing.get_start()) + _title_on_show(design, entry) + question.substr(pointing.get_end())
	var meant := await _matcher.find(named, CLOSEST_SHOWN)
	return found if meant.has("error") or meant["sureness"] <= found["sureness"] else meant


static func _title_on_show(design: StringName, entry: StringName) -> String:
	for id: StringName in [entry, StringName("design.%s" % design), design]:
		var shown := KnowledgeEntry.load_entry(id)
		if shown != null:
			return shown.title
	return String(design)


func _on_question_asked(event: AskEvents.QuestionAsked) -> void:
	var question := event.question.strip_edges()
	if question == "" or _busy:
		return
	_busy = true
	var design := _design
	var entry := _entry
	var pointed := _pointed_when_talking if _pointed_when_talking != &"" else _pointed
	_pointed_when_talking = &""
	if pointed != &"" and _demonstrative.search(question) != null:
		entry = pointed
		EventBus.emit(AskEvents.SubjectHeard.new(pointed))
	var found := await answer(question, design, entry)
	_busy = false
	if found.has("error"):
		push_warning("No answer to \"%s\": %s" % [question, found["error"]])
		EventBus.emit(AskEvents.AnswerFailed.new(question))
		return
	var entries: Array[KnowledgeEntry] = found["entries"]
	if found["sureness"] < CLOSE:
		GapLog.add(question, found["sureness"], entries, design, entry, log_path)
		EventBus.emit(AskEvents.GapFound.new(question))
		return
	var sure: bool = found["sureness"] >= SURE
	EventBus.emit(AskEvents.AnswerFound.new(question, entries.slice(0, 1) if sure else entries, sure))
	# After, since showing it selects other things on the way.
	_entry = entries[0].id


func _on_exhibit_shown(event: MachineEvents.ExhibitShown) -> void:
	_design = event.design.id


func _on_part_chosen(event: MachineEvents.PartChosen) -> void:
	_entry = event.id


func _on_entry_picked(event: AskEvents.EntryPicked) -> void:
	_entry = event.entry.id


func _on_pointed_at(event: MachineEvents.PointedAt) -> void:
	_pointed = event.id


func _on_listening(event: AskEvents.Listening) -> void:
	_pointed_when_talking = &"" if event.on else _pointed
