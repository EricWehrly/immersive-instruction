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
## A request for a thing and nothing finer about it; the group is the thing's name.
static var _naming := RegEx.create_from_string(
		"(?i)^(?:(?:can|could) you )?(?:please )?(?:what is|what's|what are|tell me about|show me|take me to|where is|where are"
		+ "|explain|what does|what do)? ?(?:the |a |an )?(.+?)(?: do| does)?[.?!]*$")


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
## Without the sentence model, shared words and names decide, and only a name is sure.
func find(question: String, limit: int) -> Dictionary:
	if _line_vectors.is_empty():
		_line_vectors = await _vectors.remembered(_lines)
	var asked := await _vectors.of([question])
	if _line_vectors.is_empty() or asked.is_empty():
		return _find_by_words(question, limit)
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
	# A bare name is too short to score well, and there is no doubt which entry it means.
	var named := _named_by(question)
	if named >= 0:
		ranks[named] = 1.0
	return _best(ranks, limit)


func _find_by_words(question: String, limit: int) -> Dictionary:
	var ranks := _words.scores(question)
	var named := _named_by(question)
	var most := 0.0
	for i in ranks.size():
		most = maxf(most, ranks[i])
	if named < 0 and most == 0.0:
		return {"error": _vectors.failure}
	# Word scores have no ceiling: scaled under CLOSE's margin, they order the picks and stay unsure.
	for i in ranks.size():
		ranks[i] = QuestionDesk.CLOSE + (QuestionDesk.SURE - QuestionDesk.CLOSE) * 0.5 * ranks[i] / maxf(most, 1.0)
	if named >= 0:
		ranks[named] = 1.0
	return _best(ranks, limit)


func _best(ranks: PackedFloat32Array, limit: int) -> Dictionary:
	var order := range(_entries.size())
	order.sort_custom(func(a: int, b: int) -> bool: return ranks[a] > ranks[b])
	var found: Array[KnowledgeEntry] = []
	for i: int in order.slice(0, limit):
		found.append(_entries[i])
	return {"entries": found, "sureness": ranks[order[0]]}


static func sentences(text: String) -> PackedStringArray:
	return _sentence_end.sub(text, "\n", true).split("\n", false)


# The entry `question` asks for by name, -1 for none.
func _named_by(question: String) -> int:
	var naming := _naming.search(question.strip_edges())
	if naming == null:
		return -1
	var name := naming.get_string(1).to_lower()
	for i in _entries.size():
		if name == _entries[i].title.to_lower() or name in _entries[i].called:
			return i
	return -1


func _add_line(line: String, entry: int, is_text: bool) -> void:
	_lines.append(line)
	_line_entry.append(entry)
	_line_is_text.append(is_text)
