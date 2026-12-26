class_name AnswerModel
extends Node
## Talks to a local language model over HTTP, in the form llama-server and Ollama both understand. It asks
## twice: which numbered sentence answers the question, then for an answer out of that sentence's entry
## alone. The model may say "none" both times. Knows nothing about whether the answer is right.

const PICK_RULES := """A visitor to an exhibit of fusion and fission machines asks a question. Find the note that answers it.
"wanted": in a few words, the exact fact the visitor wants to be told.
"line": the number of the note that states that fact. If none states it, 0. A note about the same thing that states some other fact does not count."""
const ANSWER_RULES := """You are the guide in an exhibit of fusion and fission machines. You know only the note below.
"answer": two or three short, plain sentences that answer the visitor directly, using only facts from the note. Give the reason or the numbers when the note has them.
"told": true if your answer tells the visitor the main thing they asked, even if not every part of it. False if the note does not say, and the answer had to tell something else about the same thing."""
const TIMEOUT := 120.0

var url := "http://127.0.0.1:11434"
var model := "qwen2.5:7b"

var _http: HTTPRequest

static var _sentence_end := RegEx.create_from_string("(?<=[.!?])\\s+(?=[A-Z0-9])")


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	add_child(_http)


## {answer (empty when the model says it does not tell what was asked), cites (the KnowledgeEntry it is from,
## null for none), quote (the sentence picked), draft (the answer even when it was not told)}, or {error} when
## the model could not be reached or did not keep to the form.
func reply(question: String, looking_at: String, given: Array[KnowledgeEntry]) -> Dictionary:
	var lines := PackedStringArray()
	var line_from: Array[KnowledgeEntry] = []
	var notes := PackedStringArray()
	for entry in given:
		notes.append("## %s" % entry.title)
		for sentence in sentences(entry.text):
			lines.append(sentence)
			line_from.append(entry)
			notes.append("%d. %s" % [lines.size(), sentence])
	var asked := "Question: %s" % question
	if looking_at != "":
		asked = "The visitor is looking at: %s\n%s" % [looking_at, asked]
	var picked := await _ask(PICK_RULES, "Notes:\n%s\n\n%s" % ["\n".join(notes), asked],
			{"wanted": {"type": "string"}, "line": {"enum": range(lines.size() + 1)}}, 80)
	if picked.has("error"):
		return picked
	var line := int(picked["line"])
	if line < 1 or line > lines.size():
		return {"answer": "", "cites": null, "quote": ""}
	var entry := line_from[line - 1]
	var said := await _ask(ANSWER_RULES, "Note: %s\n%s\n\n%s" % [entry.title, "\n".join(sentences(entry.text)), asked],
			{"answer": {"type": "string"}, "told": {"type": "boolean"}}, 200)
	if said.has("error"):
		return said
	return {"answer": str(said["answer"]) if said["told"] else "", "cites": entry, "quote": lines[line - 1],
			"draft": str(said["answer"])}


## The sentences of an entry, without the headings a comparison has between its parts.
static func sentences(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for paragraph in text.split("\n\n", false):
		if not paragraph.begins_with("## "):
			out.append_array(_sentence_end.sub(paragraph, "\n", true).split("\n", false))
	return out


## The model's reply, held to these properties, or {error}.
func _ask(rules: String, asked: String, properties: Dictionary, longest: int) -> Dictionary:
	var body := {
		"model": model,
		"temperature": 0.0,
		"max_tokens": longest,
		"messages": [{"role": "system", "content": rules}, {"role": "user", "content": asked}],
		"response_format": {"type": "json_schema", "json_schema": {"name": "reply", "strict": true, "schema": {
			"type": "object",
			"properties": properties,
			"required": properties.keys(),
			"additionalProperties": false,
		}}},
		"chat_template_kwargs": {"enable_thinking": false},
	}
	var sent := _http.request(url + "/v1/chat/completions", ["Content-Type: application/json"],
			HTTPClient.METHOD_POST, JSON.stringify(body))
	if sent != OK:
		return {"error": error_string(sent)}
	var result: Array = await _http.request_completed
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {"error": "no answer from %s (%d, HTTP %d)" % [url, result[0], result[1]]}
	return read_reply((result[3] as PackedByteArray).get_string_from_utf8(), properties.keys())


## The model's own JSON out of the server's, or {error} when it is not whole.
static func read_reply(body: String, wanted: Array) -> Dictionary:
	# JSON.parse_string prints an error for a reply that stopped at max_tokens; parse() does not.
	var json := JSON.new()
	if json.parse(body) == OK and json.data is Dictionary and json.data.has("choices"):
		if json.parse(str(json.data["choices"][0]["message"]["content"])) == OK \
				and json.data is Dictionary and json.data.has_all(wanted):
			return json.data
	return {"error": "the reply was cut short"}
