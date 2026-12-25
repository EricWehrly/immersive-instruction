extends GutTest

const SOURCES := "res://addons/immersive_instruction"
const PLANNED: Array[String] = ["world.close", "world.open", "world.step", "world.switch",
		"power.monitor.source_change", "power.monitor.full", "plasma.shot.start", "plasma.shot.end",
		"machine.part.seat", "machine.part.out", "plasma.run", "magnets.run", "coolant.run", "steam.run",
		"turbine.run", "generator.run"]


func _scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(child)))
	return out


func test_the_map_is_valid_and_lists_every_planned_sound() -> void:
	var map := SfxCueMap.load_file()
	assert_eq(map.validate(), PackedStringArray())
	for key in PLANNED:
		assert_true(map.cues.has(key), key)


func test_loops_loop_on_channels_of_their_own() -> void:
	var map := SfxCueMap.load_file()
	var channels: Array[String] = []
	for key in PLANNED:
		if not key.ends_with(".run"):
			continue
		var cue := map.cue(StringName(key))
		assert_true(cue.loop, key)
		assert_false(channels.has(cue.channel), key)
		channels.append(cue.channel)


func test_every_cue_the_code_plays_is_in_the_map() -> void:
	var map := SfxCueMap.load_file()
	var played := RegEx.create_from_string("Sfx\\.play\\(\\s*&?\"([^\"]+)\"")
	var found := 0
	for path in _scripts(SOURCES):
		for hit in played.search_all(FileAccess.get_file_as_string(path)):
			found += 1
			assert_true(map.cues.has(hit.get_string(1)), "%s plays %s" % [path, hit.get_string(1)])
	assert_gt(found, 0, "the monitor plays its own")
	for id in MachineSounds.LOOPS:
		assert_true(map.cues.has(MachineSounds.LOOPS[id]), "%s runs with %s" % [id, MachineSounds.LOOPS[id]])
