class_name TokamakWorkings
extends RefCounted
## Turns a TokamakSpec into the drawings of what its parts do. Pure. Every size, spacing and speed is a
## multiple of something in the spec, mostly the minor radius, so all designs read alike.

const PARTICLES := preload("res://addons/immersive_instruction/exhibits/tokamak/shaders/field_line_particles.gdshader")
const SCRAPE_OFF := preload("res://addons/immersive_instruction/exhibits/tokamak/shaders/scrape_off.gdshader")
const NEUTRONS := preload("res://addons/immersive_instruction/workings/shaders/neutron_flight.gdshader")

const MAGNET_CURRENT := Color(1.0, 0.74, 0.12)
const PLASMA_CURRENT := Color(0.25, 0.9, 1.0)
const FIELD_LINE := Color(0.75, 0.65, 1.0)
const STRIKE_LINE := Color(1.0, 0.55, 0.12)

## [share of the minor radius, toroidal turns per poloidal turn, poloidal angle at the start].
const FIELD_LINES := [[0.9, 3, 0.0], [0.9, 3, 0.7], [0.9, 3, 1.4], [0.55, 2, 0.4], [0.55, 2, 2.0]]
const PARTICLES_PER_LINE := 14
const PARTICLE_TRAIL := 22
## Seconds a particle takes once round the machine.
const LAP_SECONDS := 7.0
const NEUTRON_COUNT := 800
const SCRAPE_STREAMS_PER_GUIDE := 4
const SCRAPE_TRAIL := 26
const SCRAPE_GUIDES := 12
## Radians a stream turns round the machine on its way down.
const SCRAPE_TWIST := 1.6
const SCRAPE_POINTS := 32
const SEED := 7

var _spec: TokamakSpec
var _section: TokamakSection
var _minor: float


static func build(spec: TokamakSpec) -> Array[PartWorking]:
	var builder := TokamakWorkings.new()
	builder._spec = spec
	builder._section = TokamakSection.new(spec)
	builder._minor = spec.num("minor_radius")
	return [builder._plasma(), builder._toroidal(), builder._solenoid(), builder._poloidal(), builder._blanket(),
			builder._divertor()]


## A point of the closed field line of `turns` toroidal turns, `s` 0..1 along it.
static func field_point(section: TokamakSection, share: float, turns: int, start: float, s: float) -> Vector3:
	var centre := Vector2(section.spec.num("major_radius"), 0.0)
	var at := centre.lerp(section.plasma_point(rad_to_deg(start + TAU * s)), share)
	return SolidSweep.at_angle(at, TAU * turns * s)


## Where one neutron starts, inside the plasma, and where its straight line first meets the wall blocks:
## {from, to}. `inside` is the wall's inner outline. Empty if it meets the divertor instead.
static func neutron_flight(section: TokamakSection, inside: PackedVector2Array, random: RandomNumberGenerator) -> Dictionary:
	var spec := section.spec
	var centre := Vector2(spec.num("major_radius"), 0.0)
	var rim := section.plasma_point(random.randf() * 360.0)
	var from := SolidSweep.at_angle(centre.lerp(rim, sqrt(random.randf()) * 0.85), random.randf() * TAU)
	var up := random.randf_range(-1.0, 1.0)
	var turn := random.randf() * TAU
	var way := Vector3(sqrt(1.0 - up * up) * sin(turn), up, sqrt(1.0 - up * up) * cos(turn))
	var step := spec.num("minor_radius") * 0.08
	var near := 0.0
	var far := step
	while _is_inside(inside, from + way * far):
		near = far
		far += step
	for i in 8:
		var middle := (near + far) * 0.5
		if _is_inside(inside, from + way * middle):
			near = middle
		else:
			far = middle
	var to := from + way * near
	var angle := rad_to_deg(atan2(to.y / spec.num("elongation"), Vector2(to.x, to.z).length() - centre.x))
	angle = fposmod(angle, 360.0)
	if angle > TokamakSection.DIVERTOR_FROM and angle < TokamakSection.DIVERTOR_TO:
		return {}
	return {"from": from, "to": to}


## The way down to one divertor plate in the (radius, height) plane: from the top of the plasma, just
## outside it, then into the trench. `side` is +1 outboard, -1 inboard.
static func scrape_path(section: TokamakSection, side: float, points: int = SCRAPE_POINTS) -> PackedVector2Array:
	var offset := section.blanket_inner() * 0.5
	var leg := 270.0 + 34.0 * side
	var from := TokamakSection.TOP
	var to := leg if side < 0.0 else leg - 360.0
	var way := PackedVector2Array()
	for i in 49:
		way.append(section.wall_point(lerpf(from, to, i / 48.0), offset, 0.0))
	way.append(strike_point(section, side))
	return _evenly(way, points)


## Where a stream lands: the floor of the divertor's channel on that side.
static func strike_point(section: TokamakSection, side: float) -> Vector2:
	var half := (TokamakSection.DIVERTOR_TO - TokamakSection.DIVERTOR_FROM) * 0.5
	var face := section.divertor_face()
	var share := 0.5 + side * 0.25
	var at := face[roundi(share * (face.size() - 1))]
	var above := section.wall_point(270.0 + side * half * 0.5, section.blanket_inner(), 0.0)
	return at.move_toward(above, section.spec.num("divertor_depth") * 0.04)


static func _evenly(way: PackedVector2Array, points: int) -> PackedVector2Array:
	var lengths := PackedFloat32Array([0.0])
	for i in way.size() - 1:
		lengths.append(lengths[i] + way[i].distance_to(way[i + 1]))
	var out := PackedVector2Array()
	var i := 0
	for k in points:
		var want := lengths[way.size() - 1] * k / (points - 1)
		while i < way.size() - 2 and lengths[i + 1] < want:
			i += 1
		out.append(way[i].lerp(way[i + 1], clampf(inverse_lerp(lengths[i], lengths[i + 1], want), 0.0, 1.0)))
	return out


static func _is_inside(outline: PackedVector2Array, point: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(Vector2(point.x, point.z).length(), point.y), outline)


static func _circle(radius: float, height: float, from: float = 0.0, to: float = TAU) -> PackedVector3Array:
	var steps := maxi(int((to - from) / TAU * 96), 8)
	var out := PackedVector3Array()
	for i in steps + 1:
		out.append(SolidSweep.at_angle(Vector2(radius, height), lerpf(from, to, float(i) / steps)))
	return out


static func _box(radius: float, half_height: float) -> AABB:
	return AABB(Vector3(-radius, -half_height, -radius), Vector3(radius, half_height, radius) * 2.0)


func _plasma_box() -> AABB:
	return _box(_spec.num("major_radius") + _minor * 1.5, _spec.num("elongation") * _minor * 1.5)


func _plasma() -> PartWorking:
	var working := PartWorking.make(&"tokamak.plasma",
			"charged particles spiral along the twisted field lines, ions one way and electrons the other.")
	working.needs = [&"tokamak.magnets.toroidal"]
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var major := _spec.num("major_radius")
	var colours := PackedColorArray()
	var data := PackedColorArray()
	var lines: Array[PackedVector3Array] = []
	var dashes := PackedVector2Array()
	for line: Array in FIELD_LINES:
		var share: float = line[0]
		var turns: int = line[1]
		var path := PackedVector3Array()
		for i in turns * 96 + 1:
			path.append(field_point(_section, share, turns, line[2], float(i) / (turns * 96)))
		lines.append(path)
		dashes.append(Vector2.ZERO)
		var corkscrew := roundf(TAU * major * turns / (_minor * 0.9))
		for i in PARTICLES_PER_LINE:
			var electron := i % 2
			# Electrons are the lighter, so they are drawn quicker.
			var rate := MachineClock.looped((1.3 if electron else 1.0) / (LAP_SECONDS * turns))
			colours.append(Color(turns, corkscrew, electron))
			data.append(Color(share, line[2], (i + random.randf() * 0.5) / PARTICLES_PER_LINE,
					-rate if electron else rate))
	var thin := _minor * 0.006
	working.add_drawing(WorkingShapes.tube_drawing(WorkingShapes.tubes(lines, dashes, thin), thin, 1.0, 0.0,
			FIELD_LINE, 0.3))
	var material := ShaderMaterial.new()
	material.shader = PARTICLES
	material.set_shader_parameter(&"major_m", major)
	material.set_shader_parameter(&"minor_m", _minor)
	material.set_shader_parameter(&"elongation", _spec.num("elongation"))
	material.set_shader_parameter(&"shape", asin(_spec.num("triangularity")))
	material.set_shader_parameter(&"size_m", _minor * 0.05)
	material.set_shader_parameter(&"bead_gap_m", _minor * 0.055)
	material.set_shader_parameter(&"gyro_m", _minor * 0.085)
	working.add_drawing(WorkingShapes.swarm(material, colours, data, PARTICLE_TRAIL, _plasma_box()))
	return working


func _toroidal() -> PartWorking:
	var working := PartWorking.make(&"tokamak.magnets.toroidal", "current runs round each coil.")
	var inner := _section.coil_outline(true)
	var outer := _section.coil_outline(false)
	var thick := _spec.num("tf_width") * 0.08
	var spacing := _minor * 1.1
	var kept: Array[PackedVector3Array] = []
	var cut: Array[PackedVector3Array] = []
	var coils := _spec.count("tf_count")
	for i in coils:
		var angle := TAU * (i + 0.5) / coils
		var turn := Basis(Vector3.UP, angle)
		for side: float in [-1.0, 1.0]:
			var path := PackedVector3Array()
			for k in inner.size() + 1:
				var at := inner[k % inner.size()].lerp(outer[k % outer.size()], 0.5)
				path.append(turn * Vector3(side * (_section.coil_half_width(at.x) + thick), at.y, at.x))
			(cut if TokamakBuilder.is_cut(angle) else kept).append(path)
	for group: Array in [[kept, false], [cut, true]]:
		_add_currents(working, group[0], thick, spacing, _minor * 1.3, MAGNET_CURRENT, group[1])
	return working


func _solenoid() -> PartWorking:
	var working := PartWorking.make(&"tokamak.magnets.solenoid",
			"current runs round the central column, and the plasma's own current answers round the ring.")
	const RINGS := 12
	var height := _spec.num("solenoid_height")
	var thick := _minor * 0.022
	var column: Array[PackedVector3Array] = []
	for i in RINGS:
		var path := _circle(_spec.num("solenoid_outer") + thick, height * ((i + 0.5) / RINGS - 0.5))
		# Against the plasma's: it is induced by this one changing.
		path.reverse()
		column.append(path)
	_add_currents(working, column, thick, _spec.num("solenoid_outer") * 1.5, _spec.num("solenoid_outer") * 1.2,
			MAGNET_CURRENT)
	var major := _spec.num("major_radius")
	var tall := _spec.num("elongation") * _minor
	var rings: Array[PackedVector3Array] = [_circle(major, 0.0), _circle(major - _minor * 0.45, 0.0),
			_circle(major + _minor * 0.5, 0.0), _circle(major, tall * 0.5), _circle(major, -tall * 0.5)]
	_add_currents(working, rings, _minor * 0.025, _minor * 1.4, _minor * 1.2, PLASMA_CURRENT)
	return working


func _poloidal() -> PartWorking:
	var working := PartWorking.make(&"tokamak.magnets.poloidal", "current runs round each ring.")
	var thick := _minor * 0.035
	var spacing := _minor * 1.4
	var half := deg_to_rad(TokamakBuilder.CUT_HALF_DEG)
	for arc: Array in [[half, TAU - half, false], [-half, half, true]]:
		var paths: Array[PackedVector3Array] = []
		var dashes := PackedVector2Array()
		for ring: Vector4 in _spec.rings():
			for at: Vector2 in [Vector2(ring.x, ring.y + ring.w + thick), Vector2(ring.x + ring.z * 1.1 + thick, ring.y),
					Vector2(ring.x, ring.y - ring.w - thick)]:
				var count := maxf(roundf(TAU * at.x / spacing), 1.0)
				paths.append(_circle(at.x, at.y, arc[0], arc[1]))
				dashes.append(Vector2(arc[0], arc[1]) / TAU * count)
		working.add_drawing(WorkingShapes.tube_drawing(WorkingShapes.tubes(paths, dashes, thick), thick, spacing,
				_minor * 1.3, MAGNET_CURRENT), arc[2])
	return working


func _add_currents(working: PartWorking, paths: Array[PackedVector3Array], thick: float, spacing: float,
		speed: float, colour: Color, cut: bool = false) -> void:
	if paths.is_empty():
		return
	var dashes := PackedVector2Array()
	for path in paths:
		dashes.append(Vector2(0.0, WorkingShapes.dash_count(path, spacing)))
	working.add_drawing(WorkingShapes.tube_drawing(WorkingShapes.tubes(paths, dashes, thick), thick, spacing, speed,
			colour), cut)


func _blanket() -> PartWorking:
	var working := PartWorking.make(&"tokamak.blanket",
			"neutrons fly straight out of the plasma, untouched by the magnets, and stop in the blocks.")
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var inside := _section.wall_outline(_section.blanket_inner())
	var speed := _minor * 1.8
	var reach := _box(_spec.num("major_radius") + _minor * 2.0, _spec.num("elongation") * _minor * 1.6)
	var starts := [PackedColorArray(), PackedColorArray()]
	var ends := [PackedColorArray(), PackedColorArray()]
	var made := 0
	while made < NEUTRON_COUNT:
		var flight := neutron_flight(_section, inside, random)
		if flight.is_empty():
			continue
		made += 1
		var from: Vector3 = flight["from"]
		var to: Vector3 = flight["to"]
		var group := 1 if TokamakBuilder.is_cut(atan2(to.x, to.z)) else 0
		var cycle := from.distance_to(to) / speed + random.randf_range(0.05, 0.3)
		starts[group].append(Color(from.x, from.y, from.z, random.randf()))
		ends[group].append(Color(to.x, to.y, to.z, MachineClock.looped(1.0 / cycle)))
	for group in 2:
		var material := ShaderMaterial.new()
		material.shader = NEUTRONS
		material.set_shader_parameter(&"speed_m", speed)
		material.set_shader_parameter(&"size_m", _minor * 0.032)
		material.set_shader_parameter(&"tail_m", _minor * 0.6)
		working.add_drawing(WorkingShapes.swarm(material, starts[group], ends[group], 2, reach),
				group == 1)
	return working


func _divertor() -> PartWorking:
	var working := PartWorking.make(&"tokamak.divertor",
			"the outermost plasma streams down to the plates, taking the helium ash and heat with it.")
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var colours := PackedColorArray()
	var data := PackedColorArray()
	# Streams run along the guide lines, evenly spaced, so each line reads as one flow.
	for i in SCRAPE_GUIDES * 2 * SCRAPE_STREAMS_PER_GUIDE:
		var line := i / SCRAPE_STREAMS_PER_GUIDE
		var place := (i % SCRAPE_STREAMS_PER_GUIDE + random.randf() * 0.3) / SCRAPE_STREAMS_PER_GUIDE
		colours.append(Color(line % 2, 0.0, 0.0))
		data.append(Color(TAU * (line / 2) / SCRAPE_GUIDES, place + random.randf() * 0.2 * (line % 3),
				MachineClock.looped(0.16), random.randf_range(-0.06, 0.06) * _section.blanket_inner()))
	var material := ShaderMaterial.new()
	material.shader = SCRAPE_OFF
	material.set_shader_parameter(&"outboard", scrape_path(_section, 1.0))
	material.set_shader_parameter(&"inboard", scrape_path(_section, -1.0))
	material.set_shader_parameter(&"size_m", _minor * 0.042)
	material.set_shader_parameter(&"bead_share", 0.0055)
	material.set_shader_parameter(&"twist", SCRAPE_TWIST)
	working.add_drawing(WorkingShapes.swarm(material, colours, data, SCRAPE_TRAIL, _plasma_box()))
	var lines: Array[PackedVector3Array] = []
	for side: float in [1.0, -1.0]:
		var at := strike_point(_section, side)
		lines.append(_circle(at.x, at.y))
	var guides: Array[PackedVector3Array] = []
	var none := PackedVector2Array()
	for side: float in [1.0, -1.0]:
		var way := scrape_path(_section, side)
		for i in SCRAPE_GUIDES:
			var path := PackedVector3Array()
			for k in way.size():
				path.append(SolidSweep.at_angle(way[k], TAU * i / SCRAPE_GUIDES + SCRAPE_TWIST * k / (way.size() - 1)))
			guides.append(path)
			none.append(Vector2.ZERO)
	var fine := _minor * 0.007
	working.add_drawing(WorkingShapes.tube_drawing(WorkingShapes.tubes(guides, none, fine), fine, 1.0, 0.0,
			STRIKE_LINE, 0.45))
	var thick := _minor * 0.025
	working.add_drawing(WorkingShapes.tube_drawing(WorkingShapes.tubes(lines,
			PackedVector2Array([Vector2.ZERO, Vector2.ZERO]), thick), thick, 1.0, 0.0, STRIKE_LINE, 0.85))
	return working
