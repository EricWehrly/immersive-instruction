extends SceneTree
## Writes {id: prose} for every knowledge entry, for render_voice.py.
## Run: godot.sh --headless -s res://tools/voice/dump_prose.gd -- out=logs/voice_prose.json


func _init() -> void:
	var out := "logs/voice_prose.json"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("out="):
			out = argument.substr(4)
	var proses := {}
	for entry in KnowledgeEntry.load_all():
		proses[String(entry.id)] = entry.prose()
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var file := FileAccess.open(out, FileAccess.WRITE)
	if proses.is_empty() or file == null:
		push_error("dump_prose: nothing written to %s" % out)
		quit(1)
		return
	file.store_string(JSON.stringify(proses, "", true))
	file.close()
	print("DUMP_PROSE entries=%d out=%s" % [proses.size(), out])
	quit()
