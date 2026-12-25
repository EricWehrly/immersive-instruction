class_name FissionBuilder
extends RefCounted
## Turns a FissionSpec into its tree of MachineParts, assembled, the same shape as TokamakBuilder's: the
## children are the parts, outside-in. Also owns how far each piece moves when taken out.

const FUEL := preload("res://addons/immersive_instruction/exhibits/fission/shaders/fission_fuel.gdshader")

## What each part meets on its way out, if that is still home.
const PASSES_THROUGH := {
	&"fission.shield": [&"fission.containment"],
	&"fission.vessel": [&"fission.containment", &"fission.shield"],
	&"fission.water": [&"fission.containment", &"fission.shield", &"fission.vessel"],
	&"fission.control": [&"fission.containment", &"fission.shield", &"fission.vessel"],
}
## The order the exhibit builds the reactor up in: each part answers what the ones before it leave open.
const BUILD_ORDER: Array[StringName] = [
	&"fission.fuel", &"fission.control", &"fission.water", &"fission.vessel", &"fission.shield",
	&"fission.containment",
]
## Fuel bundles in each row across the round core, 157 in all.
const CORE_ROWS: Array[int] = [3, 7, 9, 11, 13, 13, 15, 15, 15, 13, 13, 11, 9, 7, 3]
## Where the control rods run in a 17 by 17 bundle, as (across, along) from one corner.
const GUIDE_TUBES: Array[Vector2i] = [
	Vector2i(2, 5), Vector2i(2, 8), Vector2i(2, 11), Vector2i(3, 3), Vector2i(3, 13), Vector2i(5, 2),
	Vector2i(5, 5), Vector2i(5, 8), Vector2i(5, 11), Vector2i(5, 14), Vector2i(8, 2), Vector2i(8, 5),
	Vector2i(8, 11), Vector2i(8, 14), Vector2i(11, 2), Vector2i(11, 5), Vector2i(11, 8), Vector2i(11, 11),
	Vector2i(11, 14), Vector2i(13, 3), Vector2i(13, 13), Vector2i(14, 5), Vector2i(14, 8), Vector2i(14, 11),
]

## Metres each piece moves when fully out, chosen so that no two parts overlap once everything has.
const CONTAINMENT_ASIDE := 9.5
const DOME_UP := 8.0
const SHIELD_ASIDE := 4.0
const HEAD_UP := 5.4
const POT_DOWN := 16.0
const WATER_DOWN := 6.4
const CONTROL_UP := 3.0
## The part of the vessel's travel its head takes alone, before the pot moves.
const HEAD_FIRST := 0.4

var _spec: FissionSpec
var _materials := TokamakMaterials.new(1.0, 1.0)
var _root := Node3D.new()


## A piece that stays put for the first `wait` of its part's travel.
class LatePiece extends MachinePart:
	var wait := 0.0

	func set_progress(progress: float) -> void:
		super(smoothstep(wait, 1.0, progress) if wait > 0.0 else progress)


static func build(spec: FissionSpec) -> Node3D:
	var builder := FissionBuilder.new()
	builder._spec = spec
	builder._root.name = "Fission"
	builder._containment()
	builder._shield()
	builder._vessel()
	builder._water()
	builder._control()
	builder._fuel()
	return builder._root


## Centres of the fuel bundles, as (x, z).
static func bundle_places(spec: FissionSpec) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var middle := CORE_ROWS.size() / 2
	for row in CORE_ROWS.size():
		var half := CORE_ROWS[row] / 2
		for column in range(-half, half + 1):
			out.append(Vector2i(column, row - middle))
	assert(out.size() == spec.count("assemblies"), "FissionBuilder: CORE_ROWS does not hold the spec's bundles")
	return out


static func control_places(spec: FissionSpec) -> Array[Vector2i]:
	# Every other bundle in a chequer pattern, nearest the middle first.
	var out := bundle_places(spec).filter(func(at: Vector2i) -> bool: return (at.x + at.y) % 2 == 0)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	return out.slice(0, spec.count("control_clusters"))


static func _in_wedge(at: Vector2i) -> bool:
	return at != Vector2i.ZERO and TokamakBuilder._is_cut(atan2(at.x, at.y))


func _part(id: StringName) -> MachinePart:
	var part := MachinePart.make(id)
	part.passes_through.assign(PASSES_THROUGH.get(id, []))
	_root.add_child(part)
	return part


func _tinted(base: ShaderMaterial, tint: Color, metal: float, rough: float) -> ShaderMaterial:
	var material: ShaderMaterial = base.duplicate()
	material.set_shader_parameter(&"tint", tint)
	material.set_shader_parameter(&"metal", metal)
	material.set_shader_parameter(&"rough", rough)
	return material


static func _see_through(tint: Color, glows: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = tint
	material.roughness = 0.6
	if glows:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return material


## Revolves a closed (radius, height) outline over part of a turn, dropping what falls in the cutaway, and
## adds the pieces of it to `piece`. Angles are radians within 0..TAU, or -PI..PI.
func _sweep(piece: MachinePart, profiles: Array[PackedVector2Array], material: Material,
		from: float = 0.0, to: float = TAU) -> void:
	var half := deg_to_rad(TokamakBuilder.CUT_HALF_DEG)
	for cut: bool in [false, true]:
		var meshes: Array[ArrayMesh] = []
		# The wedge straddles angle 0, so it shows up at both ends of a turn counted from 0.
		var spans := [[-half, half], [TAU - half, TAU + half]] if cut else [[half, TAU - half]]
		for span: Array in spans:
			var a := maxf(from, span[0])
			var b := minf(to, span[1])
			if b - a < 0.001:
				continue
			for profile in profiles:
				meshes.append(SolidSweep.revolve(profile, a, b, maxi(2, ceili((b - a) / TAU * 72.0))))
		if not meshes.is_empty():
			piece.add_mesh(TokamakBuilder._merged(meshes), material, 0.0, cut)


## Clickable blocks behind _sweep's surfaces.
func _shapes(piece: MachinePart, inner: PackedVector2Array, outer: PackedVector2Array, from: float = 0.0,
		to: float = TAU) -> void:
	var half := deg_to_rad(TokamakBuilder.CUT_HALF_DEG)
	for span: Array in [[-half, half, true], [half, TAU - half, false], [TAU - half, TAU + half, true]]:
		var a := maxf(from, span[0])
		var b := minf(to, span[1])
		if b - a > 0.001:
			TokamakBuilder._hulls(piece, inner, outer, a, b, maxi(1, ceili((b - a) / TAU * 8.0)), span[2])


static func _band(inner: float, outer: float, low: float, high: float) -> PackedVector2Array:
	return TokamakSection.rectangle(Vector2(inner, low), Vector2(outer, high))


## A quarter ellipse from the axis to `radius`, `rise` above or (negative) below `height`.
static func _dome(radius: float, height: float, rise: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 13:
		var angle := PI * 0.5 * i / 12.0
		out.append(Vector2(radius * sin(angle) if i > 0 else 0.0, height + rise * cos(angle) if i < 12 else height))
	return out


## The wall between an inner and an outer dome-ended cylinder, open where the straight part ends.
static func _cup(inner: PackedVector2Array, outer: PackedVector2Array, open_at: float) -> PackedVector2Array:
	var out := outer.duplicate()
	out.append(Vector2(out[out.size() - 1].x, open_at))
	out.append(Vector2(inner[inner.size() - 1].x, open_at))
	var back := inner.duplicate()
	back.reverse()
	out.append_array(back)
	return out


func _containment() -> void:
	var part := _part(&"fission.containment")
	var radius := _spec.num("containment_radius")
	var wall := _spec.num("containment_wall")
	var floor_at := _spec.num("containment_floor")
	var slab_top := floor_at + 1.5
	var rim := _spec.num("containment_rim")
	var rise := _spec.num("containment_dome")
	var shell := _tinted(_materials.cryostat, Color(0.27, 0.31, 0.37), 0.35, 0.65)
	var slab := _tinted(_materials.cryostat, Color(0.3, 0.29, 0.27), 0.0, 0.95)
	for side: Array in [["east", 0.0, PI, Vector3.RIGHT], ["west", PI, TAU, Vector3.LEFT]]:
		var piece := part.add_piece(side[0], side[3] * CONTAINMENT_ASIDE)
		var walls: Array[PackedVector2Array] = [_band(radius, radius + wall, floor_at, rim)]
		for height: float in [slab_top + 6.0, slab_top + 18.0, rim - 0.7]:
			walls.append(_band(radius + wall, radius + wall + 0.35, height, height + 0.5))
		_sweep(piece, walls, shell, side[1], side[2])
		_sweep(piece, [_band(0.0, radius, floor_at, slab_top)], slab, side[1], side[2])
		_shapes(piece, PackedVector2Array([Vector2(radius, floor_at), Vector2(radius, rim)]),
				PackedVector2Array([Vector2(radius + wall, floor_at), Vector2(radius + wall, rim)]), side[1], side[2])
	var dome := part.add_piece("dome", Vector3.UP * DOME_UP)
	var inner := _dome(radius, rim, rise)
	var outer := _dome(radius + wall, rim, rise + wall)
	var profile := outer.duplicate()
	var back := inner.duplicate()
	back.reverse()
	profile.append_array(back)
	_sweep(dome, [profile], shell)
	_shapes(dome, inner, outer)


func _shield() -> void:
	var part := _part(&"fission.shield")
	var inner := _spec.num("shield_inner_radius")
	var outer := inner + _spec.num("shield_wall")
	var base := _spec.num("containment_floor") + 1.5
	var floor_top := _spec.num("vessel_bottom") - 0.2
	var top := _spec.num("vessel_flange") - 0.3
	var concrete := _tinted(_materials.cryostat, Color(0.55, 0.52, 0.46), 0.0, 0.92)
	concrete.set_shader_parameter(&"grain_m", 0.45)
	concrete.set_shader_parameter(&"variation", 0.3)
	var profile := PackedVector2Array([Vector2(0.0, base), Vector2(outer, base), Vector2(outer, top),
			Vector2(inner, top), Vector2(inner, floor_top), Vector2(0.0, floor_top)])
	for side: Array in [["east", 0.0, PI, Vector3.RIGHT], ["west", PI, TAU, Vector3.LEFT]]:
		var piece := part.add_piece(side[0], side[3] * SHIELD_ASIDE)
		_sweep(piece, [profile], concrete, side[1], side[2])
		_shapes(piece, PackedVector2Array([Vector2(inner, base), Vector2(inner, top)]),
				PackedVector2Array([Vector2(outer, base), Vector2(outer, top)]), side[1], side[2])


func _vessel() -> void:
	var part := _part(&"fission.vessel")
	var pot := LatePiece.new()
	pot.id = part.id
	pot.name = "pot"
	pot.travel = Vector3.DOWN * POT_DOWN
	pot.wait = HEAD_FIRST
	pot.monitoring = false
	pot.collision_mask = 0
	part.add_child(pot)
	var head := part.add_piece("head", Vector3.UP * HEAD_UP)
	var inner := _spec.num("vessel_inner_radius")
	var outer := inner + _spec.num("vessel_wall")
	var bottom := _spec.num("vessel_bottom")
	var flange := _spec.num("vessel_flange")
	var depth := _spec.num("bottom_dome")
	var rise := _spec.num("head_height")
	var steel := _tinted(_materials.vessel, Color(0.55, 0.57, 0.6), 0.7, 0.55)
	var lip := outer + 0.22

	var pot_inner := _dome(inner, bottom + depth, -(depth - _spec.num("vessel_wall")))
	var pot_outer := _dome(outer, bottom + depth, -depth)
	_sweep(pot, [_cup(pot_inner, pot_outer, flange)], steel)
	_sweep(pot, [_band(outer, lip, flange - 0.35, flange - 0.01)], _materials.clamp_steel)
	var head_inner := _dome(inner, flange, rise - _spec.num("vessel_wall"))
	var head_outer := _dome(outer, flange, rise)
	var cap := head_outer.duplicate()
	var under := head_inner.duplicate()
	under.reverse()
	cap.append_array(under)
	_sweep(head, [cap], steel)
	_sweep(head, [_band(outer, lip, flange + 0.01, flange + 0.3)], _materials.clamp_steel)
	_bolts(head, (outer + lip) * 0.5, flange)
	_drive_housings(head, outer, flange, rise)

	var height := _spec.num("water_in_c")
	assert(height < _spec.num("water_out_c"), "FissionBuilder: the pipes are coloured cold in, hot out")
	_nozzles(pot, _spec.num("hot_nozzle_bore"), [90.0, 270.0],
			_tinted(_materials.vessel, Color(0.72, 0.42, 0.3), 0.8, 0.35))
	_nozzles(pot, _spec.num("cold_nozzle_bore"), [65.0, 115.0, 245.0, 295.0],
			_tinted(_materials.vessel, Color(0.35, 0.5, 0.75), 0.8, 0.35))

	for pair: Array in [[pot, pot_inner, pot_outer, flange], [head, head_inner, head_outer, flange]]:
		_shapes(pair[0], pair[1], pair[2])
	_shapes(pot, PackedVector2Array([Vector2(inner, bottom + depth), Vector2(inner, flange)]),
			PackedVector2Array([Vector2(outer, bottom + depth), Vector2(outer, flange)]))


# Pipe stubs where the loops join, all at angles the cutaway leaves.
func _nozzles(pot: MachinePart, bore: float, degrees: Array, material: Material) -> void:
	var wall := _spec.num("vessel_inner_radius") + _spec.num("vessel_wall")
	var from := wall - 0.06
	var tube := SolidSweep.revolve(_band(bore * 0.5, bore * 0.5 + 0.1, from, wall + 0.68), 0.0, TAU, 24)
	var tool := SurfaceTool.new()
	for at: float in degrees:
		var angle := deg_to_rad(at)
		var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, PI * 0.5)
		tool.append_from(tube, 0, Transform3D(basis, Vector3(0.0, _spec.num("fuel_length") * 0.5 + 0.85, 0.0)))
	pot.add_mesh(tool.commit(), material)


func _bolts(head: MachinePart, radius: float, flange: float) -> void:
	var bolt := SolidSweep.revolve(_band(0.0, 0.07, flange + 0.3, flange + 0.55), 0.0, TAU, 8)
	for cut: bool in [false, true]:
		var tool := SurfaceTool.new()
		for i in 48:
			var angle := TAU * (i + 0.5) / 48.0
			if TokamakBuilder._is_cut(angle) == cut:
				tool.append_from(bolt, 0, Transform3D(Basis.IDENTITY, SolidSweep.radial(angle) * radius))
		head.add_mesh(tool.commit(), _materials.clamp_steel, 0.0, cut)


# The tubes on the lid that the drive rods rise into.
func _drive_housings(head: MachinePart, outer: float, flange: float, rise: float) -> void:
	var pitch := _spec.num("assembly_pitch")
	var top := _spec.num("drive_housing_top")
	for cut: bool in [false, true]:
		var tool := SurfaceTool.new()
		for at in control_places(_spec):
			if _in_wedge(at) != cut:
				continue
			var from_axis := Vector2(at).length() * pitch
			var foot := flange + rise * sqrt(maxf(1.0 - pow(from_axis / outer, 2.0), 0.0)) - 0.03
			var tube := SolidSweep.revolve(_band(0.0, 0.05, foot, top), 0.0, TAU, 6)
			tool.append_from(tube, 0, Transform3D(Basis.IDENTITY, Vector3(at.x * pitch, 0.0, at.y * pitch)))
		head.add_mesh(tool.commit(), _materials.clamp_steel, 0.0, cut)


func _water() -> void:
	var part := _part(&"fission.water")
	part.travel = Vector3.DOWN * WATER_DOWN
	var inner := _spec.num("vessel_inner_radius") - 0.02
	var barrel := _spec.num("barrel_inner_radius")
	var barrel_outer := barrel + _spec.num("barrel_wall")
	var fuel_half := _spec.num("fuel_length") * 0.5
	var bend := _spec.num("vessel_bottom") + _spec.num("bottom_dome")
	var rise := _spec.num("bottom_dome") - _spec.num("vessel_wall") - 0.02
	var plate := fuel_half + 0.12
	var top := fuel_half + 1.45
	_sweep(part, [_band(barrel, barrel_outer, -plate, top), _band(0.0, barrel, -plate, -fuel_half - 0.01)],
			_tinted(_materials.vessel, Color(0.55, 0.57, 0.6), 0.9, 0.35))
	# Cold water comes down outside the barrel and turns under it.
	var cold := _dome(inner, bend, -rise)
	cold.append_array(PackedVector2Array([Vector2(inner, top), Vector2(barrel_outer + 0.01, top),
			Vector2(barrel_outer + 0.01, -plate - 0.01), Vector2(0.0, -plate - 0.01)]))
	_sweep(part, [cold], _see_through(Color(0.12, 0.42, 0.95, 0.3)))
	_sweep(part, [_band(0.0, barrel - 0.01, fuel_half + 0.01, top)], _see_through(Color(0.85, 0.45, 0.25, 0.18)))
	_sweep(part, [_band(barrel - 0.025, barrel - 0.01, -fuel_half, fuel_half)],
			_see_through(Color(0.1, 0.35, 1.0, 0.35), true))
	_shapes(part, PackedVector2Array([Vector2(barrel, -plate), Vector2(barrel, top)]),
			PackedVector2Array([Vector2(inner, -plate), Vector2(inner, top)]))


func _control() -> void:
	var part := _part(&"fission.control")
	part.travel = Vector3.UP * CONTROL_UP
	var pitch := _spec.num("assembly_pitch")
	var rod_pitch := _spec.num("rod_pitch")
	var length := _spec.num("fuel_length")
	var middle := _spec.count("rods_across") / 2
	var rod := _spec.num("control_rod_diameter") * 0.5
	var cluster := SurfaceTool.new()
	# Half in: from the middle of the fuel to as far above its top.
	var shaft := SolidSweep.revolve(_band(0.0, rod, 0.0, length), 0.0, TAU, 4)
	for tube in GUIDE_TUBES:
		var offset := Vector2(tube - Vector2i(middle, middle)) * rod_pitch
		cluster.append_from(shaft, 0, Transform3D(Basis.IDENTITY, Vector3(offset.x, 0.0, offset.y)))
	# The arms that carry the rods. Built as sweeps: a SurfaceTool cannot mix these with primitive meshes.
	var arm := SolidSweep.revolve(_band(0.02, 0.09, length - 0.025, length + 0.025), -0.07, 0.07, 1)
	for i in 8:
		cluster.append_from(arm, 0, Transform3D(Basis(Vector3.UP, TAU * i / 8.0), Vector3.ZERO))
	var hub := SolidSweep.revolve(_band(0.0, 0.035, length - 0.04, length + 0.14), 0.0, TAU, 8)
	cluster.append_from(hub, 0, Transform3D.IDENTITY)
	var one := cluster.commit()
	var drive := SolidSweep.revolve(_band(0.0, 0.022, length + 0.14, length + 1.15), 0.0, TAU, 6)
	for cut: bool in [false, true]:
		var rods := SurfaceTool.new()
		var drives := SurfaceTool.new()
		for at in control_places(_spec):
			if _in_wedge(at) != cut:
				continue
			var place := Transform3D(Basis.IDENTITY, Vector3(at.x * pitch, 0.0, at.y * pitch))
			rods.append_from(one, 0, place)
			drives.append_from(drive, 0, place)
		part.add_mesh(rods.commit(), _tinted(_materials.clamp_steel, Color(0.78, 0.66, 0.34), 0.85, 0.35), 0.0, cut)
		part.add_mesh(drives.commit(), _materials.clamp_steel, 0.0, cut)
	for at in control_places(_spec):
		var centre := Vector3(at.x * pitch, 0.0, at.y * pitch)
		var points := PackedVector3Array()
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				for y: float in [length * 0.5 + 0.02, length + 0.2]:
					points.append(centre + Vector3(x * pitch, y, z * pitch))
		part.add_hull(points, _in_wedge(at))


func _fuel() -> void:
	var part := _part(&"fission.fuel")
	var pitch := _spec.num("assembly_pitch")
	var rod_pitch := _spec.num("rod_pitch")
	var radius := _spec.num("rod_diameter") * 0.5
	var length := _spec.num("fuel_length")
	var across := _spec.count("rods_across")
	var block := BoxMesh.new()
	# Set back by a rod's radius, so that rods on an open face stand out from it.
	var width := pitch - radius * 2.0 - 0.002
	block.size = Vector3(width, length, width)
	var rod := CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = length
	rod.radial_segments = 8
	rod.rings = 0
	var material := ShaderMaterial.new()
	material.shader = FUEL
	material.set_shader_parameter(&"pitch_m", pitch)
	material.set_shader_parameter(&"rod_m", rod_pitch)
	material.set_shader_parameter(&"length_m", length)
	var bare := _tinted(_materials.clamp_steel, Color(0.62, 0.64, 0.68), 0.85, 0.3)
	var places := bundle_places(_spec)
	for cut: bool in [false, true]:
		var blocks := SurfaceTool.new()
		var rods := SurfaceTool.new()
		var open := 0
		for at in places:
			if _in_wedge(at) != cut:
				continue
			var centre := Vector3(at.x * pitch, 0.0, at.y * pitch)
			blocks.append_from(block, 0, Transform3D(Basis.IDENTITY, centre))
			if cut:
				continue
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not (at + way in places and _in_wedge(at + way)):
					continue
				var out := Vector3(way.x, 0.0, way.y)
				var along := Vector3(way.y, 0.0, way.x)
				for i in across:
					var place := centre + out * width * 0.5 + along * (i - across / 2) * rod_pitch
					rods.append_from(rod, 0, Transform3D(Basis.IDENTITY, place))
					open += 1
		part.add_mesh(blocks.commit(), material, 0.0, cut)
		if open > 0:
			part.add_mesh(rods.commit(), bare)
	for at in places:
		var points := PackedVector3Array()
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				for y: float in [-0.5, 0.5]:
					points.append(Vector3((at.x + x) * pitch, y * length, (at.y + z) * pitch))
		part.add_hull(points, _in_wedge(at))
