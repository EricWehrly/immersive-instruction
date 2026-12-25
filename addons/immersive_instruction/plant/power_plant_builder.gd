class_name PowerPlantBuilder
extends RefCounted
## Builds the power plant: coolant loops, steam generators, turbine, generator, the cable to the socket
## and the low walls round it all. Layout along -Z from the machine: reactor room wall, steam
## generators, then turbine and generator on one axis along X. One of everything with an inside is cut
## open.

const COOLANT := &"power.coolant"
const STEAM := &"power.steam"
const TURBINE := &"power.turbine"
const GENERATOR := &"power.generator"

## Steam generators' places along X; the first is the one cut open, and whose loop flows.
const LOOP_X: Array[float] = [-18.0, -7.0, 7.0, 18.0]
## Where each loop leaves the machine, as an angle off straight back, radians.
const LOOP_ANGLES: Array[float] = [-0.75, -0.25, 0.25, 0.75]
## The cut generator's opening: its middle (a yaw, as the trace camera's) and width, radians.
const CUT_YAW := PI + 0.6
const CUT_WIDTH := 2.4
const STEAM_HEADER_HEIGHT := 21.8
const STEAM_DOWN_X := -22.0
const AXIS_HEIGHT := 3.5
const TURBINE_FROM_X := -19.0
const GENERATOR_FROM_X := 3.0
const BLADES_PER_STAGE := 48
const STAGES := 10
const PIPE_SIDES := 24
## Over half a turn.
const CASING_SEGMENTS := 64

var _spec: PowerPlantSpec
var _finishes: PowerFinishes
var _plant: PowerPlant
var _floor: float
var _entry_radius: float
var _wall_z: float
var _generators_z: float
var _shaft_z: float
var _back_z: float
var _half_width: float
## What turns, gathered into one mesh: [mesh, transform in the shaft's space].
var _rotor: Array = []


static func build(spec: PowerPlantSpec, machine_radius: float, floor_height: float,
		finishes: PowerFinishes = null, wall_radius: float = 0.0) -> PowerPlant:
	var builder := PowerPlantBuilder.new()
	builder._spec = spec
	builder._finishes = finishes if finishes != null else PowerFinishes.new()
	builder._lay_out(machine_radius, floor_height)
	builder._entry_radius = wall_radius if wall_radius > 0.0 else machine_radius
	builder._build_coolant()
	builder._build_steam()
	builder._build_turbine()
	builder._build_generator()
	SolidShapes.place(builder._plant.shaft, "rotor", SolidShapes.merged(builder._rotor), builder._finishes.moving)
	builder._build_cable()
	builder._build_room()
	builder._light()
	return builder._plant


## The radius the coolant loops enter a tokamak at: its cryostat's wall, or without one its toroidal
## coils. `machine_radius` reaches further, to the trim and the rings.
static func tokamak_wall_radius(spec: TokamakSpec) -> float:
	return spec.num("cryostat_radius" if spec.has("cryostat_radius") else "tf_outer_radius")


func _lay_out(machine_radius: float, floor_height: float) -> void:
	_floor = floor_height
	_wall_z = -(machine_radius + 5.0)
	_generators_z = -(machine_radius + 13.0)
	_shaft_z = -(machine_radius + 24.0)
	_back_z = -(machine_radius + 31.0)
	_half_width = maxf(machine_radius + 10.0, 25.0)
	_plant = PowerPlant.new()
	_plant.name = "PowerPlant"
	_plant.machine_radius = machine_radius
	_plant.floor_height = floor_height
	# On the visitors' side, clear of the machine.
	_plant.outlet_position = Vector3(machine_radius * 0.75, floor_height, machine_radius + 4.0)
	_plant.shaft = SolidShapes.group("shaft", _plant)
	_plant.shaft.position = Vector3(0.0, floor_height + AXIS_HEIGHT, _shaft_z)


func _build_coolant() -> void:
	var radius := _spec.num("coolant_pipe_radius")
	var pipes: Array = []
	var pumps: Array = []
	var boxes: Array[AABB] = []
	var casing := SolidShapes.cylinder(1.0, 3.0, 0.2)
	var motor := SolidShapes.cylinder(0.7, 1.6, 0.15)
	var collar := SolidShapes.cylinder(radius + 0.18, 0.5, 0.08)
	# A small machine is shorter than the pipes' heights; they have to meet it, not pass over it.
	var heights: Array[float] = [minf(_spec.num("coolant_hot_height"), -_floor * 1.5),
			minf(_spec.num("coolant_cold_height"), -_floor * 0.6)]
	var along_z := Basis(Vector3.RIGHT, PI * 0.5)
	for loop in LOOP_X.size():
		var out := Vector3(sin(LOOP_ANGLES[loop]), 0.0, -cos(LOOP_ANGLES[loop]))
		var x := LOOP_X[loop]
		var lines: Array[PackedVector3Array] = []
		for height in heights:
			var up := Vector3(0.0, _floor + height, 0.0)
			var line := SolidShapes.rounded_path(PackedVector3Array([
					out * (_entry_radius - 0.15) + up, out * (_plant.machine_radius + 1.5) + up,
					Vector3(x, 0.0, _wall_z - 2.0) + up, Vector3(x, 0.0, _generators_z + 1.8) + up]), 2.0)
			lines.append(line)
			pipes.append([SolidShapes.tube(line, radius, PIPE_SIDES), Transform3D.IDENTITY])
			# Where it enters the machine and where it enters the steam generator.
			pipes.append([collar, Transform3D(Basis(Quaternion(Vector3.UP, out)), out * (_entry_radius - 0.1) + up)])
			pipes.append([collar, Transform3D(along_z, Vector3(x, up.y, _generators_z + 2.15))])
		if loop == 0:
			_plant.flow_paths[&"coolant_out"] = lines[0]
			var back := lines[1].duplicate()
			back.reverse()
			_plant.flow_paths[&"coolant_back"] = back
		var pump_z := _wall_z - 3.2
		pumps.append([casing, Transform3D(Basis.IDENTITY, Vector3(x, _floor, pump_z))])
		pumps.append([motor, Transform3D(Basis.IDENTITY, Vector3(x, _floor + 3.0, pump_z))])
		boxes.append(_box(Vector3(x - 1.0, _floor, _generators_z + 2.4), Vector3(x + 1.0, _floor + 6.1, _wall_z + 0.5)))
	var node := _clickable(COOLANT, boxes)
	SolidShapes.place(node, "pipes", SolidShapes.merged(pipes), _finishes.coolant_pipe)
	SolidShapes.place(node, "pumps", SolidShapes.merged(pumps), _finishes.pump)


func _build_steam() -> void:
	var height := _spec.num("steam_generator_height")
	var narrow := _spec.num("steam_generator_radius")
	var wide := _spec.num("steam_drum_radius")
	var outer := PackedVector2Array([Vector2(0.0, 2.0), Vector2(1.6, 2.3), Vector2(narrow, 3.2),
			Vector2(narrow, height - 7.0), Vector2(wide, height - 5.5), Vector2(wide, height - 1.8),
			Vector2(2.1, height - 0.6), Vector2(0.8, height - 0.05), Vector2(0.0, height)])
	var inner := PackedVector2Array([Vector2(0.0, height - 0.2), Vector2(0.75, height - 0.25),
			Vector2(1.95, height - 0.78), Vector2(wide - 0.2, height - 1.85), Vector2(wide - 0.2, height - 5.45),
			Vector2(narrow - 0.2, height - 6.95), Vector2(narrow - 0.2, 3.25), Vector2(1.5, 2.5), Vector2(0.0, 2.2)])
	var skirt := SolidShapes.cylinder(1.7, 2.6, 0.1)
	var nozzle := SolidShapes.cylinder(0.85, 0.7, 0.12)
	var whole := SolidShapes.merged([
			[SolidSweep.revolve(outer, 0.0, TAU, 32), Transform3D.IDENTITY], [skirt, Transform3D.IDENTITY],
			[nozzle, Transform3D(Basis.IDENTITY, Vector3(0.0, height - 0.3, 0.0))]])
	var shell := outer.duplicate()
	shell.append_array(inner)
	var opened := SolidShapes.merged([
			[SolidSweep.revolve(shell, CUT_YAW + CUT_WIDTH * 0.5, CUT_YAW + TAU - CUT_WIDTH * 0.5, 28), Transform3D.IDENTITY],
			[skirt, Transform3D.IDENTITY],
			[nozzle, Transform3D(Basis.IDENTITY, Vector3(0.0, height - 0.3, 0.0))]])

	var boxes: Array[AABB] = []
	for x in LOOP_X:
		boxes.append(_box(Vector3(x - wide, _floor, _generators_z - wide),
				Vector3(x + wide, _floor + height + 0.5, _generators_z + wide)))
	var header_y := _floor + STEAM_HEADER_HEIGHT
	boxes.append(_box(Vector3(STEAM_DOWN_X - 0.8, header_y - 0.8, _generators_z - 0.8),
			Vector3(LOOP_X[-1] + 0.8, header_y + 0.8, _generators_z + 0.8)))
	var node := _clickable(STEAM, boxes)
	for loop in LOOP_X.size():
		SolidShapes.place(node, "steam_generator_%d" % loop, opened if loop == 0 else whole, _finishes.vessel,
				Vector3(LOOP_X[loop], _floor, _generators_z))
	var cut_at := Vector3(LOOP_X[0], _floor, _generators_z)
	SolidShapes.place(node, "tubes", _tube_bundle(height), _finishes.moving, cut_at)

	var radius := _spec.num("steam_pipe_radius")
	var line := SolidShapes.rounded_path(PackedVector3Array([
			Vector3(LOOP_X[0], _floor + height + 0.4, _generators_z), Vector3(LOOP_X[0], header_y, _generators_z),
			Vector3(STEAM_DOWN_X, header_y, _generators_z), Vector3(STEAM_DOWN_X, _floor + AXIS_HEIGHT, _generators_z),
			Vector3(STEAM_DOWN_X, _floor + AXIS_HEIGHT, _shaft_z),
			Vector3(TURBINE_FROM_X + 0.2, _floor + AXIS_HEIGHT, _shaft_z)]), 1.2)
	_plant.flow_paths[&"steam"] = line
	var pipes: Array = [[SolidShapes.tube(line, radius, PIPE_SIDES), Transform3D.IDENTITY]]
	pipes.append([SolidShapes.tube(PackedVector3Array([Vector3(LOOP_X[0], header_y, _generators_z),
			Vector3(LOOP_X[-1], header_y, _generators_z)]), radius, PIPE_SIDES), Transform3D.IDENTITY])
	for loop in range(1, LOOP_X.size()):
		pipes.append([SolidShapes.tube(PackedVector3Array([
				Vector3(LOOP_X[loop], _floor + height + 0.4, _generators_z),
				Vector3(LOOP_X[loop], header_y, _generators_z)]), radius, PIPE_SIDES), Transform3D.IDENTITY])
	SolidShapes.place(node, "steam_line", SolidShapes.merged(pipes), _finishes.steam_pipe)


## The U-shaped tubes the machine's water goes through, the plate they stand in and the driers above.
func _tube_bundle(height: float) -> ArrayMesh:
	var entries: Array = [[SolidShapes.cylinder(_spec.num("steam_generator_radius") - 0.2, 0.4, 0.05),
			Transform3D(Basis.IDENTITY, Vector3(0.0, 4.2, 0.0))]]
	for row in range(-4, 5):
		var z := row * 0.36
		for leg in range(1, 6):
			var across := leg * 0.32
			if Vector2(across, z).length() > 1.8:
				continue
			var top := height - 8.8
			var path := PackedVector3Array([Vector3(-across, 4.6, z)])
			for step in 9:
				var angle := PI * step / 8.0
				path.append(Vector3(-cos(angle) * across, top + sin(angle) * across, z))
			path.append(Vector3(across, 4.6, z))
			entries.append([SolidShapes.tube(path, 0.065, 6), Transform3D.IDENTITY])
	var drier := SolidShapes.cylinder(0.55, 2.4, 0.1, 16)
	for i in 5:
		var offset := Vector3.ZERO if i == 0 else Vector3(1.4, 0.0, 0.0).rotated(Vector3.UP, TAU * i / 4.0)
		entries.append([drier, Transform3D(Basis.IDENTITY, offset + Vector3(0.0, height - 5.0, 0.0))])
	return SolidShapes.merged(entries)


func _build_turbine() -> void:
	var length := _spec.num("turbine_length")
	var width := _spec.num("turbine_width")
	var axis := _floor + AXIS_HEIGHT
	var centre_x := TURBINE_FROM_X + length * 0.5
	var node := _clickable(TURBINE, [_box(Vector3(TURBINE_FROM_X, _floor, _shaft_z - width * 0.5),
			Vector3(TURBINE_FROM_X + length, axis + 3.2, _shaft_z + width * 0.5))])
	var lying := Basis(Vector3.BACK, -PI * 0.5)
	var casing: Array = [
		[_half_shell(PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.65, 3.0), Vector2(2.25, 9.0),
				Vector2(2.8, 14.0), Vector2(3.0, 18.0), Vector2(2.3, length)]), 0.22),
				Transform3D(lying, Vector3(TURBINE_FROM_X, axis, _shaft_z))],
		[_end_wall(1.5), Transform3D(lying, Vector3(TURBINE_FROM_X, axis, _shaft_z))],
		[_end_wall(2.3), Transform3D(lying, Vector3(TURBINE_FROM_X + length - 0.25, axis, _shaft_z))],
		[SolidShapes.bevel_box(Vector3(length, 0.4, width), 0.08),
				Transform3D(Basis.IDENTITY, Vector3(centre_x, _floor + 0.2, _shaft_z))],
	]
	for at: Vector2 in [Vector2(2.0, 1.6), Vector2(9.0, 2.25), Vector2(17.0, 2.95)]:
		var tall := AXIS_HEIGHT - at.y - 0.2
		casing.append([SolidShapes.bevel_box(Vector3(1.2, maxf(tall, 0.2), 5.0), 0.08),
				Transform3D(Basis.IDENTITY, Vector3(TURBINE_FROM_X + at.x, _floor + 0.3 + tall * 0.5, _shaft_z))])
	SolidShapes.place(node, "casing", SolidShapes.merged(casing), _finishes.casing)

	var along := Basis(Vector3.BACK, -PI * 0.5)
	_rotor.append([SolidShapes.cylinder(0.42, GENERATOR_FROM_X + _spec.num("generator_length") - TURBINE_FROM_X + 0.8, 0.08),
			Transform3D(along, Vector3(TURBINE_FROM_X - 0.6, 0.0, 0.0))])
	var blades := MultiMesh.new()
	blades.transform_format = MultiMesh.TRANSFORM_3D
	blades.mesh = SolidShapes.bevel_box(Vector3(0.34, 1.0, 0.07), 0.02)
	blades.instance_count = STAGES * BLADES_PER_STAGE
	for stage in STAGES:
		var x := TURBINE_FROM_X + 1.8 + 1.75 * stage
		var hub := 0.75 + 0.07 * stage
		var tip := minf(1.25 + 0.2 * stage, 2.65)
		_rotor.append([SolidShapes.cylinder(hub, 0.5, 0.08, 32), Transform3D(along, Vector3(x - 0.25, 0.0, 0.0))])
		for blade in BLADES_PER_STAGE:
			var turn := Basis(Vector3.RIGHT, TAU * blade / BLADES_PER_STAGE)
			var twisted := turn * Basis(Vector3.UP, 0.6) * Basis.from_scale(Vector3(1.0, tip - hub + 0.1, 1.0))
			blades.set_instance_transform(stage * BLADES_PER_STAGE + blade,
					Transform3D(twisted, turn * Vector3(0.0, (hub + tip) * 0.5 - 0.05, 0.0) + Vector3(x, 0.0, 0.0)))
	var wheels := MultiMeshInstance3D.new()
	wheels.name = "blades"
	wheels.multimesh = blades
	wheels.material_override = _finishes.moving
	_plant.shaft.add_child(wheels)


func _build_generator() -> void:
	var length := _spec.num("generator_length")
	var radius := _spec.num("generator_radius")
	var axis := _floor + AXIS_HEIGHT
	var middle := GENERATOR_FROM_X + length * 0.5
	var node := _clickable(GENERATOR, [_box(Vector3(GENERATOR_FROM_X - 0.5, _floor, _shaft_z - 3.5),
			Vector3(GENERATOR_FROM_X + length + 0.5, axis + radius, _shaft_z + 3.5))])
	var lying := Basis(Vector3.BACK, -PI * 0.5)
	var stator: Array = [
		[_half_shell(PackedVector2Array([Vector2(radius, 0.5), Vector2(radius, length - 0.5)]), 0.55),
				Transform3D(lying, Vector3(GENERATOR_FROM_X, axis, _shaft_z))],
		[_end_wall(radius), Transform3D(lying, Vector3(GENERATOR_FROM_X + 0.25, axis, _shaft_z))],
		[_end_wall(radius), Transform3D(lying, Vector3(GENERATOR_FROM_X + length - 0.5, axis, _shaft_z))],
		[SolidShapes.bevel_box(Vector3(length + 1.0, 0.4, 7.0), 0.08),
				Transform3D(Basis.IDENTITY, Vector3(middle, _floor + 0.2, _shaft_z))],
		[SolidShapes.bevel_box(Vector3(length - 2.0, AXIS_HEIGHT - radius, 3.4), 0.08),
				Transform3D(Basis.IDENTITY, Vector3(middle, _floor + (AXIS_HEIGHT - radius) * 0.5 + 0.2, _shaft_z))],
	]
	SolidShapes.place(node, "stator", SolidShapes.merged(stator), _finishes.casing)

	var coil_radius := radius - 0.72
	var coils: Array = []
	var bar := SolidShapes.bevel_box(Vector3(length - 1.6, 0.24, 0.3), 0.06)
	for i in 11:
		var turn := Basis(Vector3.RIGHT, deg_to_rad(15.0 * (i + 1) - 90.0))
		coils.append([bar, Transform3D(turn, Vector3(middle, axis, _shaft_z) + turn * Vector3(0.0, -coil_radius, 0.0))])
	var end_turns := SolidSweep.revolve(PackedVector2Array([Vector2(coil_radius - 0.22, 0.0),
			Vector2(coil_radius + 0.16, 0.0), Vector2(coil_radius + 0.16, 0.4), Vector2(coil_radius - 0.22, 0.4)]),
			0.0, PI, 24, 0.08)
	for x: float in [GENERATOR_FROM_X + 0.6, GENERATOR_FROM_X + length - 1.0]:
		coils.append([end_turns, Transform3D(lying, Vector3(x, axis, _shaft_z))])
	SolidShapes.place(node, "coils", SolidShapes.merged(coils), _finishes.moving)

	var along := Basis(Vector3.BACK, -PI * 0.5)
	_rotor.append([SolidShapes.cylinder(1.3, length - 2.2, 0.2, 32),
			Transform3D(along, Vector3(GENERATOR_FROM_X + 1.1, 0.0, 0.0))])
	var pole := SolidShapes.bevel_box(Vector3(length - 2.8, 0.16, 0.42), 0.05)
	for i in 8:
		var turn := Basis(Vector3.RIGHT, TAU * i / 8.0)
		_rotor.append([pole, Transform3D(turn, Vector3(middle, 0.0, 0.0) + turn * Vector3(0.0, 1.34, 0.0))])


## Generator to socket: down to the floor, round the side of the machine and up the back of the post.
func _build_cable() -> void:
	var low := _floor + _spec.num("cable_radius")
	var post := _plant.outlet_position + Vector3(DemoOutlet.POST_X, 0.0, -0.05)
	var start := Vector3(GENERATOR_FROM_X + _spec.num("generator_length"), _floor + 1.4, _shaft_z + 1.6)
	var side := _half_width - 2.0
	var line := SolidShapes.rounded_path(PackedVector3Array([
			start, Vector3(start.x + 1.0, start.y, start.z), Vector3(start.x + 1.0, low, start.z),
			Vector3(side, low, start.z), Vector3(side, low, post.z - 0.8), Vector3(post.x, low, post.z - 0.8),
			Vector3(post.x, low, post.z), Vector3(post.x, _floor + 0.45, post.z)]), 0.6)
	_plant.flow_paths[&"cable"] = line
	SolidShapes.place(_plant, "cable", SolidShapes.tube(line, _spec.num("cable_radius"), 16), _finishes.trim)


func _build_room() -> void:
	var room := SolidShapes.group("room", _plant)
	var tall := _spec.num("wall_height")
	var thick := _spec.num("wall_thickness")
	var wide := _half_width
	var walls: Array[AABB] = [
		_box(Vector3(-wide, _floor, _wall_z - thick * 0.5), Vector3(wide, _floor + tall, _wall_z + thick * 0.5)),
		_box(Vector3(-wide, _floor, _back_z - 0.5), Vector3(wide, _floor + 1.2, _back_z)),
	]
	for side: float in [-1.0, 1.0]:
		walls.append(_box(Vector3(side * wide - 0.3, _floor, _back_z), Vector3(side * wide + 0.3, _floor + 1.5, 0.0)))
	_plant.wall_boxes = walls
	var solid: Array = []
	var cuts: Array = []
	for wall in walls:
		solid.append([SolidShapes.bevel_box(wall.size, 0.08), Transform3D(Basis.IDENTITY, wall.get_center())])
		# The top of a wall is a cut through it, shown darker.
		cuts.append([SolidShapes.bevel_box(Vector3(wall.size.x - 0.16, 0.05, wall.size.z - 0.16), 0.01),
				Transform3D(Basis.IDENTITY, Vector3(wall.get_center().x, wall.end.y + 0.02, wall.get_center().z))])
	cuts.append([SolidShapes.bevel_box(Vector3(wide * 2.0, 0.06, _wall_z - 6.0 - _back_z), 0.02),
			Transform3D(Basis.IDENTITY, Vector3(0.0, _floor + 0.02, (_back_z + _wall_z - 6.0) * 0.5))])
	SolidShapes.place(room, "walls", SolidShapes.merged(solid), _finishes.concrete)
	SolidShapes.place(room, "cuts_and_deck", SolidShapes.merged(cuts), _finishes.inside)


## Three lamps of the plant's own: it stands in the machine's shadow.
func _light() -> void:
	for lamp: Array in [
			["turbine_lamp", Vector3(-9.0, 17.0, _shaft_z + 9.0), Vector3(-9.0, 2.0, _shaft_z)],
			["generator_lamp", Vector3(10.0, 15.0, _shaft_z + 9.0), Vector3(9.0, 2.0, _shaft_z)],
			["steam_lamp", Vector3(-6.0, 24.0, _generators_z + 13.0), Vector3(-6.0, 9.0, _generators_z)]]:
		var from: Vector3 = lamp[1] + Vector3(0.0, _floor, 0.0)
		var at: Vector3 = lamp[2] + Vector3(0.0, _floor, 0.0)
		var light := SpotLight3D.new()
		light.name = lamp[0]
		light.light_color = Color(1.0, 0.94, 0.85)
		light.light_energy = 4.0
		light.light_specular = 0.2
		light.spot_range = 45.0
		light.spot_attenuation = 0.5
		light.spot_angle = 48.0
		light.transform = Transform3D(Basis.looking_at(at - from), from)
		_plant.add_child(light)


## The lower half of a thick tube about +Y, its outer radius following `outer` (radius, height).
static func _half_shell(outer: PackedVector2Array, thickness: float) -> ArrayMesh:
	var outline := outer.duplicate()
	for i in range(outer.size() - 1, -1, -1):
		outline.append(outer[i] - Vector2(thickness, 0.0))
	return SolidSweep.revolve(outline, 0.0, PI, CASING_SEGMENTS, 0.03)


## A half disc closing the end of a lower shell, with room for the shaft.
static func _end_wall(radius: float) -> ArrayMesh:
	return SolidSweep.revolve(PackedVector2Array([Vector2(0.55, 0.0), Vector2(radius - 0.05, 0.0),
			Vector2(radius - 0.05, 0.25), Vector2(0.55, 0.25)]), 0.0, PI, CASING_SEGMENTS, 0.03)


static func _box(from: Vector3, to: Vector3) -> AABB:
	return AABB(from, to - from)


func _clickable(id: StringName, boxes: Array[AABB]) -> InteractiveViewerPart:
	var node := InteractiveViewerPart.new()
	node.name = String(id).replace(".", "_")
	node.id = id
	node.monitoring = false
	node.collision_mask = 0
	for box in boxes:
		var shape := BoxShape3D.new()
		shape.size = box.size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = box.get_center()
		node.add_child(collider)
	_plant.boxes[id] = boxes
	_plant.add_child(node)
	return node
