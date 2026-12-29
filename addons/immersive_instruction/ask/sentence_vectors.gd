class_name SentenceVectors
extends Node
## Turns sentences into vectors, through a small sentence model that Ollama serves. Sentences that mean the
## same point the same way. Knows nothing about entries or questions.

const TIMEOUT := 30.0
const MEMORY := "user://sentence_vectors.bin"

var url := "http://127.0.0.1:11434"
var model := "all-minilm"
var memory_path := MEMORY
## Why the last call gave nothing.
var failure := ""

var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	add_child(_http)


## One vector of length 1 for each text, in order. Empty when the model could not be reached.
func of(texts: PackedStringArray) -> Array[PackedVector4Array]:
	var vectors: Array[PackedVector4Array] = []
	# A page may not reach a program on the visitor's machine, and asking can prompt them.
	if OS.has_feature("web"):
		failure = "no sentence model in a browser"
		return vectors
	# On the graphics card it would push the picture's own work aside, and win a few milliseconds.
	var body := JSON.stringify({"model": model, "input": texts, "options": {"num_gpu": 0}})
	var sent := _http.request(url + "/api/embed", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if sent != OK:
		failure = error_string(sent)
		return vectors
	var result: Array = await _http.request_completed
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		failure = "no %s at %s (%d, HTTP %d)" % [model, url, result[0], result[1]]
		return vectors
	var reply: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if not reply is Dictionary or reply.get("embeddings", []).size() != texts.size():
		failure = "%s at %s did not reply with a vector for each text" % [model, url]
		return vectors
	for numbers: Array in reply["embeddings"]:
		vectors.append(PackedFloat32Array(numbers).to_byte_array().to_vector4_array())
	return vectors


## The same, but kept on disk until the next call with other texts, so that only new ones go to the model.
func remembered(texts: PackedStringArray) -> Array[PackedVector4Array]:
	var known := {}
	if FileAccess.file_exists(memory_path):
		var kept: Variant = FileAccess.open(memory_path, FileAccess.READ).get_var()
		if kept is Dictionary and kept.get("model") == model:
			known = kept["vectors"]
	var new := PackedStringArray()
	for text in texts:
		if not known.has(text):
			new.append(text)
	if not new.is_empty():
		var made := await of(new)
		if made.is_empty():
			return made
		for i in new.size():
			known[new[i]] = made[i]
	var vectors: Array[PackedVector4Array] = []
	var keep := {}
	for text in texts:
		vectors.append(known[text])
		keep[text] = known[text]
	if not new.is_empty():
		FileAccess.open(memory_path, FileAccess.WRITE).store_var({"model": model, "vectors": keep})
	return vectors


## How alike two texts are, by their vectors: 1 for the same meaning, about 0 for nothing in common.
static func likeness(a: PackedVector4Array, b: PackedVector4Array) -> float:
	var sum := 0.0
	for i in a.size():
		sum += a[i].dot(b[i])
	return sum
