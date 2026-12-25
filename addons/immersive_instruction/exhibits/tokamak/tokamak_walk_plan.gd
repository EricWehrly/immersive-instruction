class_name TokamakWalkPlan
extends RefCounted
## Where a person can go in one tokamak design: the two deck rings and their rails, the three places to
## stand and the lights that show what is closed in. Sizes come from the spec and its section. Pure.

const DECK_THICKNESS := 0.08
const MIDPLANE_DECK := -0.85
## What a standing person needs over a deck, clear of the poloidal rings.
const HEADROOM := 1.8
const PLASMA_LIGHT := Color(1.0, 0.45, 0.8)
const WORK_LIGHT := Color(0.85, 0.9, 1.0)
## In the chamber: how far down to look, and how far inward as a share of the angle that grazes the inner wall.
const LOOK_DOWN := 0.22
const LOOK_INWARD := 0.6

## {height, inner, outer, inner_rail, outer_rail}: rails are [from, to] angles, empty when there is none.
var decks: Array[Dictionary] = []
## Keyed by MachineEvents.Place: {feet, look}.
var places: Dictionary = {}
## {at, colour, energy, range, specular}
var lights: Array[Dictionary] = []

var _spec: TokamakSpec
var _section: TokamakSection


## `radius` is the whole machine's horizontal reach from its axis.
static func make(spec: TokamakSpec, floor_height: float, radius: float, cutaway: bool) -> TokamakWalkPlan:
	var plan := TokamakWalkPlan.new()
	plan._spec = spec
	plan._section = TokamakSection.new(spec)
	plan._hall(floor_height, radius)
	plan._magnets()
	plan._chamber(cutaway)
	plan._light()
	return plan


func _hall(floor_height: float, radius: float) -> void:
	var feet := Vector3(0.0, floor_height, radius + maxf(radius * 0.25, 2.5))
	var target := Vector3(0.0, floor_height * 0.35, 0.0)
	places[MachineEvents.Place.HALL] = {"feet": feet, "look": target - feet - Vector3.UP * 1.6}


# Beside the coils between the poloidal rings if a person fits there, else outside the rings, else on the
# nearest height that is free of them.
func _magnets() -> void:
	var cryostat := INF
	if _spec.has("cryostat_radius"):
		cryostat = _spec.num("cryostat_radius") - _spec.num("cryostat_wall") - 0.1
	var inner := _spec.num("tf_outer_radius") + 0.1
	var outer := minf(inner + 2.0, cryostat)
	var height := MIDPLANE_DECK
	if not _clear_of_rings(height, inner, outer):
		var beyond := 0.0
		for ring: Vector4 in _spec.rings():
			beyond = maxf(beyond, ring.x + ring.z + 0.1)
		if minf(beyond + 1.4, cryostat) - beyond >= 0.9:
			inner = beyond
			outer = minf(beyond + 1.4, cryostat)
		else:
			height = _free_height(inner, outer)
	var whole := [0.0, TAU]
	decks.append({"height": height, "inner": inner, "outer": outer, "inner_rail": whole, "outer_rail": whole})
	var feet := SolidSweep.at_angle(Vector2(lerpf(inner, outer, 0.6), height), PI * 0.5)
	places[MachineEvents.Place.MAGNETS] = {"feet": feet, "look": -SolidSweep.radial(PI * 0.5)}


func _chamber(cutaway: bool) -> void:
	var minor := _spec.num("minor_radius")
	var height := -INF
	for point in _section.divertor_face():
		height = maxf(height, point.y)
	height += 0.2 * minor
	var inner := _spec.num("major_radius") - 0.6 * minor
	var outer := minf(_wall_radius(height), _wall_radius(height - DECK_THICKNESS)) - 0.02
	var cut := deg_to_rad(TokamakBuilder.CUT_HALF_DEG)
	decks.append({"height": height, "inner": inner, "outer": outer, "inner_rail": [0.0, TAU],
			"outer_rail": [-cut, cut] if cutaway else []})
	var stand := clampf(_spec.num("major_radius"), inner + 0.3, outer - 0.3)
	var along := Vector3(cos(PI), 0.0, -sin(PI))
	var inward := LOOK_INWARD * acos((_spec.num("major_radius") - minor) / stand)
	places[MachineEvents.Place.CHAMBER] = {"feet": SolidSweep.at_angle(Vector2(stand, height), PI),
			"look": along * cos(inward) - SolidSweep.radial(PI) * sin(inward) + Vector3.DOWN * LOOK_DOWN}


func _light() -> void:
	var major := _spec.num("major_radius")
	var minor := _spec.num("minor_radius")
	for i in 6:
		lights.append({"at": SolidSweep.at_angle(Vector2(major, minor * 0.3), TAU * i / 6.0), "colour": PLASMA_LIGHT,
				"energy": 0.8, "range": minor * 4.0, "specular": 0.5})
	var half := _spec.num("tf_half_height")
	var reach := _spec.num("tf_outer_radius") * 1.1
	for height: float in [-half * 0.8, half * 0.3]:
		for i in 4:
			lights.append({"at": SolidSweep.at_angle(Vector2(reach, height), TAU * (i + 0.5) / 4.0),
					"colour": WORK_LIGHT, "energy": 1.0, "range": half * 1.6, "specular": 0.12})


func _clear_of_rings(height: float, inner: float, outer: float) -> bool:
	for ring: Vector4 in _spec.rings():
		if ring.x + ring.z > inner and ring.x - ring.z < outer \
				and ring.y + ring.w > height and ring.y - ring.w < height + HEADROOM:
			return false
	return true


func _free_height(inner: float, outer: float) -> float:
	var best := INF
	for ring: Vector4 in _spec.rings():
		for height: float in [ring.y + ring.w + 0.05, ring.y - ring.w - HEADROOM - 0.05]:
			if _clear_of_rings(height, inner, outer) and absf(height - MIDPLANE_DECK) < absf(best - MIDPLANE_DECK):
				best = height
	return best


# The outboard radius of the plasma-facing wall at one height.
func _wall_radius(height: float) -> float:
	var outline := _section.wall_outline(_section.blanket_inner(), 360)
	var out := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if (a.y - height) * (b.y - height) <= 0.0 and a.y != b.y:
			out = maxf(out, lerpf(a.x, b.x, (height - a.y) / (b.y - a.y)))
	return out
