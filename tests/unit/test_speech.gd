extends GutTest
## Pointing, the word-by-word voice and the talk key's sound handling, without a microphone or a server.

var _events: Array = []


func before_each() -> void:
	_events.clear()


func test_paced_words_cover_the_text_in_order() -> void:
	var text := "It is hot. Very, very hot."
	var words := Narrator.paced(text)
	assert_eq(words.size(), 6)
	assert_eq(text.substr(words[0][2], words[0][3] - words[0][2]), "It")
	assert_eq(text.substr(words[5][2], words[5][3] - words[5][2]), "hot.")
	for i in range(1, words.size()):
		assert_gte(words[i][0], words[i - 1][1])
	assert_almost_eq(words[3][0] - words[2][1], Narrator.SENTENCE_PAUSE, 0.001)


func test_a_recorded_entry_is_played_at_its_own_times() -> void:
	var line := Narrator.line_for(KnowledgeEntry.load_entry(&"tokamak.plasma"))
	assert_not_null(line["audio"])
	assert_ne(line["words"], Narrator.paced(line["text"]))


func test_the_question_is_said_first_then_the_answer_lights_its_part() -> void:
	var narrator := Narrator.new()
	add_child_autofree(narrator)
	narrator.set_process(false)
	EventBus.subscribe(AskEvents.WordSpoken, _record)
	EventBus.subscribe(MachineEvents.PartSpokenOf, _record)
	var entry := KnowledgeEntry.load_entry(&"tokamak.magnets.solenoid")
	EventBus.emit(AskEvents.QuestionAsked.new("What is it?"))
	EventBus.emit(AskEvents.AnswerFound.new("What is it?", [entry] as Array[KnowledgeEntry], true))
	for i in 4000:
		narrator.step(0.1)
	EventBus.unsubscribe(AskEvents.WordSpoken, _record)
	EventBus.unsubscribe(MachineEvents.PartSpokenOf, _record)
	assert_eq(_events[0].text, "What is it?")
	var lit := _events.filter(func(event: Variant) -> bool: return event is MachineEvents.PartSpokenOf)
	assert_eq(lit.map(func(event: Variant) -> StringName: return event.id), [entry.id, &""])
	var last: AskEvents.WordSpoken = _events[-2]
	assert_eq(last.text, entry.prose())
	assert_eq(last.to, 0)


func test_a_label_lights_only_its_own_words() -> void:
	var label := SpokenLabel.new()
	add_child_autofree(label)
	label.said = "one [two] three"
	EventBus.emit(AskEvents.WordSpoken.new("something else", 0, 3))
	assert_eq(label.get_parsed_text(), "one [two] three")
	assert_false(label.text.contains("[u]"))
	EventBus.emit(AskEvents.WordSpoken.new(label.said, 4, 9))
	assert_string_contains(label.text, "[u][lb]two][/u]")
	assert_eq(label.get_parsed_text(), "one [two] three")


func test_this_means_the_part_pointed_at() -> void:
	var desk := QuestionDesk.new()
	add_child_autofree(desk)
	var demonstrative: RegEx = QuestionDesk._demonstrative
	assert_not_null(demonstrative.search("What is this?"))
	assert_not_null(demonstrative.search("why is that one so big"))
	assert_null(demonstrative.search("How big is it?"))
	assert_null(demonstrative.search("What does this machine do?"))


func test_a_spoken_part_glows_instead_of_the_selected_one() -> void:
	var machine := TokamakBuilder.build(TokamakSpec.for_variant(&"iter"))
	add_child_autofree(machine)
	var disassembly := MachineDisassembly.new(StandardMaterial3D.new())
	add_child_autofree(disassembly)
	var parts: Array[MachinePart] = []
	for child in machine.get_children():
		parts.append(child)
	disassembly.set_machine(parts, false)
	disassembly.select(parts[0].id)
	EventBus.emit(MachineEvents.PartSpokenOf.new(parts[1].id))
	assert_false(_glows(parts[0]))
	assert_true(_glows(parts[1]))
	assert_eq(disassembly.selected, parts[0].id)
	EventBus.emit(MachineEvents.PartSpokenOf.new(&""))
	assert_true(_glows(parts[0]))
	assert_false(_glows(parts[1]))


func test_the_microphone_frames_become_a_16_khz_wave_file() -> void:
	var frames := PackedVector2Array()
	frames.resize(48000)
	frames.fill(Vector2(0.5, 0.5))
	var samples := TalkInput.samples_from(frames, 48000.0)
	assert_eq(samples.size(), 32000)
	assert_almost_eq(samples.decode_s16(100) / 32767.0, 0.5, 0.001)
	assert_almost_eq(TalkInput.loudest(frames), 0.5, 0.001)
	var wave := WhisperServer.wav(samples)
	assert_eq(wave.size(), 32044)
	assert_eq(wave.slice(0, 4).get_string_from_ascii(), "RIFF")
	assert_eq(wave.decode_u32(24), 16000)


func test_noise_notes_are_not_words() -> void:
	assert_eq(WhisperServer.heard(" [BLANK_AUDIO]\n"), "")
	assert_eq(WhisperServer.heard(" (wind) What is  this?\n"), "What is this?")


func _glows(part: MachinePart) -> bool:
	return part.mesh_instances().any(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay != null)


func _record(event: Variant) -> void:
	_events.append(event)
