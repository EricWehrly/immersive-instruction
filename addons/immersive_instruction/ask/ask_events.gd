class_name AskEvents
extends RefCounted
## The EventBus events between whoever asks a question and the QuestionDesk.

## What the voice is doing. DONE: quiet, with the last thing it said still there to hear again.
enum Speech {NONE, SPEAKING, PAUSED, DONE}


## Asked for: an answer to a typed question.
class QuestionAsked extends RefCounted:
	var question: String

	func _init(value: String) -> void:
		question = value


## Happened: the entry that answers the question, or when it is not `sure`, the closest few, best first.
class AnswerFound extends RefCounted:
	var question: String
	var entries: Array[KnowledgeEntry]
	var sure: bool

	func _init(asked: String, found: Array[KnowledgeEntry], is_sure: bool) -> void:
		question = asked
		entries = found
		sure = is_sure


## Happened: the visitor picked one of the closest entries to read.
class EntryPicked extends RefCounted:
	var entry: KnowledgeEntry

	func _init(value: KnowledgeEntry) -> void:
		entry = value


## Happened: the sentence model could not be reached, which says nothing about the entries.
class AnswerFailed extends RefCounted:
	var question: String

	func _init(asked: String) -> void:
		question = asked


## Happened: there is no answer in the entries. The question is in the gap log.
class GapFound extends RefCounted:
	var question: String

	func _init(asked: String) -> void:
		question = asked


## Happened: the talk key went down (`on`), or came up.
class Listening extends RefCounted:
	var on: bool

	func _init(value: bool) -> void:
		on = value


## Happened: what was said into the microphone gave no question. `why` is for the visitor.
class NothingHeard extends RefCounted:
	var why: String

	func _init(value: String) -> void:
		why = value


## Happened: a question said "this" while the visitor pointed at a part.
class SubjectHeard extends RefCounted:
	var id: StringName

	func _init(part_id: StringName) -> void:
		id = part_id


## Happened: the voice reached the word `from`..`to` of `text`. `to` is 0 when it is done with the text.
class WordSpoken extends RefCounted:
	var text: String
	var from: int
	var to: int

	func _init(line: String, start: int, end: int) -> void:
		text = line
		from = start
		to = end


## Asked for: pause the voice, or go on. Once it is done, say it again from character `at`. `text` is what was
## clicked, empty for whatever the voice is at.
class SpeechToggleAsked extends RefCounted:
	var text: String
	var at: int

	func _init(line: String, character: int) -> void:
		text = line
		at = character


## Asked for: take the voice to character `at` of `text`. `held` keeps it quiet there.
class SpeechSeekAsked extends RefCounted:
	var text: String
	var at: int
	var held: bool

	func _init(line: String, character: int, hold: bool) -> void:
		text = line
		at = character
		held = hold


## Happened: the voice started, paused, went on or finished.
class SpeechChanged extends RefCounted:
	var state: Speech

	func _init(value: Speech) -> void:
		state = value


## Happened: one of the things the guide needs works, or does not, and why.
class FeatureChecked extends RefCounted:
	var feature: String
	var works: bool
	var detail: String

	func _init(name: String, ok: bool, more: String) -> void:
		feature = name
		works = ok
		detail = more
