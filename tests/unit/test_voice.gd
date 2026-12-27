extends GutTest
## Each recorded answer still says its entry. After rewording a recorded one: bash tools/voice/render.sh

const VOICE := "res://addons/immersive_instruction/voice"


func test_each_recording_matches_its_entry() -> void:
	var spaces := RegEx.create_from_string("\\S+")
	var recorded := 0
	for file in DirAccess.get_files_at(VOICE):
		if file.get_extension() != "json":
			continue
		recorded += 1
		var id := file.get_basename()
		var ogg := "%s/%s.ogg" % [VOICE, id]
		var entry := KnowledgeEntry.load_entry(StringName(id))
		if entry == null or not FileAccess.file_exists(ogg):
			fail_test("%s needs both its entry and %s" % [file, ogg.get_file()])
			continue
		var timings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [VOICE, file]))
		var text := entry.prose()
		assert_true(timings["text"] == text, "%s was reworded: bash tools/voice/render.sh" % id)
		assert_eq(_channels(ogg), 1, "%s is mono" % id)
		var length := AudioStreamOggVorbis.load_from_file(ogg).get_length()
		var shown := spaces.search_all(text)
		var words: Array = timings["words"]
		assert_eq(words.size(), shown.size(), "%s has a time for each word" % id)
		var wrong: Array[String] = []
		var from := 0.0
		for i in mini(words.size(), shown.size()):
			var word: Array = words[i]
			if int(word[2]) != shown[i].get_start() or int(word[3]) != shown[i].get_end():
				wrong.append("%s is not at those characters" % shown[i].get_string())
			if word[0] < from or word[1] < word[0] or word[1] > length + 0.05:
				wrong.append("%s is at %s to %s of %.2f s" % [shown[i].get_string(), word[0], word[1], length])
			from = word[0]
		assert_eq(wrong, [] as Array[String], id)
	assert_gt(recorded, 0, "there are recordings")


## From the Vorbis header: "\x01vorbis", four bytes of version, then the count.
func _channels(path: String) -> int:
	var head := FileAccess.get_file_as_bytes(path).slice(0, 128)
	for i in head.size() - 11:
		if head[i] == 1 and head.slice(i + 1, i + 7).get_string_from_ascii() == "vorbis":
			return head[i + 11]
	return 0
