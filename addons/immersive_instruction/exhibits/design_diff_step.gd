class_name DesignDiffStep
extends RefCounted
## One step of turning a design into another: the part that leaves, the part that arrives, and why.
## Either id may be empty, never both.

var leaves: StringName
var arrives: StringName
var text: String


static func make(out_id: StringName, in_id: StringName, why: String) -> DesignDiffStep:
	var step := DesignDiffStep.new()
	step.leaves = out_id
	step.arrives = in_id
	step.text = why
	return step
