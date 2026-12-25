class_name MachineEvents
extends RefCounted
## The EventBus events between a machine exhibit and whatever drives or shows it.


## Asked for: how far apart the whole machine should be, 0 to 1.
class SpreadAsked extends RefCounted:
	var spread: float

	func _init(value: float) -> void:
		spread = value


class PutBackAsked extends RefCounted:
	pass


class CutawayAsked extends RefCounted:
	var on: bool

	func _init(value: bool) -> void:
		on = value


class VariantAsked extends RefCounted:
	var variant: StringName

	func _init(value: StringName) -> void:
		variant = value


## Happened: the asked spread or the cutaway changed.
class DisassemblyChanged extends RefCounted:
	var spread: float
	var cutaway: bool

	func _init(value: float, cut: bool) -> void:
		spread = value
		cutaway = cut


## Happened: the selection changed. An empty id means nothing is selected.
class PartChosen extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


## Happened: an exhibit is now on show. `numbers` rows are {label, value, estimated}.
class ExhibitShown extends RefCounted:
	var variant: StringName
	var title: String
	var numbers: Array[Dictionary]

	func _init(shown: StringName, shown_as: String, rows: Array[Dictionary]) -> void:
		variant = shown
		title = shown_as
		numbers = rows
