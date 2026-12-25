class_name FissionWorkings
extends RefCounted
## Turns a FissionSpec into the drawings of what its parts do. Pure. The moving things run along the open
## faces of the cutaway, because everywhere else they would be hidden inside the fuel.

const NEUTRONS := preload("res://addons/immersive_instruction/workings/shaders/neutron_flight.gdshader")
const SOAKED_UP := Color(0.3, 0.6, 0.5)
const SEED := 11

## Each chain is this many splits, the last one setting off the first again.
const CHAINS := 60
const SPLITS_PER_CHAIN := 3
const NEUTRON_SPEED := 1.3
## Seconds between a neutron landing and the ones it sets free.
const SPLIT_PAUSE := 0.2
const FLIGHT_METRES := Vector2(0.35, 1.5)
## How far off a fuel bundle's face a neutron starts and stops, so that it is seen.
const OFF_FACE := 0.03

const STREAM_RADIUS := 0.022
const DASH_METRES := 0.55
const WATER_SPEED := 1.1
const LANES := 3
## By lane: how far out a stream goes down, how far out it comes up, and how deep it turns, in metres.
const LANE_DOWN: Array[float] = [1.95, 1.88, 1.81]
const LANE_UP: Array[float] = [0.55, 0.95, 1.35]
const LANE_DEPTH: Array[float] = [1.1, 0.8, 0.5]
const STREAMS_ROUND := 12
## How far a stream stands clear of the cut face: beside the barrel, and in the core, where whole bundles
## stick out past it.
const CLEAR_OF_WALL := 0.05
const CLEAR_OF_FUEL := 0.17

var _spec: FissionSpec
var _kept: Dictionary = {}


static func build(spec: FissionSpec) -> Array[PartWorking]:
	var builder := FissionWorkings.new()
	builder._spec = spec
	return [builder._fuel(), builder._water()]


func _fuel() -> PartWorking:
	var working := PartWorking.make(&"fission.fuel",
			"a neutron splits an atom, and that throws out more. One goes on to split the next; the rest are soaked up.")
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var faces := _open_faces()
	# Those that go on to split an atom, then those that are soaked up.
	var starts := [PackedColorArray(), PackedColorArray()]
	var ends := [PackedColorArray(), PackedColorArray()]
	var made := 0
	while made < CHAINS:
		var chain := _chain(faces, random)
		if chain.is_empty():
			continue
		made += 1
		var cycle := 0.0
		for i in chain.size():
			cycle += _seconds(chain[i], chain[(i + 1) % chain.size()])
		var rate := MachineClock.looped(1.0 / cycle)
		var at := random.randf() * cycle
		for i in chain.size():
			var from := chain[i]
			var phase := fposmod(-at * rate, 1.0)
			for soaked in 2:
				var to := _point(faces, random) if soaked == 1 else chain[(i + 1) % chain.size()]
				if soaked == 1 and not _can_fly(from, to):
					continue
				starts[soaked].append(Color(from.x, from.y, from.z, phase))
				ends[soaked].append(Color(to.x, to.y, to.z, rate))
			at += _seconds(from, chain[(i + 1) % chain.size()])
	var reach := AABB(Vector3(-2.5, -3.0, -2.5), Vector3(5.0, 6.0, 5.0))
	for soaked in 2:
		var material := ShaderMaterial.new()
		material.shader = NEUTRONS
		material.set_shader_parameter(&"speed_m", NEUTRON_SPEED)
		material.set_shader_parameter(&"size_m", 0.018)
		material.set_shader_parameter(&"tail_m", 0.3)
		if soaked == 1:
			material.set_shader_parameter(&"colour", SOAKED_UP)
			material.set_shader_parameter(&"flash_s", 0.001)
		working.add_drawing(WorkingShapes.swarm(material, starts[soaked], ends[soaked], 2, reach))
	return working


# Points a neutron can fly between one after the other, and back to the first; empty when the try failed.
func _chain(faces: Array[Transform3D], random: RandomNumberGenerator) -> Array[Vector3]:
	var out: Array[Vector3] = [_point(faces, random)]
	for i in range(1, SPLITS_PER_CHAIN):
		var next := _point(faces, random)
		if not _can_fly(out[-1], next):
			return []
		out.append(next)
	if not _can_fly(out[-1], out[0]):
		return []
	return out


static func _seconds(from: Vector3, to: Vector3) -> float:
	return from.distance_to(to) / NEUTRON_SPEED + SPLIT_PAUSE


# Every bundle face the cutaway lays open: origin at its middle, Z pointing out of it.
func _open_faces() -> Array[Transform3D]:
	var pitch := _spec.num("assembly_pitch")
	var places := FissionBuilder.bundle_places(_spec)
	for at in places:
		if not FissionBuilder.in_wedge(at):
			_kept[at] = true
	var out: Array[Transform3D] = []
	for at: Vector2i in _kept:
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if at + way in places and FissionBuilder.in_wedge(at + way):
				var facing := Vector3(way.x, 0.0, way.y)
				out.append(Transform3D(Basis(Vector3.UP.cross(facing), Vector3.UP, facing),
						Vector3(at.x, 0.0, at.y) * pitch + facing * (pitch * 0.5 + OFF_FACE)))
	return out


func _point(faces: Array[Transform3D], random: RandomNumberGenerator) -> Vector3:
	var face := faces[random.randi_range(0, faces.size() - 1)]
	var half := Vector2(_spec.num("assembly_pitch"), _spec.num("fuel_length")) * 0.47
	return face * Vector3(random.randf_range(-half.x, half.x), random.randf_range(-half.y, half.y), 0.0)


func _can_fly(from: Vector3, to: Vector3) -> bool:
	var span := from.distance_to(to)
	if span < FLIGHT_METRES.x or span > FLIGHT_METRES.y:
		return false
	var pitch := _spec.num("assembly_pitch")
	for i in range(1, 12):
		var at := from.lerp(to, i / 12.0) / pitch
		if Vector2i(roundi(at.x), roundi(at.z)) in _kept:
			return false
	return true


func _water() -> PartWorking:
	var working := PartWorking.make(&"fission.water",
			"cooler water runs down outside the barrel, turns at the bottom, and comes up hot between the fuel rods.")
	working.needs = [&"fission.fuel"]
	var half := deg_to_rad(TokamakBuilder.CUT_HALF_DEG)
	# [angle, how much of the clearance from the cut face it takes: 1 on one face, -1 on the other, 0 elsewhere]
	var streams: Array[Vector3] = []
	for lane in LANES:
		streams.append(Vector3(half, -1.0, lane))
		streams.append(Vector3(-half, 1.0, lane))
	for i in STREAMS_ROUND:
		streams.append(Vector3(wrapf(TAU * (i + 0.5) / STREAMS_ROUND, -PI, PI), 0.0, i % LANES))
	for cut: bool in [false, true]:
		var down: Array[PackedVector3Array] = []
		var up: Array[PackedVector3Array] = []
		for stream in streams:
			if cut == (stream.y == 0.0 and TokamakBuilder.is_cut(stream.x)):
				down.append(_down(stream.x, stream.y, int(stream.z)))
				up.append(_up(stream.x, stream.y, int(stream.z)))
		for flow: Array in [[down, PowerPlantWorkings.RETURN_WATER], [up, PowerPlantWorkings.HOT_WATER]]:
			var paths: Array[PackedVector3Array] = flow[0]
			var dashes := PackedVector2Array()
			for path in paths:
				dashes.append(Vector2(0.0, WorkingShapes.dash_count(path, DASH_METRES)))
			working.add_drawing(WorkingShapes.tube_drawing(WorkingShapes.tubes(paths, dashes, STREAM_RADIUS),
					STREAM_RADIUS, DASH_METRES, WATER_SPEED, flow[1]), cut)
	return working


# From where the cooler water comes in, down beside the barrel and round to under the fuel.
func _down(angle: float, face: float, lane: int) -> PackedVector3Array:
	var turn := _spec.num("vessel_bottom") + _spec.num("bottom_dome")
	var out := PackedVector3Array([_at(LANE_DOWN[lane], _spec.num("fuel_length") * 0.5 + 0.85, angle, face)])
	var middle := (LANE_DOWN[lane] + LANE_UP[lane]) * 0.5
	for i in 13:
		var way := PI * i / 12.0
		out.append(_at(middle + (LANE_DOWN[lane] - middle) * cos(way), turn - LANE_DEPTH[lane] * sin(way),
				angle, face))
	out.append(_at(LANE_UP[lane], -_spec.num("fuel_length") * 0.5, angle, face))
	return out


func _up(angle: float, face: float, lane: int) -> PackedVector3Array:
	var half := _spec.num("fuel_length") * 0.5
	return PackedVector3Array([_at(LANE_UP[lane], -half, angle, face), _at(LANE_UP[lane], half, angle, face),
			_at(LANE_UP[lane], half + 1.2, angle, face)])


func _at(radius: float, height: float, angle: float, face: float) -> Vector3:
	var clear := lerpf(CLEAR_OF_FUEL, CLEAR_OF_WALL,
			smoothstep(LANE_UP[-1], LANE_DOWN[-1], radius))
	return SolidSweep.at_angle(Vector2(radius, height), angle + face * clear / radius)
