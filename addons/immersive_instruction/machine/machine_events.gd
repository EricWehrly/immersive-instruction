class_name MachineEvents
extends RefCounted
## The EventBus events between a machine exhibit and whatever drives or shows it.

## Where a visitor on foot can be put.
enum Place { HALL, MAGNETS, CHAMBER }

## Following the power back from a socket, building the machine up one part at a time, taking the whole
## one apart, or turning it into another design.
enum Mode { TRACE, BUILD, TAKE_APART, CHANGE, START }


## Asked for: how far apart the whole machine should be, 0 to 1.
class SpreadAsked extends RefCounted:
	var spread: float

	func _init(value: float) -> void:
		spread = value


class PutBackAsked extends RefCounted:
	pass


## Asked for: how solid the front of the machine is drawn, 0 (gone) to 1 (whole).
class CutawayAsked extends RefCounted:
	var front: float

	func _init(value: float) -> void:
		front = value


## Asked for: another design, on show as soon as it is built. `mode` is the Mode it arrives in, -1 the one now.
class VariantAsked extends RefCounted:
	var variant: StringName
	var mode: int

	func _init(value: StringName, arrives_in: int = -1) -> void:
		variant = value
		mode = arrives_in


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


## Happened: a different set of workings is being drawn, one caption for each part. Empty when none is.
class WorkingsChanged extends RefCounted:
	var ids: Array[StringName]
	var captions: PackedStringArray

	func _init(drawn: Array[StringName], value: PackedStringArray) -> void:
		ids = drawn
		captions = value


class ModeAsked extends RefCounted:
	var mode: Mode

	func _init(value: Mode) -> void:
		mode = value


## Asked for: the next part while building, the next stop while tracing, the next swap while changing.
class StepAsked extends RefCounted:
	var step: int

	func _init(parts_in: int) -> void:
		step = parts_in


class NextStepAsked extends RefCounted:
	pass


## Asked for: the last part out again while building, the stop before while tracing, the last swap undone
## while changing.
class StepBackAsked extends RefCounted:
	pass


## Happened: the mode or what is built changed. `step` of `total` parts are in; `waiting` is the part that
## comes next, empty when the machine is complete or not being built. `parts` are all of them in building order.
class AssemblyChanged extends RefCounted:
	var mode: Mode
	var step: int
	var total: int
	var waiting: StringName
	var parts: Array[MachinePart]

	func _init(now: Mode, in_order: Array[MachinePart], parts_in: int, next_part: StringName) -> void:
		mode = now
		parts = in_order
		step = parts_in
		total = in_order.size()
		waiting = next_part


## Happened: the trace of the power stands at another stop (`index` from 0). `question` is what this stop
## leaves open; `next` is the stop that answers it, empty at the last. `imagined` when no machine of this
## kind has ever had one.
class TraceStopChanged extends RefCounted:
	var index: int
	var total: int
	var id: StringName
	var question: String
	var next: StringName
	var imagined: bool

	func _init(at: int, of_stops: int, stop: StringName, leaves_open: String, next_stop: StringName,
			is_imagined: bool) -> void:
		index = at
		total = of_stops
		id = stop
		question = leaves_open
		next = next_stop
		imagined = is_imagined


## Asked for: which design the one on show should turn into.
class SwapAsked extends RefCounted:
	var to: StringName

	func _init(value: StringName) -> void:
		to = value


## Happened: `step` of the `steps` from one design to the other are done, with the second one's parts drawn
## at `scale` times their true size.
class SwapChanged extends RefCounted:
	var from: StringName
	var to: StringName
	var step: int
	var steps: Array[DesignDiffStep]
	var scale: float

	func _init(first: StringName, second: StringName, done: int, all: Array[DesignDiffStep],
			drawn_scale: float) -> void:
		from = first
		to = second
		step = done
		steps = all
		scale = drawn_scale


## Asked for: the power plant shown round the machine, or hidden. Tracing and walking always show it.
class PlantAsked extends RefCounted:
	var on: bool

	func _init(value: bool) -> void:
		on = value


class PlantChanged extends RefCounted:
	var shown: bool

	func _init(value: bool) -> void:
		shown = value


## Asked for: what the monitor in the socket should measure, by EnergySource id.
class SourceAsked extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


class SourceChanged extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


## Happened: a part left its place, or came home to it.
class PartMoved extends RefCounted:
	var part: MachinePart
	var home: bool

	func _init(moved: MachinePart, is_home: bool) -> void:
		part = moved
		home = is_home


## Happened: the asked spread or the cutaway changed.
class DisassemblyChanged extends RefCounted:
	var spread: float
	var front: float
	var cutaway: bool

	func _init(value: float, cut_front: float) -> void:
		spread = value
		front = cut_front
		cutaway = cut_front < 1.0


## Happened: the selection changed. An empty id means nothing is selected.
class PartChosen extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


## Asked for: one part shown on its own, or with an empty id all of them again.
class PresentAsked extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


## Happened: one part is shown on its own, or with an empty id none is.
class PartPresented extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


## Asked for: the trace of the power at this stop. An id that is no stop is left alone.
class StopAsked extends RefCounted:
	var id: StringName

	func _init(value: StringName) -> void:
		id = value


## Asked for: the start-up switch at this place flipped.
class SwitchAsked extends RefCounted:
	var index: int

	func _init(value: int) -> void:
		index = value


## Happened: the start-up is on show or not, with this many switches on.
class StartUpChanged extends RefCounted:
	var active: bool
	## False for a design with no start-up.
	var available: bool
	var level: int
	var says: String
	## The ids whose workings are drawn.
	var working: Array[StringName]
	## Whether steam goes through the plant.
	var steam: bool

	func _init(on_show: bool, has_one: bool, switches_on: int, said: String, drawn: Array[StringName],
			steaming: bool) -> void:
		active = on_show
		available = has_one
		level = switches_on
		says = said
		working = drawn
		steam = steaming


## Happened: a design is now on show.
class ExhibitShown extends RefCounted:
	var design: MachineDesign

	func _init(shown: MachineDesign) -> void:
		design = shown


## Asked for: walk, starting at (or moving to) a place.
class VisitAsked extends RefCounted:
	var place: Place

	func _init(value: Place) -> void:
		place = value


## Asked for: stop walking and look from outside again.
## Asked for: keep the visitor's feet on the ground, or let them fly.
class GroundedAsked extends RefCounted:
	var on: bool

	func _init(value: bool) -> void:
		on = value


class VisitEndAsked extends RefCounted:
	pass


## Happened: the visitor got on their feet, moved to another place or left.
class VisitChanged extends RefCounted:
	var on_foot: bool
	var place: Place

	func _init(walking: bool, at: Place) -> void:
		on_foot = walking
		place = at


## Happened: the visitor points at another part, or at none (empty).
class PointedAt extends RefCounted:
	var id: StringName

	func _init(part_id: StringName) -> void:
		id = part_id


## Happened: the guide is now talking about this part, or about none (empty). Selects nothing.
class PartSpokenOf extends RefCounted:
	var id: StringName

	func _init(part_id: StringName) -> void:
		id = part_id
