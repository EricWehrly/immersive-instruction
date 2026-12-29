extends Node
## Puts the test questions to the exhibit's own QuestionDesk and scores the entries it would show.
## Run: godot.sh --headless res://tools/ask/ask_eval.tscn -- [questions=res://tests/ask/questions.json]
##      [out=logs/ask.json] [url=http://127.0.0.1:11434] [model=all-minilm]
## An answerable question is right first, among three, wrong or declined; `first` and `three` count where a
## right entry stands whatever is shown. A gap should be declined.

var _tally := {
	"answerable": {"sure, right": 0, "sure, wrong": 0, "closest, right first": 0, "closest, right among three": 0,
			"closest, wrong": 0, "declined": 0, "failed": 0},
	"gap": {"sure": 0, "closest": 0, "declined": 0, "failed": 0},
}


func _ready() -> void:
	var options := {"questions": "res://tests/ask/questions.json", "out": "logs/ask.json"}
	for argument in OS.get_cmdline_user_args():
		options[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)
	var desk := QuestionDesk.new()
	desk.vectors.url = options.get("url", desk.vectors.url)
	desk.vectors.model = options.get("model", desk.vectors.model)
	add_child(desk)
	var began := Time.get_ticks_msec()
	await desk.answer("Ready?", &"iter", &"")
	# Scores from words alone would pass for the model's.
	if desk.vectors.failure != "":
		printerr("ASK_EVAL " + desk.vectors.failure)
		get_tree().quit(1)
		return
	print("ASK_EVAL first question ms=%d" % (Time.get_ticks_msec() - began))

	var rows: Array[Dictionary] = []
	var times: Array[int] = []
	var right_at := {"first": 0, "three": 0}
	for test: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(options["questions"])):
		var asked := Time.get_ticks_msec()
		var found := await desk.answer(test["ask"], StringName(test.get("design", "iter")), StringName(test.get("part", "")))
		times.append(Time.get_ticks_msec() - asked)
		var ids: Array = found.get("entries", []).map(func(entry: KnowledgeEntry) -> String: return String(entry.id))
		var place := -1
		for i in ids.size():
			if place < 0 and ids[i] in test.get("from", []):
				place = i
		right_at["first"] += int(place == 0)
		right_at["three"] += int(place >= 0)
		var kind := "gap" if test.has("gap") else "answerable"
		var verdict := _verdict(kind, found, place)
		_tally[kind][verdict] += 1
		rows.append({"ask": test["ask"], "kind": kind, "verdict": verdict, "sureness": found.get("sureness", 0.0), "entries": ids})
		print("%-10s %-26s %.3f  %s\n%s%s" % [kind, verdict, found.get("sureness", 0.0), test["ask"], " ".repeat(45), ", ".join(ids)])
	times.sort()
	print("ASK_EVAL questions=%s %s %s median_ms=%d slowest_ms=%d" % [String(options["questions"]).get_file(), right_at, _tally,
			times[times.size() / 2], times[-1]])
	DirAccess.make_dir_recursive_absolute(String(options["out"]).get_base_dir())
	var file := FileAccess.open(options["out"], FileAccess.WRITE)
	file.store_string(JSON.stringify({"right_at": right_at, "tally": _tally, "rows": rows}, "\t"))
	file.close()
	get_tree().quit()


static func _verdict(kind: String, found: Dictionary, place: int) -> String:
	if found.has("error"):
		return "failed"
	if found["sureness"] < QuestionDesk.CLOSE:
		return "declined"
	var sure: bool = found["sureness"] >= QuestionDesk.SURE
	if kind == "gap":
		return "sure" if sure else "closest"
	if sure:
		return "sure, right" if place == 0 else "sure, wrong"
	return ["closest, wrong", "closest, right first", "closest, right among three", "closest, right among three"][place + 1]
