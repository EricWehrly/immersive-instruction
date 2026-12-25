class_name TokamakSection
extends RefCounted
## The (radius, height) cross-section curves of one design, derived from its spec. The builder makes
## meshes from these and the clearance tests measure them, so a shape changed here is changed for both.
##
## `t` is the poloidal angle in degrees: 0 outboard midplane, 90 top, 180 inboard, 270 bottom.

const DIVERTOR_FROM := 235.0
const DIVERTOR_TO := 305.0
const TOP := 90.0
const COIL_SQUARENESS := 2.4
const COIL_CORNER_SHARE := 0.1

var spec: TokamakSpec


func _init(of: TokamakSpec) -> void:
	spec = of


func plasma_point(t: float) -> Vector2:
	var angle := deg_to_rad(t)
	var shape := asin(spec.num("triangularity"))
	return Vector2(
			spec.num("major_radius") + spec.num("minor_radius") * cos(angle + shape * sin(angle)),
			spec.num("elongation") * spec.num("minor_radius") * sin(angle))


## The plasma outline pushed out along its normal, and further still around the divertor trench.
func wall_point(t: float, offset: float, trench: float = 1.0) -> Vector2:
	var tangent := plasma_point(t + 0.25) - plasma_point(t - 0.25)
	var normal := Vector2(tangent.y, -tangent.x).normalized()
	return plasma_point(t) + normal * (offset + spec.num("divertor_depth") * trench * _trench_share(t))


func plasma_outline(points: int = 96) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		out.append(plasma_point(360.0 * i / points))
	return out


func wall_outline(offset: float, points: int = 96) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		out.append(wall_point(360.0 * i / points, offset))
	return out


## How far out the wall reaches at one height.
func outboard_radius(offset: float, height: float) -> float:
	var outline := wall_outline(offset, 360)
	var out := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if (a.y - height) * (b.y - height) <= 0.0 and a.y != b.y:
			out = maxf(out, lerpf(a.x, b.x, (height - a.y) / (b.y - a.y)))
	return out


## Points along the wall from `from` to `to`, both ends included.
func wall_arc(from: float, to: float, offset: float, points: int, trench: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points + 1:
		out.append(wall_point(lerpf(from, to, float(i) / points), offset, trench))
	return out


func blanket_inner() -> float:
	return spec.num("plasma_gap")


func blanket_outer() -> float:
	return blanket_inner() + spec.num("blanket_thickness")


func vessel_inner() -> float:
	return blanket_outer() + spec.num("vessel_gap")


func vessel_outer() -> float:
	return vessel_inner() + spec.num("vessel_depth")


## Splits the wall between two angles into `rows` spans of equal length.
func rows(from: float, to: float, row_count: int) -> PackedFloat32Array:
	const STEPS := 200
	var lengths := PackedFloat32Array([0.0])
	var last := wall_point(from, blanket_inner())
	for i in STEPS:
		var here := wall_point(lerpf(from, to, float(i + 1) / STEPS), blanket_inner())
		lengths.append(lengths[i] + last.distance_to(here))
		last = here
	var cuts := PackedFloat32Array([from])
	var i := 0
	for row in range(1, row_count):
		var target := lengths[STEPS] * row / row_count
		while lengths[i] < target:
			i += 1
		cuts.append(lerpf(from, to, float(i) / STEPS))
	cuts.append(to)
	return cuts


## The divertor's side of the trench: a dome in the middle, a target channel either side.
func divertor_face(points: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	var half := (DIVERTOR_TO - DIVERTOR_FROM) * 0.5
	for i in points + 1:
		var t := lerpf(DIVERTOR_FROM, DIVERTOR_TO, float(i) / points)
		var share := 0.2 + 0.5 * sin(PI * absf(t - 270.0) / half)
		out.append(wall_point(t, blanket_inner(), share))
	return out


func divertor_profile() -> PackedVector2Array:
	var out := divertor_face()
	var back := wall_arc(DIVERTOR_FROM, DIVERTOR_TO, blanket_outer(), 16)
	back.reverse()
	out.append_array(back)
	return out


## The toroidal coil's D. `bore` gives its inner face, otherwise its outer one. Both have the same
## point count and order, which the swept ring relies on.
func coil_outline(bore: bool) -> PackedVector2Array:
	var inboard := spec.num("tf_bore_radius" if bore else "tf_inner_radius")
	var outboard := spec.num("tf_bore_outer_radius" if bore else "tf_outer_radius")
	var half := spec.num("tf_bore_half_height" if bore else "tf_half_height")
	var corner := (outboard - inboard) * COIL_CORNER_SHARE
	var out := PackedVector2Array()
	for i in 12:
		out.append(Vector2(inboard, lerpf(-half + corner, half - corner, i / 12.0)))
	for i in 5:
		var angle := PI * 0.5 * i / 5.0
		out.append(Vector2(inboard + corner * (1.0 - cos(angle)), half - corner + corner * sin(angle)))
	var start := inboard + corner
	for i in 40:
		var u := PI * i / 40.0
		out.append(Vector2(
				start + (outboard - start) * pow(sin(u), 2.0 / COIL_SQUARENESS),
				half * signf(cos(u)) * pow(absf(cos(u)), 2.0 / COIL_SQUARENESS)))
	for i in 5:
		var angle := PI * 0.5 * i / 5.0
		out.append(Vector2(start - corner * sin(angle), -half + corner * (1.0 - cos(angle))))
	return out


## Tangential half thickness of a toroidal coil at a radius: the inboard legs are wedges, so that
## neighbours never meet on the centre column.
func coil_half_width(radius: float) -> float:
	var wedge := radius * tan(PI / spec.count("tf_count")) * 0.92
	return minf(spec.num("tf_width") * 0.5, wedge)


static func rectangle(from: Vector2, to: Vector2) -> PackedVector2Array:
	return PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])


static func ring_profile(ring: Vector4) -> PackedVector2Array:
	return rectangle(Vector2(ring.x - ring.z, ring.y - ring.w), Vector2(ring.x + ring.z, ring.y + ring.w))


func solenoid_profile(module: int) -> PackedVector2Array:
	var modules := spec.count("solenoid_modules")
	var pitch := spec.num("solenoid_height") / modules
	var bottom := -spec.num("solenoid_height") * 0.5 + pitch * module
	return rectangle(Vector2(spec.num("solenoid_inner"), bottom + pitch * 0.04),
			Vector2(spec.num("solenoid_outer"), bottom + pitch * 0.96))


func cryostat_body_profile() -> PackedVector2Array:
	var radius := spec.num("cryostat_radius")
	var wall := spec.num("cryostat_wall")
	var base := -spec.num("cryostat_half_height")
	var lid := spec.num("cryostat_lid_height")
	return PackedVector2Array([Vector2(0.01, base), Vector2(radius, base), Vector2(radius, lid),
			Vector2(radius - wall, lid), Vector2(radius - wall, base + wall), Vector2(0.01, base + wall)])


## The dome's arc from rim to crown. `inside` shrinks it by the wall, `proud` grows it for ribs.
func cryostat_dome(inside: float, proud: float = 0.0, points: int = 20) -> PackedVector2Array:
	var radius := spec.num("cryostat_radius") - inside + proud
	var lid := spec.num("cryostat_lid_height")
	var rise := spec.num("cryostat_half_height") - lid - inside + proud
	var out := PackedVector2Array()
	for i in points + 1:
		var angle := PI * 0.5 * i / points
		out.append(Vector2(maxf(radius * cos(angle), 0.01), lid + rise * sin(angle)))
	return out


func cryostat_lid_profile() -> PackedVector2Array:
	var out := cryostat_dome(0.0)
	var inner := cryostat_dome(spec.num("cryostat_wall"))
	inner.reverse()
	out.append_array(inner)
	return out


func _trench_share(t: float) -> float:
	var from_bottom := absf(wrapf(t - 270.0, -180.0, 180.0))
	return 1.0 - smoothstep(14.0, 46.0, from_bottom)
