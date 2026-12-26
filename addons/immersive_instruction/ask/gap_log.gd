class_name GapLog
extends RefCounted
## The questions the exhibit could not answer, one JSON object a line, for someone to patch from outside.

const PATH := "user://knowledge_gaps.jsonl"


static func add(question: String, sureness: float, nearest: Array[KnowledgeEntry], design: StringName,
		entry: StringName, path: String = PATH) -> void:
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		push_warning("Could not write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return
	file.seek_end()
	file.store_line(JSON.stringify({
		"time": Time.get_datetime_string_from_system(true) + "Z",
		"question": question,
		"sureness": snappedf(sureness, 0.001),
		"nearest": nearest.map(func(near: KnowledgeEntry) -> String: return String(near.id)),
		"design": design,
		"entry": entry,
	}))
