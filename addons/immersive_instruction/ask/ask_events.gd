class_name AskEvents
extends RefCounted
## The EventBus events between whoever asks a question and the QuestionDesk.


## Asked for: an answer to a typed question.
class QuestionAsked extends RefCounted:
	var question: String

	func _init(value: String) -> void:
		question = value


## Happened: the question has an answer, and the entry it rests on.
class AnswerFound extends RefCounted:
	var question: String
	var answer: String
	var cites: KnowledgeEntry

	func _init(asked: String, value: String, entry: KnowledgeEntry) -> void:
		question = asked
		answer = value
		cites = entry


## Happened: the model could not be reached or gave no usable reply, which says nothing about the entries.
class AnswerFailed extends RefCounted:
	var question: String

	func _init(asked: String) -> void:
		question = asked


## Happened: there is no answer in the entries. The question is in the gap log.
class GapFound extends RefCounted:
	var question: String

	func _init(asked: String) -> void:
		question = asked
