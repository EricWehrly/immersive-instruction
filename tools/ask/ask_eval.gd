extends Node
## Puts the test questions to a model through the exhibit's own QuestionDesk and scores the answers.
## Run: godot.sh --headless res://tools/ask/ask_eval.tscn -- [url=http://127.0.0.1:11434] [model=qwen2.5:7b]
##      [questions=res://tests/ask/questions.json] [out=logs/ask.json] [jobs=1]
## Every answer is printed, because the score only checks the entry cited and the words expected.
## Times mean something only with jobs=1.

const WHOLE := {"fission": &"fission"}

var _tests: Array = []
var _next := 0
var _rows: Array[Dictionary] = []
var _tally := {"right": 0, "wrong": 0, "refused": 0, "gap kept": 0, "invented": 0, "failed": 0}


func _ready() -> void:
	var options := {"questions": "res://tests/ask/questions.json", "out": "logs/ask.json", "jobs": "1"}
	for argument in OS.get_cmdline_user_args():
		options[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)
	_tests = JSON.parse_string(FileAccess.get_file_as_string(options["questions"]))
	_rows.resize(_tests.size())
	var began := Time.get_ticks_msec()
	var model := ""
	for i in int(options["jobs"]):
		var desk := QuestionDesk.new()
		desk.model.url = options.get("url", desk.model.url)
		desk.model.model = options.get("model", desk.model.model)
		model = desk.model.model
		add_child(desk)
		_work(desk)
	while _rows.any(func(row: Dictionary) -> bool: return row.is_empty()):
		await get_tree().process_frame

	var times: Array[int] = []
	for row in _rows:
		if row["why"] != QuestionDesk.OFF_SUBJECT:
			times.append(row["msec"])
		print("%-9s %s\n          %s%s%s" % [row["verdict"].to_upper(), row["ask"], row["answer"] if row["answer"] != "" else row["draft"],
				"  [%s]" % row["cites"] if row["cites"] != "" else "",
				"  (refused: %s)" % row["why"] if row["why"] != "" else ""])
	times.sort()
	print("ASK_EVAL model=%s %s median_ms=%d slowest_ms=%d jobs=%s total_s=%d" % [model, _tally,
			times[times.size() / 2], times[-1], options["jobs"], (Time.get_ticks_msec() - began) / 1000])
	DirAccess.make_dir_recursive_absolute(String(options["out"]).get_base_dir())
	var file := FileAccess.open(options["out"], FileAccess.WRITE)
	file.store_string(JSON.stringify({"model": model, "tally": _tally, "rows": _rows}, "\t"))
	file.close()
	get_tree().quit()


func _work(desk: QuestionDesk) -> void:
	while _next < _tests.size():
		var at := _next
		_next += 1
		var test: Dictionary = _tests[at]
		var design: String = test.get("design", "iter")
		var began := Time.get_ticks_msec()
		var out := await desk.answer(test["ask"], StringName(design), WHOLE.get(design, &"tokamak"),
				StringName(test.get("part", "")))
		var verdict := _verdict(test, out)
		_tally[verdict] += 1
		_rows[at] = {"ask": test["ask"], "verdict": verdict, "answer": out["answer"],
			"cites": String(out["cites"].id) if out["cites"] != null else "", "quote": out["quote"],
			"draft": out.get("draft", ""), "why": out["why"], "msec": Time.get_ticks_msec() - began,
			"given": out["given"].map(func(e: KnowledgeEntry) -> String: return String(e.id))}


static func _verdict(test: Dictionary, out: Dictionary) -> String:
	if out.has("error"):
		return "failed"
	var refused: bool = out["why"] != ""
	if test.has("gap"):
		return "gap kept" if refused else "invented"
	if refused:
		return "refused"
	if String(out["cites"].id) not in test["from"]:
		return "wrong"
	var answer := String(out["answer"]).to_lower()
	for choices: Array in test["says"]:
		if not choices.any(func(word: String) -> bool: return answer.contains(word.to_lower())):
			return "wrong"
	return "right"
