class_name MachineEvents
extends RefCounted
## The EventBus events between a machine exhibit and whatever drives or shows it.

## Where a visitor on foot can be put.
enum Place { HALL, MAGNETS, CHAMBER }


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


## Asked for: everything that moves running, or stopped.
class RunAsked extends RefCounted:
	var running: bool

	func _init(value: bool) -> void:
		running = value


## Happened: the machine's clock was told to run or stop.
class RunChanged extends RefCounted:
	var running: bool

	func _init(value: bool) -> void:
		running = value


## Happened: a different set of workings is being drawn. Empty when none is.
class WorkingsChanged extends RefCounted:
	var captions: PackedStringArray

	func _init(value: PackedStringArray) -> void:
		captions = value


## Asked for: build the machine up one part at a time, or (false) take the whole one apart.
class ModeAsked extends RefCounted:
	var building: bool

	func _init(value: bool) -> void:
		building = value


## Asked for, while building: put in the part that waits.
class NextStepAsked extends RefCounted:
	pass


## Asked for, while building: take the last part out again.
class StepBackAsked extends RefCounted:
	pass


## Happened: the mode or what is built changed. `step` of `total` parts are in; `waiting` is the part that
## comes next, empty when the machine is complete or not being built.
class AssemblyChanged extends RefCounted:
	var building: bool
	var step: int
	var total: int
	var waiting: StringName

	func _init(is_building: bool, parts_in: int, of_parts: int, next_part: StringName) -> void:
		building = is_building
		step = parts_in
		total = of_parts
		waiting = next_part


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


## Asked for: walk, starting at (or moving to) a place.
class VisitAsked extends RefCounted:
	var place: Place

	func _init(value: Place) -> void:
		place = value


## Asked for: stop walking and look from outside again.
class VisitEndAsked extends RefCounted:
	pass


## Happened: the visitor got on their feet, moved to another place or left.
class VisitChanged extends RefCounted:
	var on_foot: bool
	var place: Place

	func _init(walking: bool, at: Place) -> void:
		on_foot = walking
		place = at
