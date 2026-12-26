class_name AnswerCheck
extends RefCounted
## Decides whether a model's answer may be shown: it has to point at a sentence it was given, and may not
## bring a number or a name of its own. Pure.

const NOTHING_FOUND := "the model found no answer in the entries"
const NEW_NUMBER := "a number that is not in the entry: %s"
const NEW_NAME := "a name that is not in the entry: %s"
## Names an answer may add: the entries just say "degrees", and not every one names the machine.
const ALWAYS_KNOWN := ["celsius", "tokamak"]

static var _number := RegEx.create_from_string("\\d[\\d,]*(?:\\.\\d+)?")
static var _name := RegEx.create_from_string("(?<![.!?:] )(?<!^)(?<![\"'(])\\b[A-Z][A-Za-z]{2,}")


## Why the answer must not be shown, empty when it may. `cites` is the entry it rests on, null for none.
static func refusal(question: String, answer: String, cites: KnowledgeEntry) -> String:
	if answer.strip_edges() == "" or cites == null:
		return NOTHING_FOUND
	var known := "%s\n%s\n%s" % [question, cites.title, cites.text]
	var numbers := numbers_in(known)
	for number in numbers_in(answer):
		if number not in numbers:
			return NEW_NUMBER % number
	var plain := known.to_lower() + " ".join(ALWAYS_KNOWN)
	for found in _name.search_all(answer):
		if not plain.contains(found.get_string().to_lower()):
			return NEW_NAME % found.get_string()
	return ""


static func numbers_in(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for found in _number.search_all(text):
		out.append(found.get_string().replace(",", ""))
	return out
