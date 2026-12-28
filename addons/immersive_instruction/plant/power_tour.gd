class_name PowerTour
extends Node3D
## Following the power back from the socket to where the heat is made: which stop it stands at, and the camera's way
## from one to the next. It has the camera rig only while `tracing`.

const MOVE_SECONDS := 3.0
## A move shorter than this goes straight; a longer one swings out by this much more per metre, so that it
## passes round the machine and not through it.
const STRAIGHT_METRES := 15.0
const SWING := 1.5
const SWING_PITCH := 0.4
## What the stops inside the machine leave open. The plant's own entries carry theirs.
const QUESTIONS := {
	&"tokamak.blanket": "Neutrons stop in the wall blocks and heat them. Where do the neutrons come from?",
	&"tokamak.plasma": "Two kinds of hydrogen join here, and that is where your joules began. What does it take to hold this?",
	&"fission.water": "The water takes its heat from the fuel as it comes up between the rods. What heats the fuel?",
	&"fission.fuel": "Heavy atoms split here, and that is where your joules began. What does it take to keep this steady, and to hold it in?",
}

var tracing := false
## The stop the tour stands at or is on its way to. Kept while doing something else, and across designs.
var index := 0
var stops: Array[PowerTraceStation] = []

var _rig: OrbitCamera
var _disassembly: MachineDisassembly
var _home: Node3D
## 0 at the stop left, 1 at the one asked for.
var _along := 1.0
var _from := PowerTraceStation.new()
var _front_before := 1.0
var _yaw_before := 0.0
var _pitch_before := 0.0
var _on_foot := false
var _has_plants := false


## `home` is what the rig follows when no trace has it. This node itself is what it follows meanwhile.
func _init(rig: OrbitCamera, home: Node3D, disassembly: MachineDisassembly) -> void:
	_rig = rig
	_home = home
	_disassembly = disassembly


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.NextStepAsked, _on_next_step_asked)
	EventBus.subscribe(MachineEvents.StepBackAsked, _on_step_back_asked)
	EventBus.subscribe(MachineEvents.StopAsked, _on_stop_asked)
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.subscribe(InteractivePartActivated, _on_part_activated)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.NextStepAsked, _on_next_step_asked)
	EventBus.unsubscribe(MachineEvents.StepBackAsked, _on_step_back_asked)
	EventBus.unsubscribe(MachineEvents.StopAsked, _on_stop_asked)
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.unsubscribe(InteractivePartActivated, _on_part_activated)


## Everything must be in the tree, with the machine assembled.
func set_machine(plant: PowerPlant, outlet: DemoOutlet, machine: Node3D, design: MachineDesign) -> void:
	stops = PowerTrace.stations(plant, outlet, machine, design)
	_has_plants = design.has_plants
	index = mini(index, stops.size() - 1)


## Stands at the current stop without the way there.
func arrive() -> void:
	_along = 1.0
	_place(stops[index])
	_rig.snap_to_target()


func is_moving() -> bool:
	return _along < 1.0


## Moves the camera on. Once there, the visitor may turn and zoom it.
func step(delta: float) -> void:
	if not is_moving():
		return
	_along = minf(_along + delta / MOVE_SECONDS, 1.0)
	_place(between(_from, stops[index], smoothstep(0.0, 1.0, _along)))
	_rig.snap_to_target()


## Where the camera is `along` (0 to 1) the way from one station to another.
static func between(from: PowerTraceStation, to: PowerTraceStation, along: float) -> PowerTraceStation:
	var out := PowerTraceStation.new()
	var swing := maxf(from.focus.distance_to(to.focus) - STRAIGHT_METRES, 0.0) * SWING
	var middle := sin(PI * along)
	out.id = to.id
	out.focus = from.focus.lerp(to.focus, along)
	out.distance = minf(lerpf(from.distance, to.distance, along) + swing * middle,
			OrbitCameraDragInput.MAX_FOLLOW_DISTANCE)
	out.yaw = lerp_angle(from.yaw, to.yaw, along)
	out.pitch = lerpf(from.pitch, to.pitch, along) + (SWING_PITCH * middle if swing > 0.0 else 0.0)
	return out


func _place(at: PowerTraceStation) -> void:
	global_position = at.focus
	_rig.orbit_height = 0.0
	_rig.follow_distance = at.distance
	_rig.yaw = at.yaw
	_rig.pitch = at.pitch


func _go(to: int) -> void:
	if not tracing or _on_foot or to < 0 or to >= stops.size() or to == index:
		return
	_from.focus = global_position
	_from.distance = _rig.follow_distance
	_from.yaw = _rig.yaw
	_from.pitch = _rig.pitch
	_along = 0.0
	index = to
	_show_stop()


func _show_stop() -> void:
	var stop := stops[index].id
	var inside := QUESTIONS.has(stop)
	var front := minf(_front_before, MachineDisassembly.CUT_FRONT) if inside else _front_before
	if front != _disassembly.front:
		EventBus.emit(MachineEvents.CutawayAsked.new(front))
	_disassembly.select(stop)
	EventBus.emit(MachineEvents.TraceStopChanged.new(index, stops.size(), stop,
			QUESTIONS[stop] if inside else KnowledgeEntry.load_entry(stop).need,
			stops[index + 1].id if index + 1 < stops.size() else &"", not inside and not _has_plants))


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	var wanted := event.mode == MachineEvents.Mode.TRACE
	if wanted and not tracing:
		_front_before = _disassembly.front
		_yaw_before = _rig.yaw
		_pitch_before = _rig.pitch
		_rig.set_target(self)
	elif tracing and not wanted:
		_rig.yaw = _yaw_before
		_rig.pitch = _pitch_before
		_rig.set_target(_home)
		if _disassembly.front != _front_before:
			EventBus.emit(MachineEvents.CutawayAsked.new(_front_before))
	tracing = wanted
	if tracing:
		_show_stop()
		arrive()


func _on_next_step_asked(_event: MachineEvents.NextStepAsked) -> void:
	_go(index + 1)


func _on_step_back_asked(_event: MachineEvents.StepBackAsked) -> void:
	_go(index - 1)


func _on_stop_asked(event: MachineEvents.StopAsked) -> void:
	for i in stops.size():
		if stops[i].id != event.id:
			continue
		if tracing:
			_go(i)
		else:
			index = i
			EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TRACE))


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	_on_foot = event.on_foot


func _on_part_activated(event: InteractivePartActivated) -> void:
	for i in stops.size():
		if stops[i].id == event.part.id:
			_go(i)
