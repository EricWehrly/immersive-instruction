class_name KnowledgeSearch
extends RefCounted
## Finds the entries that share the most telling words with a question. No model.

## How much a word counts by where it stands in an entry.
const TITLE_WEIGHT := 3.0
const ASKS_WEIGHT := 2.0
const TEXT_WEIGHT := 1.0
## The usual BM25 constants: how soon repeats stop counting, and how much a long entry is held back.
const REPEAT_LIMIT := 1.2
const LENGTH_SHARE := 0.6

const FILLER_WORDS := "a an and any are as at be been being but by can could did do does doing done for from get gets
		getting go goes going got had has have having he her here him his how i if in into is isn it its just know ll
		made make makes making many may me might more most much my no not of off on one ones or our out over please
		put really s she should so some such t tell than that the their them then there these they thing things this
		those to too up us use used using very was way we were what whats when where which while who whose why will
		with would yes yet you your"
## Words people use for a word the entries use, both as `stem` leaves them.
const SAME_WORDS := {
	"nuke": "bomb", "weapon": "bomb", "price": "cost", "expensive": "cost", "money": "cost",
	"dangerou": "danger", "large": "big", "size": "big", "huge": "big", "massive": "big", "radiation": "radioactive",
	"vapor": "vapour", "center": "centre", "meter": "metre", "sunlight": "sun", "h2o": "water",
	"electrical": "electricity", "electric": "electricity", "temperature": "hot", "heat": "hot",
	"strong": "strongest", "stronger": "strongest", "bigger": "big", "biggest": "big", "hotter": "hot",
	"colder": "cold", "coldest": "cold", "longest": "long", "longer": "long", "blow": "explode",
	"built": "build", "invented": "invent", "inventor": "invent",
}

var entries: Array[KnowledgeEntry] = []

var _counts: Array[Dictionary] = []
var _lengths: PackedFloat32Array = []
var _mean_length := 1.0
var _entries_with: Dictionary = {}
var _filler: Dictionary = {}

static var _words := RegEx.create_from_string("[a-z0-9]+(?:\\.[0-9]+)?")


func _init(all: Array[KnowledgeEntry]) -> void:
	for word in _words.search_all(FILLER_WORDS):
		_filler[word.get_string()] = true
	entries = all
	var total := 0.0
	for entry in entries:
		var counts := {}
		_count(entry.title, TITLE_WEIGHT, counts)
		_count(" ".join(entry.asks), ASKS_WEIGHT, counts)
		_count(entry.text, TEXT_WEIGHT, counts)
		var length := 0.0
		for word: String in counts:
			length += counts[word]
			_entries_with[word] = int(_entries_with.get(word, 0)) + 1
		_counts.append(counts)
		_lengths.append(length)
		total += length
	_mean_length = maxf(total / maxf(entries.size(), 1.0), 1.0)


## The best `limit` entries, best first. Entries that share no telling word with the question are left out.
func find(question: String, limit: int) -> Array[KnowledgeEntry]:
	var wanted := words_of(question)
	var scored: Array[Array] = []
	for i in entries.size():
		var score := 0.0
		for word in wanted:
			var count := float(_counts[i].get(word, 0.0))
			if count > 0.0:
				var held_back := REPEAT_LIMIT * (1.0 - LENGTH_SHARE + LENGTH_SHARE * _lengths[i] / _mean_length)
				score += _rarity(word) * count * (REPEAT_LIMIT + 1.0) / (count + held_back)
		if score > 0.0:
			scored.append([score, i])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var found: Array[KnowledgeEntry] = []
	for pair in scored.slice(0, limit):
		found.append(entries[pair[1]])
	return found


## The share of the question's telling words that any entry has, rare words counting more. 0 to 1.
func known_share(question: String) -> float:
	var known := 0.0
	var all := 0.0
	for word in words_of(question):
		var rarity := _rarity(word)
		all += rarity
		if _entries_with.has(word):
			known += rarity
	return known / all if all > 0.0 else 0.0


## The telling words of a text, each once, cut down to a stem.
func words_of(text: String) -> PackedStringArray:
	var counts := {}
	_count(text, 1.0, counts)
	return PackedStringArray(counts.keys())


static func stem(word: String) -> String:
	for ending: String in ["ies", "ing", "ed", "es", "s"]:
		if word.ends_with(ending) and word.length() - ending.length() >= 3 and not word.ends_with("ss"):
			word = word.trim_suffix(ending) + ("y" if ending == "ies" else "")
			break
	if word.length() > 3 and word.ends_with("e"):
		word = word.trim_suffix("e")
	return word


func _count(text: String, weight: float, into: Dictionary) -> void:
	for found in _words.search_all(text.to_lower()):
		var word := found.get_string()
		if _filler.has(word):
			continue
		word = stem(SAME_WORDS.get(word, word))
		word = SAME_WORDS.get(word, word)
		into[word] = float(into.get(word, 0.0)) + weight


func _rarity(word: String) -> float:
	var having := float(_entries_with.get(word, 0))
	return log(1.0 + (entries.size() - having + 0.5) / (having + 0.5))
