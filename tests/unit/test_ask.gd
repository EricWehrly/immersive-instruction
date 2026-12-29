extends GutTest
## How well the real sentence model matches is scored by tools/ask/ask_eval.gd, which needs Ollama running.

const LOG := "user://test_knowledge_gaps.jsonl"
const MEMORY := "user://test_sentence_vectors.bin"
const QUESTIONS := ["res://tests/ask/questions.json", "res://tests/ask/questions_fresh.json",
		"res://tests/ask/questions_third.json", "res://tests/ask/questions_pointing.json",
		"res://tests/ask/questions_reworded.json", "res://tests/ask/questions_unseen.json"]


## Two texts are as alike as the words they share. `alike` scales that for a question, down from 1.
class WordVectors extends SentenceVectors:
	const PLACES := 64
	var alike := 1.0
	var sent: Array[PackedStringArray] = []

	func of(texts: PackedStringArray) -> Array[PackedVector4Array]:
		var vectors: Array[PackedVector4Array] = []
		if failure != "":
			return vectors
		sent.append(texts)
		var scale := alike if texts.size() == 1 else 1.0
		for text in texts:
			var counts := PackedFloat32Array()
			counts.resize(PLACES)
			for word in text.to_lower().split(" ", false):
				counts[1 + hash(word) % (PLACES - 1)] += 1.0
			var square := 0.0
			for count in counts:
				square += count * count
			for i in PLACES:
				counts[i] *= scale / sqrt(square)
			counts[0] = sqrt(1.0 - scale * scale)
			vectors.append(counts.to_byte_array().to_vector4_array())
		return vectors


var _heard: Array = []


func before_each() -> void:
	_heard.clear()
	EventBus.subscribe(AskEvents.AnswerFound, _hear)
	EventBus.subscribe(AskEvents.AnswerFailed, _hear)
	EventBus.subscribe(AskEvents.GapFound, _hear)
	for path: String in [LOG, MEMORY]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func after_each() -> void:
	EventBus.unsubscribe(AskEvents.AnswerFound, _hear)
	EventBus.unsubscribe(AskEvents.AnswerFailed, _hear)
	EventBus.unsubscribe(AskEvents.GapFound, _hear)


func _hear(event: Variant) -> void:
	_heard.append(event)


func _word_vectors() -> WordVectors:
	var vectors := WordVectors.new()
	vectors.memory_path = MEMORY
	return vectors


func _desk() -> QuestionDesk:
	var desk := QuestionDesk.new()
	desk.vectors.free()
	desk.vectors = _word_vectors()
	desk.log_path = LOG
	add_child_autofree(desk)
	return desk


## Asks a new desk for the central solenoid, which it finds with just that sureness.
func _ask_with(sureness: float, question := "What is the tall pillar in the centre of the doughnut?") -> void:
	var desk := _desk()
	EventBus.emit(MachineEvents.ExhibitShown.new(MachineDesign.of(&"sparc")))
	EventBus.emit(MachineEvents.PartChosen.new(&"tokamak.divertor"))
	# Sureness goes up in a straight line with how alike the texts are, from what the shared words give alone.
	var most: float = (await desk.answer(question, &"sparc", &""))["sureness"]
	desk.vectors.alike = 0.0
	var least: float = (await desk.answer(question, &"sparc", &""))["sureness"]
	desk.vectors.alike = (sureness - least) / (most - least)
	assert_between(desk.vectors.alike, 0.0, 1.0)
	EventBus.emit(AskEvents.QuestionAsked.new(question))


func _entry(title: String, text: String, asks: PackedStringArray = []) -> KnowledgeEntry:
	var entry := KnowledgeEntry.new()
	entry.id = StringName(title.to_lower())
	entry.title = title
	entry.text = text
	entry.asks = asks
	return entry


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


func test_naming_a_part_and_nothing_more_is_sure_of_it() -> void:
	var matcher := EntryMatcher.new(KnowledgeEntry.load_all(), null)
	for question: String in ["What is the solenoid?", "show me the central solenoid", "Solenoid",
			"What does the solenoid do?"]:
		var found := matcher._named_by(question)
		assert_eq(matcher._entries[found].id if found >= 0 else &"", &"tokamak.magnets.solenoid", question)
	assert_eq(matcher._named_by("How heavy is the solenoid?"), -1)
	assert_eq(matcher._named_by("What is the football score?"), -1)


func test_shared_words_count_for_the_entry_that_has_them() -> void:
	var search := KnowledgeSearch.new([_entry("Magnets", "They hold it."), _entry("Water", "It cools.")] as Array[KnowledgeEntry])
	var scores := search.scores("Why so many magnets?")
	assert_gt(scores[0], 0.0)
	assert_eq(scores[1], 0.0)
	assert_eq(Array(search.scores("zebra wallpaper")), [0.0, 0.0])


func test_words_for_the_same_thing_meet() -> void:
	var search := KnowledgeSearch.new(KnowledgeEntry.load_all())
	assert_eq(search.words_of("magnets"), search.words_of("magnet"))
	assert_eq(search.words_of("batteries"), search.words_of("battery"))
	assert_eq(search.words_of("nuke"), search.words_of("bombs"))


func test_sentences_leave_out_headings_and_keep_decimals_whole() -> void:
	var entry := _entry("ITER", "## plasma\n\nIt is 6.2 metres. ITER is big!\n\nWhy? Magnets.")
	assert_eq(entry.prose(), "It is 6.2 metres. ITER is big!\n\nWhy? Magnets.")
	assert_eq(EntryMatcher.sentences(entry.prose()),
			PackedStringArray(["It is 6.2 metres.", "ITER is big!", "Why?", "Magnets."]))


func test_an_entry_ranks_by_its_questions_and_its_sentences_together() -> void:
	var vectors: WordVectors = autofree(_word_vectors())
	var entries: Array[KnowledgeEntry] = [
		_entry("Water", "Nothing else.", ["how hot is plasma"]),
		_entry("Heat", "how hot is plasma today", ["how hot is plasma"]),
		_entry("Fuel", "Nothing else."),
	]
	var matcher := EntryMatcher.new(entries, vectors)
	var found := await matcher.find("how hot is plasma", 2)
	assert_eq(found["entries"].map(func(entry: KnowledgeEntry) -> String: return entry.title), ["Heat", "Water"])
	var words := KnowledgeSearch.new(entries).scores("how hot is plasma")[1]
	# Its question fits exactly; of its sentence's six words four are shared.
	assert_almost_eq(found["sureness"], (1.0 + 4.0 / sqrt(4.0 * 6.0)) / 2.0 + EntryMatcher.WORDS_SHARE * words, 0.001)
	assert_true("Heat: how hot is plasma today" in vectors.sent[0], "a sentence says what it is about")


func test_only_new_sentences_go_to_the_model() -> void:
	var vectors: WordVectors = autofree(_word_vectors())
	var first := await vectors.remembered(["one", "two"])
	assert_eq(await vectors.remembered(["two", "one"]), [first[1], first[0]] as Array[PackedVector4Array])
	await vectors.remembered(["two", "three"])
	assert_eq(vectors.sent, [PackedStringArray(["one", "two"]), PackedStringArray(["three"])] as Array[PackedStringArray])
	vectors.model = "another"
	await vectors.remembered(["two", "three"])
	assert_eq(vectors.sent[-1], PackedStringArray(["two", "three"]), "another model's vectors mean something else")


func test_a_sure_answer_is_one_entry() -> void:
	await _ask_with(QuestionDesk.SURE + 0.01)
	assert_eq(_heard.size(), 1)
	assert_is(_heard[0], AskEvents.AnswerFound)
	assert_true(_heard[0].sure)
	assert_eq(_heard[0].entries.size(), 1)
	assert_eq(_heard[0].entries[0].id, &"tokamak.magnets.solenoid")
	assert_false(FileAccess.file_exists(LOG))


func test_a_less_sure_one_is_the_closest_few() -> void:
	await _ask_with(QuestionDesk.SURE - 0.01)
	assert_is(_heard[0], AskEvents.AnswerFound)
	assert_false(_heard[0].sure)
	assert_eq(_heard[0].entries.size(), QuestionDesk.CLOSEST_SHOWN)
	assert_eq(_heard[0].entries[0].id, &"tokamak.magnets.solenoid")
	assert_false(FileAccess.file_exists(LOG))


func test_a_gap_is_logged_with_what_was_on_show() -> void:
	await _ask_with(QuestionDesk.CLOSE - 0.01, "  Central solenoid stack ")
	assert_eq(_heard.size(), 1)
	assert_is(_heard[0], AskEvents.GapFound)
	var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOG))
	assert_eq(row["question"], "Central solenoid stack")
	assert_almost_eq(row["sureness"], QuestionDesk.CLOSE - 0.01, 0.001)
	assert_eq(row["design"], "sparc")
	assert_eq(row["entry"], "tokamak.divertor")
	assert_eq(row["nearest"][0], "tokamak.magnets.solenoid")


func test_it_and_this_are_what_is_on_show() -> void:
	var desk := _desk()
	desk.vectors.alike = 0.0
	EventBus.emit(MachineEvents.ExhibitShown.new(MachineDesign.of(&"sparc")))
	EventBus.emit(AskEvents.QuestionAsked.new("How big is this one?"))
	EventBus.emit(MachineEvents.PartChosen.new(&"tokamak.divertor"))
	EventBus.emit(AskEvents.QuestionAsked.new("What does it do?"))
	EventBus.emit(AskEvents.QuestionAsked.new("What does iron do?"))
	assert_eq(desk.vectors.sent.slice(1).map(func(texts: PackedStringArray) -> String: return texts[0]), [
		"How big is this one?", "How big is SPARC?",
		"What does it do?", "What does %s do?" % KnowledgeEntry.load_entry(&"tokamak.divertor").title,
		"What does iron do?"])


func test_it_is_the_last_answer_until_a_part_is_chosen() -> void:
	var desk := _desk()
	EventBus.emit(AskEvents.QuestionAsked.new("Central solenoid"))
	EventBus.emit(AskEvents.QuestionAsked.new("How big is it?"))
	assert_eq(desk.vectors.sent[-1][0], "How big is Central solenoid?")
	EventBus.emit(AskEvents.EntryPicked.new(KnowledgeEntry.load_entry(&"design.iter")))
	EventBus.emit(AskEvents.QuestionAsked.new("How big is it?"))
	assert_eq(desk.vectors.sent[-1][0], "How big is ITER?")
	EventBus.emit(MachineEvents.PartChosen.new(&"tokamak.divertor"))
	EventBus.emit(AskEvents.QuestionAsked.new("How big is it?"))
	assert_eq(desk.vectors.sent[-1][0], "How big is %s?" % KnowledgeEntry.load_entry(&"tokamak.divertor").title)


func test_a_model_that_fails_is_not_a_gap() -> void:
	_desk().vectors.failure = "not running"
	EventBus.emit(AskEvents.QuestionAsked.new("Zzyzx qwop"))
	assert_eq(_heard.size(), 1)
	assert_is(_heard[0], AskEvents.AnswerFailed)
	assert_false(FileAccess.file_exists(LOG))


func test_without_the_model_a_name_is_answered_and_shared_words_give_picks() -> void:
	_desk().vectors.failure = "not running"
	EventBus.emit(AskEvents.QuestionAsked.new("What is the central solenoid?"))
	assert_true(_heard[0].sure)
	EventBus.emit(AskEvents.QuestionAsked.new("Why are the magnets so cold?"))
	assert_false(_heard[1].sure)
	assert_gt(_heard[1].entries.size(), 1)


func test_the_box_asks_and_says_what_came_of_it() -> void:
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
	assert_eq(block.note_label.text, QuestionBlock.LOOKING)

	EventBus.emit(AskEvents.GapFound.new("How hot is it?"))
	assert_true(block.edit.editable)
	assert_eq(block.note_label.text, QuestionBlock.GAP)
	EventBus.emit(AskEvents.AnswerFailed.new("How hot is it?"))
	assert_eq(block.note_label.text, QuestionBlock.FAILED)


func test_the_panel_shows_the_answer_or_the_closest_to_pick_from() -> void:
	var panel := ExhibitPanel.new()
	add_child_autofree(panel)
	var block := panel.question_block
	var plasma := _entry("Plasma", "## heat\n\nVery hot.")
	var water := _entry("Water", "Not so hot.")
	EventBus.emit(AskEvents.AnswerFound.new("How hot is it?", [plasma] as Array[KnowledgeEntry], true))
	assert_eq(panel.part_title.text, "Plasma")
	assert_eq(panel.part_text.said, "Very hot.")
	assert_false(block.note_label.visible)
	assert_eq(block.closest_buttons.get_child_count(), 0)

	EventBus.emit(AskEvents.AnswerFound.new("How hot is it?", [plasma, water] as Array[KnowledgeEntry], false))
	assert_eq(panel.part_title.text, "Plasma")
	assert_eq(block.note_label.text, QuestionBlock.CLOSEST)
	assert_eq(block.closest_buttons.get_child_count(), 2)
	block.closest_buttons.get_child(1).pressed.emit()
	assert_eq(panel.part_title.text, "Water")
	assert_eq(panel.part_text.said, "Not so hot.")
