class_name EntryMatcher
extends RefCounted
## Orders the entries by how well they fit a question. An entry's rank is the mean of its best likeness among
## its title and `asks` and its best likeness among its sentences, plus a little for the words it shares.
## The one place that decides what matches what.

const WORDS_SHARE := 0.02

var _entries: Array[KnowledgeEntry] = []
var _vectors: SentenceVectors
var _words: KnowledgeSearch
## Every title, `ask` and sentence, the entry each is from, and whether it is a sentence.
var _lines: PackedStringArray = []
var _line_entry: PackedInt32Array = []
var _line_is_text: Array[bool] = []
var _line_vectors: Array[PackedVector4Array] = []

static var _sentence_end := RegEx.create_from_string("(?<=[.!?])\\s+(?=[A-Z0-9])")


func _init(entries: Array[KnowledgeEntry], vectors: SentenceVectors) -> void:
	_entries = entries
	_vectors = vectors
	_words = KnowledgeSearch.new(entries)
	for i in entries.size():
		_add_line(entries[i].title, i, false)
		for ask in entries[i].asks:
			_add_line(ask, i, false)
		for sentence in sentences(entries[i].prose()):
			# "It is 6.2 metres across" fits nothing until it says what "it" is.
			_add_line("%s: %s" % [entries[i].title, sentence], i, true)


## {entries (the best `limit`, best first), sureness (the first one's rank)}, or {error}.
func find(question: String, limit: int) -> Dictionary:
	if _line_vectors.is_empty():
		_line_vectors = await _vectors.remembered(_lines)
	var asked := await _vectors.of([question])
	if _line_vectors.is_empty() or asked.is_empty():
		return {"error": _vectors.failure}
	var best_ask: PackedFloat32Array = []
	var best_text: PackedFloat32Array = []
	best_ask.resize(_entries.size())
	best_text.resize(_entries.size())
	for i in _lines.size():
		var likeness := SentenceVectors.likeness(asked[0], _line_vectors[i])
		var into := best_text if _line_is_text[i] else best_ask
		into[_line_entry[i]] = maxf(into[_line_entry[i]], likeness)
	var ranks := _words.scores(question)
	for i in ranks.size():
		ranks[i] = (best_ask[i] + best_text[i]) / 2.0 + WORDS_SHARE * ranks[i]
	var order := range(_entries.size())
	order.sort_custom(func(a: int, b: int) -> bool: return ranks[a] > ranks[b])
	var found: Array[KnowledgeEntry] = []
	for i: int in order.slice(0, limit):
		found.append(_entries[i])
	return {"entries": found, "sureness": ranks[order[0]]}


static func sentences(text: String) -> PackedStringArray:
	return _sentence_end.sub(text, "\n", true).split("\n", false)


func _add_line(line: String, entry: int, is_text: bool) -> void:
	_lines.append(line)
	_line_entry.append(entry)
	_line_is_text.append(is_text)
