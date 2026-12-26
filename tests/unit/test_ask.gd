extends GutTest

const LOG := "user://test_knowledge_gaps.jsonl"
const QUESTIONS := ["res://tests/ask/questions.json", "res://tests/ask/questions_fresh.json", "res://tests/ask/questions_third.json"]
## How many entries the model is shown, so how far down a right one may stand.
const SHOWN := QuestionDesk.ENTRIES_GIVEN


## Says what it was told to instead of asking a model, and remembers what it was given.
class FakeModel extends AnswerModel:
	var says := {}
	var looking := ""
	var calls := 0

	func reply(_question: String, looking_at: String, given: Array[KnowledgeEntry]) -> Dictionary:
		calls += 1
		looking = looking_at
		var out := says.duplicate()
		if not out.has("error"):
			out["cites"] = given[0] if out["answer"] != "" else null
		return out


var _heard: Array = []


func before_each() -> void:
	_heard.clear()
	EventBus.subscribe(AskEvents.AnswerFound, _hear)
	EventBus.subscribe(AskEvents.AnswerFailed, _hear)
	EventBus.subscribe(AskEvents.GapFound, _hear)
	if FileAccess.file_exists(LOG):
		DirAccess.remove_absolute(LOG)


func after_each() -> void:
	EventBus.unsubscribe(AskEvents.AnswerFound, _hear)
	EventBus.unsubscribe(AskEvents.AnswerFailed, _hear)
	EventBus.unsubscribe(AskEvents.GapFound, _hear)


func _hear(event: Variant) -> void:
	_heard.append(event)


func _desk(says: Dictionary) -> QuestionDesk:
	var desk := QuestionDesk.new()
	desk.model.free()
	desk.model = FakeModel.new()
	desk.model.says = says
	desk.log_path = LOG
	add_child_autofree(desk)
	return desk


func _entry(title: String, text: String) -> KnowledgeEntry:
	var entry := KnowledgeEntry.new()
	entry.id = StringName(title.to_lower())
	entry.title = title
	entry.text = text
	return entry


func _logged() -> Array:
	var rows := []
	for line in FileAccess.get_file_as_string(LOG).split("\n", false):
		rows.append(JSON.parse_string(line))
	return rows


func test_every_entry_names_itself_its_questions_and_its_sources() -> void:
	var ids := {}
	for entry in KnowledgeEntry.load_all():
		assert_false(ids.has(entry.id), "%s twice" % entry.id)
		ids[entry.id] = true
		assert_ne(entry.title, "", String(entry.id))
		assert_ne(entry.text, "", String(entry.id))
		# The four comparisons are found by the names in their titles.
		if not String(entry.id).contains("-"):
			assert_gt(entry.asks.size(), 0, "%s answers no question" % entry.id)
		assert_gt(entry.sources.size(), 0, "%s has no source" % entry.id)
	for path in QUESTIONS:
		for test: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)):
			for id: String in test.get("from", []):
				assert_true(ids.has(StringName(id)), "%s: no entry %s" % [test["ask"], id])


func test_the_search_shows_the_model_a_right_entry() -> void:
	var desk := _desk({})
	for path in QUESTIONS:
		for test: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)):
			if test.has("gap"):
				continue
			var design: String = test.get("design", "iter")
			var whole := &"fission" if design == "fission" else &"tokamak"
			var given := desk.entries_for(test["ask"], StringName(design), whole, StringName(test.get("part", "")))
			assert_true(given.any(func(e: KnowledgeEntry) -> bool: return String(e.id) in test["from"]), test["ask"])
			assert_lte(given.size(), SHOWN)


func test_a_question_with_nothing_in_the_entries_finds_nothing() -> void:
	var search := KnowledgeSearch.new(KnowledgeEntry.load_all())
	assert_eq(search.find("zebra wallpaper", 5).size(), 0)
	assert_eq(search.find("", 5).size(), 0)
	assert_eq(search.known_share("zebra wallpaper"), 0.0)
	assert_eq(search.known_share("tokamak plasma"), 1.0)


func test_words_for_the_same_thing_meet() -> void:
	var search := KnowledgeSearch.new(KnowledgeEntry.load_all())
	assert_eq(search.words_of("magnets"), search.words_of("magnet"))
	assert_eq(search.words_of("batteries"), search.words_of("battery"))
	assert_eq(search.words_of("nuke"), search.words_of("bombs"))


func test_sentences_leave_out_headings_and_keep_decimals_whole() -> void:
	assert_eq(AnswerModel.sentences("## plasma\n\nIt is 6.2 metres. ITER is big!\n\nWhy? Magnets."),
			PackedStringArray(["It is 6.2 metres.", "ITER is big!", "Why?", "Magnets."]))


func test_a_reply_that_is_not_whole_is_an_error() -> void:
	var body := func(content: String) -> String:
		return JSON.stringify({"choices": [{"message": {"content": content}}]})
	assert_eq(AnswerModel.read_reply(body.call('{"line": 3}'), ["line"])["line"], 3.0)
	for broken: String in [body.call('{"line": 3, "answer": "It'), body.call('{"other": 1}'), body.call("3"), "", "[]"]:
		assert_true(AnswerModel.read_reply(broken, ["line"]).has("error"), broken)


func test_an_answer_may_not_bring_a_number_or_a_name_of_its_own() -> void:
	var entry := _entry("ITER", "It weighs 1,000 tonnes and is 6.2 metres wide. China pays.")
	assert_eq(AnswerCheck.refusal("How heavy?", "It weighs 1000 tonnes, and China pays.", entry), "")
	assert_eq(AnswerCheck.refusal("Is it 5 metres?", "No, it is 6.2 metres, not 5.", entry), "")
	assert_eq(AnswerCheck.refusal("How heavy?", "It weighs 23,000 tonnes.", entry), AnswerCheck.NEW_NUMBER % "23000")
	assert_eq(AnswerCheck.refusal("Who pays?", "It is paid for by Brazil.", entry), AnswerCheck.NEW_NAME % "Brazil")
	assert_eq(AnswerCheck.refusal("How wide?", "It is 6.2 metres at 1,000 degrees Celsius.", entry), "")
	assert_eq(AnswerCheck.refusal("Who pays?", " ", entry), AnswerCheck.NOTHING_FOUND)
	assert_eq(AnswerCheck.refusal("Who pays?", "China pays.", null), AnswerCheck.NOTHING_FOUND)


func test_an_answer_goes_out_with_its_entry_and_leaves_no_gap() -> void:
	_desk({"answer": "Magnets hold it.", "quote": ""})
	EventBus.emit(AskEvents.QuestionAsked.new("What holds the plasma?"))
	assert_eq(_heard.size(), 1)
	assert_is(_heard[0], AskEvents.AnswerFound)
	assert_not_null(_heard[0].cites)
	assert_false(FileAccess.file_exists(LOG))


func test_a_gap_is_logged_with_what_was_on_show() -> void:
	var desk := _desk({"answer": "", "quote": ""})
	EventBus.emit(MachineEvents.ExhibitShown.new(MachineDesign.of(&"sparc")))
	EventBus.emit(MachineEvents.PartChosen.new(&"tokamak.divertor"))
	EventBus.emit(AskEvents.QuestionAsked.new("  How much does this plasma plate cost? "))
	EventBus.emit(AskEvents.QuestionAsked.new("zebra wallpaper"))
	assert_eq(_heard.size(), 2)
	assert_is(_heard[0], AskEvents.GapFound)
	assert_eq(desk.model.looking, KnowledgeEntry.load_entry(&"tokamak.divertor").title)
	assert_eq(desk.model.calls, 1, "a question about something else never reaches the model")
	var rows := _logged()
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["question"], "How much does this plasma plate cost?")
	assert_eq(rows[0]["why"], AnswerCheck.NOTHING_FOUND)
	assert_eq(rows[0]["design"], "sparc")
	assert_eq(rows[0]["part"], "tokamak.divertor")
	assert_eq(rows[0]["nearest"][0], "tokamak.divertor")
	assert_eq(rows[1]["why"], QuestionDesk.OFF_SUBJECT)


func test_a_model_that_fails_is_not_a_gap() -> void:
	_desk({"error": "no answer"})
	EventBus.emit(AskEvents.QuestionAsked.new("What holds the plasma?"))
	assert_eq(_heard.size(), 1)
	assert_is(_heard[0], AskEvents.AnswerFailed)
	assert_false(FileAccess.file_exists(LOG))


func test_the_box_asks_and_shows_what_comes_back() -> void:
	var block := QuestionBlock.new()
	add_child_autofree(block)
	var asked: Array[String] = []
	var listen := func(event: AskEvents.QuestionAsked) -> void: asked.append(event.question)
	EventBus.subscribe(AskEvents.QuestionAsked, listen)
	block.edit.text_submitted.emit("   ")
	assert_eq(asked.size(), 0)
	block.edit.text_submitted.emit("How hot is it?")
	EventBus.unsubscribe(AskEvents.QuestionAsked, listen)
	assert_eq(asked, ["How hot is it?"] as Array[String])
	assert_false(block.edit.editable)
	assert_eq(block.answer_label.text, QuestionBlock.LOOKING)

	EventBus.emit(AskEvents.AnswerFound.new("How hot is it?", "Very.", _entry("The plasma", "")))
	assert_true(block.edit.editable)
	assert_eq(block.answer_label.text, "Very.")
	assert_eq(block.source_label.text, "From: The plasma")
	EventBus.emit(AskEvents.GapFound.new("How hot is it?"))
	assert_eq(block.answer_label.text, QuestionBlock.GAP)
	assert_false(block.source_label.visible)
	EventBus.emit(AskEvents.AnswerFailed.new("How hot is it?"))
	assert_eq(block.answer_label.text, QuestionBlock.FAILED)
