class_name TokamakBuilder
extends RefCounted
## Turns a TokamakSpec into its tree of MachineParts, assembled. Pure: nothing outside the returned
## node is touched. Also owns how far each kind of piece moves when taken out.
##
## The returned node's children are the parts, outside-in, which is the order they come apart in.

## Half the wedge a cutaway removes, degrees either side of +Z.
const CUT_HALF_DEG := 60.0
const CRYOSTAT_RIBS := 18
## How far the cryostat's trim stands out from it, as a share of its radius.
const CRYOSTAT_TRIM_SHARE := 0.024
## What each part meets on its way out, if that is still home.
const PASSES_THROUGH := {
	&"tokamak.magnets.poloidal": [&"tokamak.cryostat"],
	&"tokamak.magnets.toroidal": [&"tokamak.cryostat", &"tokamak.magnets.poloidal"],
	&"tokamak.magnets.solenoid": [&"tokamak.cryostat"],
	&"tokamak.vessel": [&"tokamak.cryostat", &"tokamak.magnets.poloidal", &"tokamak.magnets.toroidal"],
	&"tokamak.blanket": [&"tokamak.cryostat", &"tokamak.magnets.poloidal", &"tokamak.magnets.toroidal",
			&"tokamak.vessel"],
	&"tokamak.divertor": [&"tokamak.cryostat", &"tokamak.magnets.poloidal", &"tokamak.magnets.toroidal",
			&"tokamak.vessel"],
}
## The order the exhibit builds a machine up in: each part answers a problem the ones before it leave. Not
## how a tokamak is assembled. A design without one of these skips it.
const BUILD_ORDER: Array[StringName] = [
	&"tokamak.plasma", &"tokamak.magnets.toroidal", &"tokamak.magnets.solenoid", &"tokamak.magnets.poloidal",
	&"tokamak.vessel", &"tokamak.blanket", &"tokamak.divertor", &"tokamak.cryostat",
]

var _spec: TokamakSpec
var _section: TokamakSection
var _materials: TokamakMaterials
var _travel: Dictionary
var _root := Node3D.new()


static func build(spec: TokamakSpec) -> Node3D:
	var builder := TokamakBuilder.new()
	builder._spec = spec
	builder._section = TokamakSection.new(spec)
	builder._materials = TokamakMaterials.new(spec.num("major_radius") / 6.2,
			spec.num("elongation") * spec.num("minor_radius"))
	builder._travel = travels(builder._section)
	builder._root.name = "Tokamak"
	if spec.has("cryostat_radius"):
		builder._cryostat()
	builder._poloidal()
	builder._toroidal()
	builder._solenoid()
	builder._vessel()
	builder._blanket()
	builder._divertor()
	builder._plasma()
	return builder._root


## Metres each kind moves when fully out, chosen so that nothing overlaps once everything has.
static func travels(section: TokamakSection) -> Dictionary:
	var spec := section.spec
	var minor := spec.num("minor_radius")
	var margin := minor * 0.25
	var half_sector := cos(PI / spec.count("vessel_sectors"))
	var plasma_top := spec.num("elongation") * minor
	var blanket: float = spec.num("major_radius") + minor \
			- _least_radius(section.wall_outline(section.blanket_inner())) * half_sector + margin
	var vessel: float = _most_radius(section.wall_outline(section.blanket_outer())) + blanket \
			- _least_radius(section.wall_outline(section.vessel_inner())) * half_sector + margin
	var toroidal: float = _most_radius(section.wall_outline(section.vessel_outer())) + vessel \
			- spec.num("tf_inner_radius") + margin
	var rings := spec.num("tf_half_height") + margin * 2.0
	var out := {
		"blanket": blanket, "vessel": vessel, "toroidal": toroidal, "poloidal": rings,
		"solenoid": spec.num("solenoid_height") * 0.5 + plasma_top + margin,
		"divertor": plasma_top * 1.2 + margin,
	}
	if spec.has("cryostat_radius"):
		var lowest := 0.0
		for ring: Vector4 in spec.rings():
			lowest = minf(lowest, ring.y - ring.w)
		out["lid"] = rings + margin * 2.0
		out["body"] = spec.num("cryostat_lid_height") - (lowest - rings) + margin * 2.0
	return out


static func _least_radius(outline: PackedVector2Array) -> float:
	var out := INF
	for point in outline:
		out = minf(out, point.x)
	return out


static func _most_radius(outline: PackedVector2Array) -> float:
	var out := 0.0
	for point in outline:
		out = maxf(out, point.x)
	return out


func _part(id: StringName) -> MachinePart:
	var part := MachinePart.make(id)
	part.passes_through.assign(PASSES_THROUGH.get(id, []))
	_root.add_child(part)
	return part


static func is_cut(angle: float) -> bool:
	return absf(wrapf(rad_to_deg(angle), -180.0, 180.0)) < CUT_HALF_DEG + 0.1


static func _merged(meshes: Array[ArrayMesh]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	for mesh in meshes:
		tool.append_from(mesh, 0, Transform3D.IDENTITY)
	return tool.commit()


## Clickable convex blocks along two matching polylines, over an angle range.
static func _hulls(part: MachinePart, inner: PackedVector2Array, outer: PackedVector2Array,
		angle_from: float, angle_to: float, steps: int, cut: bool = false) -> void:
	for step in steps:
		var a := lerpf(angle_from, angle_to, float(step) / steps)
		var b := lerpf(angle_from, angle_to, float(step + 1) / steps)
		for i in inner.size() - 1:
			var points := PackedVector3Array()
			for angle in [a, b]:
				for point in [inner[i], inner[i + 1], outer[i], outer[i + 1]]:
					points.append(SolidSweep.at_angle(point, angle))
			part.add_hull(points, cut)


## The rear and front spans of a full ring, so that a cutaway can drop the front.
static func _arcs() -> Array:
	var half := deg_to_rad(CUT_HALF_DEG)
	return [[half, TAU - half, false], [-half, half, true]]


func _cryostat() -> void:
	var part := _part(&"tokamak.cryostat")
	var body := part.add_piece("body", Vector3.DOWN * _travel["body"])
	var lid := part.add_piece("lid", Vector3.UP * _travel["lid"])
	var radius := _spec.num("cryostat_radius")
	var wall := _spec.num("cryostat_wall")
	var base := -_spec.num("cryostat_half_height")
	var rim := _spec.num("cryostat_lid_height")
	var rib := radius * CRYOSTAT_TRIM_SHARE
	for arc: Array in _arcs():
		var from: float = arc[0]
		var to: float = arc[1]
		var cut: bool = arc[2]
		var segments := int((to - from) / TAU * 96)
		var shell := SolidSweep.revolve(_section.cryostat_body_profile(), from, to, segments)
		var body_trim: Array[ArrayMesh] = []
		for height: float in [base + wall, base + (rim - base) * 0.33, base + (rim - base) * 0.66, rim - rib]:
			body_trim.append(SolidSweep.revolve(TokamakSection.rectangle(
					Vector2(radius - wall * 0.5, height - rib * 0.5), Vector2(radius + rib, height + rib * 0.5)),
					from, to, segments))
		var lid_trim: Array[ArrayMesh] = [SolidSweep.revolve(TokamakSection.rectangle(
				Vector2(radius - wall, rim + 0.01), Vector2(radius + rib * 1.4, rim + rib)), from, to, segments)]
		var ridge := _section.cryostat_dome(wall * 0.5, wall + rib * 0.7).slice(1, 17)
		var seat := _section.cryostat_dome(wall * 0.5).slice(1, 17)
		seat.reverse()
		ridge.append_array(seat)
		for i in CRYOSTAT_RIBS:
			var angle := TAU * (i + 0.5) / CRYOSTAT_RIBS
			if is_cut(angle) != cut:
				continue
			var half := rib * 0.35 / radius
			body_trim.append(SolidSweep.revolve(TokamakSection.rectangle(
					Vector2(radius - wall * 0.5, base + 0.01), Vector2(radius + rib * 0.8, rim - 0.01)),
					angle - half, angle + half, 1))
			lid_trim.append(SolidSweep.revolve(ridge, angle - half, angle + half, 1))
		body.add_mesh(shell, _materials.cryostat, 0.0, cut)
		body.add_mesh(_merged(body_trim), _materials.cryostat_trim, 0.0, cut)
		lid.add_mesh(SolidSweep.revolve(_section.cryostat_lid_profile(), from, to, segments),
				_materials.cryostat, 0.0, cut)
		lid.add_mesh(_merged(lid_trim), _materials.cryostat_trim, 0.0, cut)
		var steps := 4 if cut else 8
		_hulls(body, PackedVector2Array([Vector2(radius - wall, base), Vector2(radius - wall, rim)]),
				PackedVector2Array([Vector2(radius + rib, base), Vector2(radius + rib, rim)]), from, to, steps, cut)
		_hulls(lid, _section.cryostat_dome(wall, 0.0, 4), _section.cryostat_dome(0.0, 0.0, 4), from, to, steps, cut)


func _poloidal() -> void:
	var part := _part(&"tokamak.magnets.poloidal")
	var rings := _spec.rings()
	for i in rings.size():
		var ring: Vector4 = rings[i]
		var up := 1.0 if ring.y > 0.0 else -1.0
		var piece := part.add_piece("ring_%d" % i, Vector3.UP * up * _travel["poloidal"])
		var case_profile := TokamakSection.ring_profile(ring)
		var band := TokamakSection.rectangle(Vector2(ring.x + ring.z - 0.01, ring.y - ring.w * 0.45),
				Vector2(ring.x + ring.z * 1.1, ring.y + ring.w * 0.45))
		for arc: Array in _arcs():
			var from: float = arc[0]
			var to: float = arc[1]
			var cut: bool = arc[2]
			var segments := int((to - from) / TAU * 128)
			piece.add_mesh(SolidSweep.revolve(case_profile, from, to, segments, ring.z * 0.18, 0.001),
					_materials.ring_case, 0.0, cut)
			piece.add_mesh(SolidSweep.revolve(band, from, to, segments), _materials.copper, 0.0, cut)
			_hulls(piece, PackedVector2Array([case_profile[0], case_profile[3]]),
					PackedVector2Array([case_profile[1], case_profile[2]]), from, to, 4 if cut else 8, cut)


func _toroidal() -> void:
	var part := _part(&"tokamak.magnets.toroidal")
	var inner := _section.coil_outline(true)
	var outer := _section.coil_outline(false)
	var inner_half := PackedFloat32Array()
	var outer_half := PackedFloat32Array()
	var band_from := PackedVector2Array()
	var band_to := PackedVector2Array()
	var band_from_half := PackedFloat32Array()
	var band_to_half := PackedFloat32Array()
	var width := _spec.num("tf_width")
	for i in inner.size():
		inner_half.append(_section.coil_half_width(inner[i].x))
		outer_half.append(_section.coil_half_width(outer[i].x))
		var away := (outer[i] - inner[i]).normalized()
		band_from.append(outer[i] - away * width * 0.01)
		band_to.append(outer[i] + away * width * 0.06)
		band_from_half.append(outer_half[i] * 0.45)
		band_to_half.append(outer_half[i] * 0.45)
	var bare: bool = _spec.variant == &"spherical"
	var mesh := SolidSweep.swept_ring(inner, outer, inner_half, outer_half, width * 0.09)
	var band := SolidSweep.swept_ring(band_from, band_to, band_from_half, band_to_half, width * 0.01)
	var coils := _spec.count("tf_count")
	var shape_inner := PackedVector2Array()
	var shape_outer := PackedVector2Array()
	for i in range(0, inner.size() + 1, 6):
		shape_inner.append(inner[i % inner.size()])
		shape_outer.append(outer[i % outer.size()])
	shape_inner.append(inner[0])
	shape_outer.append(outer[0])
	for i in coils:
		var angle := TAU * (i + 0.5) / coils
		var cut := is_cut(angle)
		var piece := part.add_piece("coil_%d" % i, SolidSweep.radial(angle) * _travel["toroidal"])
		piece.add_mesh(mesh, _materials.copper if bare else _materials.coil_case, angle, cut)
		piece.add_mesh(band, _materials.clamp_steel if bare else _materials.copper, angle, cut)
		for k in shape_inner.size() - 1:
			var points := PackedVector3Array()
			var turn := Basis(Vector3.UP, angle)
			for at in [shape_inner[k], shape_inner[k + 1], shape_outer[k], shape_outer[k + 1]]:
				var half := _section.coil_half_width(at.x)
				points.append(turn * Vector3(-half, at.y, at.x))
				points.append(turn * Vector3(half, at.y, at.x))
			piece.add_hull(points, cut)


func _solenoid() -> void:
	var part := _part(&"tokamak.magnets.solenoid")
	var modules := _spec.count("solenoid_modules")
	var pitch := _spec.num("solenoid_height") / modules
	var first := _section.solenoid_profile(0)
	var inner := _spec.num("solenoid_inner")
	var outer := _spec.num("solenoid_outer")
	var mesh := SolidSweep.revolve(SolidSweep.chamfer(first, (outer - inner) * 0.08), 0.0, TAU, 64)
	var clamp_ring := SolidSweep.revolve(TokamakSection.rectangle(
			Vector2(inner * 1.02, first[2].y), Vector2(outer * 0.97, first[2].y + pitch * 0.07)), 0.0, TAU, 64)
	for i in modules:
		var piece := part.add_piece("module_%d" % i, Vector3.UP * _travel["solenoid"])
		for instance: MeshInstance3D in [piece.add_mesh(mesh, _materials.winding),
				piece.add_mesh(clamp_ring, _materials.clamp_steel)]:
			instance.position.y = pitch * i
		var lift := Vector2(0.0, pitch * i)
		_hulls(piece, PackedVector2Array([first[0] + lift, first[3] + lift]),
				PackedVector2Array([first[1] + lift, first[2] + lift]), 0.0, TAU, 8)


func _vessel() -> void:
	var part := _part(&"tokamak.vessel")
	var sectors := _spec.count("vessel_sectors")
	var half := PI / sectors
	var near := _section.vessel_inner()
	var far := _section.vessel_outer()
	var shell := _spec.num("vessel_shell")
	var seam := _spec.num("vessel_depth") * 0.08
	var meshes: Array[ArrayMesh] = []
	# The inner shell's sectors touch: a seam there lines up with the blanket's and shows the coils through it.
	for wall: Vector3 in [Vector3(near, near + shell, 0.0), Vector3(far - shell, far, seam)]:
		for side: float in [90.0, 270.0]:
			var profile := _section.wall_arc(side, side + 180.0, wall.x, 36)
			var back := _section.wall_arc(side, side + 180.0, wall.y, 36)
			back.reverse()
			profile.append_array(back)
			meshes.append(SolidSweep.revolve(profile, -half, half, 10, shell * 0.2, wall.z))
	var ribs: Array[ArrayMesh] = []
	var rib_half := _spec.num("vessel_depth") * 0.12 / _spec.num("major_radius")
	for at: float in [-0.5, 0.0, 0.5]:
		for side: float in [90.0, 270.0]:
			var profile := _section.wall_arc(side, side + 180.0, near + shell * 0.9, 24)
			var back := _section.wall_arc(side, side + 180.0, far - shell * 0.9, 24)
			back.reverse()
			profile.append_array(back)
			ribs.append(SolidSweep.revolve(profile, half * at - rib_half, half * at + rib_half, 1))
	var skin := _merged(meshes)
	var frame := _merged(ribs)
	var shape_inner := _section.wall_arc(0.0, 360.0, near, 12)
	var shape_outer := _section.wall_arc(0.0, 360.0, far, 12)
	for i in sectors:
		var angle := TAU * i / sectors
		var cut := is_cut(angle)
		var piece := part.add_piece("sector_%d" % i, SolidSweep.radial(angle) * _travel["vessel"])
		piece.add_mesh(skin, _materials.vessel, angle, cut)
		piece.add_mesh(frame, _materials.clamp_steel, angle, cut)
		_hulls(piece, shape_inner, shape_outer, angle - half, angle + half, 2, cut)


func _blanket() -> void:
	var part := _part(&"tokamak.blanket")
	var sectors := _spec.count("vessel_sectors")
	var half := PI / sectors
	var meshes: Array[ArrayMesh] = []
	_blanket_rows(meshes, TokamakSection.TOP, TokamakSection.DIVERTOR_FROM, _spec.count("inboard_rows"),
			_spec.count("inboard_columns") / sectors)
	_blanket_rows(meshes, TokamakSection.DIVERTOR_TO - 360.0, TokamakSection.TOP, _spec.count("outboard_rows"),
			_spec.count("outboard_columns") / sectors)
	var mesh := _merged(meshes)
	var from := TokamakSection.DIVERTOR_TO - 360.0
	var shape_inner := _section.wall_arc(from, TokamakSection.DIVERTOR_FROM, _section.blanket_inner(), 10)
	var shape_outer := _section.wall_arc(from, TokamakSection.DIVERTOR_FROM, _section.blanket_outer(), 10)
	for i in sectors:
		var angle := TAU * i / sectors
		var cut := is_cut(angle)
		var piece := part.add_piece("sector_%d" % i, SolidSweep.radial(angle) * _travel["blanket"])
		piece.add_mesh(mesh, _materials.blanket, angle, cut)
		_hulls(piece, shape_inner, shape_outer, angle - half, angle + half, 2, cut)


# One vessel sector's share of blocks between two poloidal angles.
func _blanket_rows(into: Array[ArrayMesh], from: float, to: float, rows: int, columns: int) -> void:
	var half := PI / _spec.count("vessel_sectors")
	var gap := _spec.num("blanket_thickness") * 0.11
	var near := _section.blanket_inner()
	var cuts := _section.rows(from, to, rows)
	for row in rows:
		var a := cuts[row]
		var b := cuts[row + 1]
		var length := _section.wall_point(a, near).distance_to(_section.wall_point(b, near))
		var trim := (b - a) * gap * 0.5 / length
		var profile := _section.wall_arc(a + trim, b - trim, near, 3)
		var back := _section.wall_arc(a + trim, b - trim, _section.blanket_outer(), 3)
		back.reverse()
		profile.append_array(back)
		for column in columns:
			var start := -half + 2.0 * half * column / columns
			into.append(SolidSweep.revolve(profile, start, start + 2.0 * half / columns, 2, gap * 0.7, gap))


func _divertor() -> void:
	var part := _part(&"tokamak.divertor")
	var sectors := _spec.count("vessel_sectors")
	var half := PI / sectors
	var per_sector := _spec.count("divertor_cassettes") / sectors
	var profile := _section.divertor_profile()
	var gap := _spec.num("divertor_depth") * 0.06
	var meshes: Array[ArrayMesh] = []
	for i in per_sector:
		var start := -half + 2.0 * half * i / per_sector
		meshes.append(SolidSweep.revolve(profile, start, start + 2.0 * half / per_sector, 2, gap * 0.6, gap))
	var mesh := _merged(meshes)
	var shape_inner := _section.wall_arc(TokamakSection.DIVERTOR_FROM, TokamakSection.DIVERTOR_TO,
			_section.blanket_inner(), 3, 0.5)
	var shape_outer := _section.wall_arc(TokamakSection.DIVERTOR_FROM, TokamakSection.DIVERTOR_TO,
			_section.blanket_outer(), 3)
	for i in sectors:
		var angle := TAU * i / sectors
		var piece := part.add_piece("sector_%d" % i, Vector3.DOWN * _travel["divertor"])
		piece.add_mesh(mesh, _materials.divertor, angle)
		_hulls(piece, shape_inner, shape_outer, angle - half, angle + half, 2)


func _plasma() -> void:
	var part := _part(&"tokamak.plasma")
	var outline := _section.plasma_outline()
	var centre := Vector2(_spec.num("major_radius"), 0.0)
	var strengths := [1.0, 0.35]
	for shell in 2:
		var profile := PackedVector2Array()
		for point in outline:
			profile.append(centre.lerp(point, 1.0 - 0.14 * shell))
		var instance := part.add_mesh(SolidSweep.revolve(profile, 0.0, TAU, 128),
				_materials.plasma(strengths[shell]))
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for step in 8:
		var points := PackedVector3Array()
		for i in range(0, outline.size(), 8):
			points.append(SolidSweep.at_angle(outline[i], TAU * step / 8))
			points.append(SolidSweep.at_angle(outline[i], TAU * (step + 1) / 8))
		part.add_hull(points)
