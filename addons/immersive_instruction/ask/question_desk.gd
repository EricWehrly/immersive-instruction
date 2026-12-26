class_name QuestionDesk
extends Node
## Takes a visitor's question and gives an answer that rests on an entry, or admits it has none and logs
## the question. It remembers which design and part are on show, for "what does this do?".

const ENTRIES_GIVEN := 5
## Below this share of known words the question is about something else, and the model is not asked.
const LEAST_KNOWN := 0.18
const OFF_SUBJECT := "too few of its words are in any entry"
const POINTING := ["it", "its", "this", "that", "here", "these", "those", "there"]

var model := AnswerModel.new()
var log_path := GapLog.PATH

var _search := KnowledgeSearch.new(KnowledgeEntry.load_all())
var _design := &""
var _whole := &""
var _part := &""
var _busy := false


func _enter_tree() -> void:
	EventBus.subscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)


func _exit_tree() -> void:
	EventBus.unsubscribe(AskEvents.QuestionAsked, _on_question_asked)
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)


func _ready() -> void:
	add_child(model)


## {answer, cites (the KnowledgeEntry), given, why (it was refused, empty when it was not), quote}, and
## `error` when the model failed.
func answer(question: String, design: StringName, whole: StringName, part: StringName) -> Dictionary:
	var given := entries_for(question, design, whole, part)
	var out := {"answer": "", "cites": null, "given": given, "why": "", "quote": ""}
	if given.is_empty() or _search.known_share(question) < LEAST_KNOWN:
		out["why"] = OFF_SUBJECT
		return out
	var looking := KnowledgeEntry.load_entry(part if part != &"" else whole) if _points(question) else null
	var said := await model.reply(question, looking.title if looking != null else "", given)
	out.merge(said, true)
	if said.has("error"):
		out["why"] = said["error"]
		return out
	out["why"] = AnswerCheck.refusal(question, said["answer"], said["cites"])
	return out


## What the search finds, led by what the visitor is looking at when the question points at it.
func entries_for(question: String, design: StringName, whole: StringName, part: StringName) -> Array[KnowledgeEntry]:
	var given: Array[KnowledgeEntry] = []
	if _points(question):
		var shown := KnowledgeEntry.load_entry(StringName("design.%s" % design))
		if part != &"":
			shown = KnowledgeEntry.load_entry(part)
		elif shown == null:
			shown = KnowledgeEntry.load_entry(whole)
		if shown != null:
			given.append(shown)
	for entry in _search.find(question, ENTRIES_GIVEN):
		if given.size() < ENTRIES_GIVEN and not given.any(func(e: KnowledgeEntry) -> bool: return e.id == entry.id):
			given.append(entry)
	return given


## Whether the question is about whatever is on show, rather than naming its subject.
static func _points(question: String) -> bool:
	var words := question.to_lower().replace("?", "").split(" ", false)
	return Array(words).any(func(word: String) -> bool: return word in POINTING)


func _on_question_asked(event: AskEvents.QuestionAsked) -> void:
	var question := event.question.strip_edges()
	if question == "" or _busy:
		return
	_busy = true
	var design := _design
	var part := _part
	var out := await answer(question, design, _whole, part)
	_busy = false
	if out.has("error"):
		push_warning("No answer to \"%s\": %s" % [question, out["error"]])
		EventBus.emit(AskEvents.AnswerFailed.new(question))
		return
	if out["why"] != "":
		GapLog.add(question, out["why"], out["given"], design, part, log_path)
		EventBus.emit(AskEvents.GapFound.new(question))
		return
	EventBus.emit(AskEvents.AnswerFound.new(question, out["answer"], out["cites"]))


func _on_exhibit_shown(event: MachineEvents.ExhibitShown) -> void:
	_design = event.design.id
	_whole = event.design.whole


func _on_part_chosen(event: MachineEvents.PartChosen) -> void:
	_part = event.id
