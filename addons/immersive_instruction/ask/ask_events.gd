class_name AskEvents
extends RefCounted
## The EventBus events between whoever asks a question and the QuestionDesk.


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
