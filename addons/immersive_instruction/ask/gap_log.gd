class_name GapLog
extends RefCounted
## The questions the exhibit could not answer, one JSON object a line, for someone to patch from outside.

const PATH := "user://knowledge_gaps.jsonl"


static func add(question: String, why: String, nearest: Array[KnowledgeEntry], design: StringName,
		part: StringName, path: String = PATH) -> void:
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		push_warning("Could not write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return
	file.seek_end()
	file.store_line(JSON.stringify({
		"time": Time.get_datetime_string_from_system(true) + "Z",
		"question": question,
		"why": why,
		"nearest": nearest.map(func(entry: KnowledgeEntry) -> String: return String(entry.id)),
		"design": design,
		"part": part,
	}))
