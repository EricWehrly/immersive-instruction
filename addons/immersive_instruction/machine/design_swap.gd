class_name DesignSwap
extends Node3D
## Holds two built machines and turns the first into the second one DesignDiffStep at a time: the leaving
## part goes out along its own travel and vanishes, the arriving one comes in along its own.
##
## What is on show is a function of one number, how far through the steps, so going back undoes exactly.

const STEP_RATE := 2.2
const SCALE_RATE := 2.0
const SETTLED := 0.0005
## The share of a step the leaving part takes from its start, and the arriving part to its end.
const MOVE_SHARE := 0.65
## How far out a part is when it starts to fade.
const FADE_FROM := 0.55

## Size the second machine is drawn at, against its true size. 1 unless both are tokamaks.
var shown_scale := 1.0

var _from: Node3D
var _to: Node3D
var _steps: Array[DesignDiffStep] = []
var _asked := 0
var _at := 0.0
var _at_ease := MotionEase.new()
var _matched := 1.0
var _true_size := false
var _scale_ease := MotionEase.new()
## Every part's boxes while it is home, at true size.
var _home: Dictionary[MachinePart, Array] = {}
var _from_reach := 0.0
var _to_reach := 0.0
## Parts away from home, so that leaving and coming home are each told of once.
var _away: Dictionary[MachinePart, bool] = {}


## Takes the two machines, both assembled, the first on show. One that already stands somewhere stays there
## and is not freed with this.
func make(from_root: Node3D, to_root: Node3D, steps: Array[DesignDiffStep]) -> void:
	_from = from_root
	_to = to_root
	_steps = steps
	for machine: Node3D in [_from, _to]:
		if machine.get_parent() == null:
			add_child(machine)
	var from_radius := _major_radius(_from)
	var to_radius := _major_radius(_to)
	_matched = from_radius / to_radius if from_radius > 0.0 and to_radius > 0.0 else 1.0
	_from_reach = _keep_home(_from)
	_to_reach = _keep_home(_to)
	set_step(0, true)


func steps() -> Array[DesignDiffStep]:
	return _steps


## `count` steps done, 0 to all of them.
func set_step(count: int, at_once: bool = false) -> void:
	_asked = clampi(count, 0, _steps.size())
	_true_size = false
	if at_once:
		_at = _asked
		shown_scale = _matched
		_at_ease.reset()
		_scale_ease.reset()
		_apply()


## Once every step is done, eases the second machine to its true size.
func settle_true_size() -> void:
	if _asked == _steps.size():
		_true_size = true


## Size the second machine is drawn at once everything has settled.
func asked_scale() -> float:
	return 1.0 if _true_size else _matched


## The boxes of the parts in place once the step asked for is done, as they will be drawn.
func boxes() -> Array[AABB]:
	var left: Array[StringName] = []
	var arrived: Array[StringName] = []
	for i in _asked:
		left.append(_steps[i].leaves)
		arrived.append(_steps[i].arrives)
	var out: Array[AABB] = []
	for part: MachinePart in _from.get_children():
		if part.id not in left:
			out.append_array(_home[part])
	for part: MachinePart in _to.get_children():
		if part.id in arrived:
			for box: AABB in _home[part]:
				out.append(AABB(box.position * asked_scale(), box.size * asked_scale()))
	return out


## The farthest from the axis that either machine is drawn at any step.
func widest_reach() -> float:
	return maxf(_from_reach, _to_reach * maxf(_matched, 1.0))


## How far from the axis the machine reaches now, going from the first to the second with the steps.
func shown_reach() -> float:
	return lerpf(_from_reach, _to_reach * shown_scale, _share())


## How big to draw a person beside it: true to the first machine at the start and to the second at the end.
func person_scale() -> float:
	return pow(shown_scale, _share())


func set_cutaway(front: float) -> void:
	for machine: Node3D in [_from, _to]:
		for part: MachinePart in machine.get_children():
			part.set_cutaway(front)


func is_settled() -> bool:
	return _at == _asked and shown_scale == asked_scale()


func advance(delta: float) -> void:
	if is_settled():
		return
	_at = _approach(_at_ease, _at, _asked, STEP_RATE, delta)
	shown_scale = _approach(_scale_ease, shown_scale, asked_scale(), SCALE_RATE, delta)
	_apply(true)


func _process(delta: float) -> void:
	advance(delta)


func _share() -> float:
	return _at / _steps.size()


# Its parts' home boxes, for `boxes`, and how far out they reach.
func _keep_home(machine: Node3D) -> float:
	var reach := 0.0
	for part: MachinePart in machine.get_children():
		_home[part] = part.boxes()
		for box: AABB in _home[part]:
			reach = maxf(reach, MachinePart.reach_of(box))
	return reach


func _apply(tell: bool = false) -> void:
	_to.scale = Vector3.ONE * shown_scale
	# How far out each part is, 0 home to 1 gone. Every part of the second machine starts gone.
	var leaving: Dictionary = {}
	var arriving: Dictionary = {}
	for i in _steps.size():
		var done := clampf(_at - i, 0.0, 1.0)
		if _steps[i].leaves != &"":
			leaving[_steps[i].leaves] = smoothstep(0.0, MOVE_SHARE, done)
		if _steps[i].arrives != &"":
			arriving[_steps[i].arrives] = 1.0 - smoothstep(1.0 - MOVE_SHARE, 1.0, done)
	_place(_from, leaving, 0.0, tell)
	_place(_to, arriving, 1.0, tell)


func _place(machine: Node3D, out: Dictionary, otherwise: float, tell: bool) -> void:
	for part: MachinePart in machine.get_children():
		var progress: float = out.get(part.id, otherwise)
		part.set_present(progress < 1.0)
		part.set_progress(progress)
		part.set_ghost(smoothstep(FADE_FROM, 1.0, progress))
		var is_away := progress > 0.0
		if tell and is_away != _away.get(part, false) and part.can_move():
			EventBus.emit(MachineEvents.PartMoved.new(part, not is_away))
		_away[part] = is_away


func _approach(ease_state: MotionEase, current: float, target: float, rate: float, delta: float) -> float:
	var next: float = ease_state.toward(current, target, rate, delta)
	if absf(next - target) < SETTLED:
		ease_state.reset()
		return target
	return next


# Read off the plasma's own mesh, halfway between its inner and outer edge; 0 for a machine without one.
static func _major_radius(machine: Node3D) -> float:
	for part: MachinePart in machine.get_children():
		if part.id != &"tokamak.plasma":
			continue
		var mesh := part.mesh_instances()[0].mesh
		var nearest := INF
		var farthest := 0.0
		for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var radius := Vector2(point.x, point.z).length()
			nearest = minf(nearest, radius)
			farthest = maxf(farthest, radius)
		return (nearest + farthest) * 0.5
	return 0.0
