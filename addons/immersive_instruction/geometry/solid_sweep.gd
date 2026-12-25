class_name SolidSweep
extends RefCounted
## Closed solids from cross-sections, as ArrayMesh: a profile revolved about Y (whole or a sector, with
## bevels) and a D-shaped ring swept in its own plane. Pure functions.
##
## A profile point is Vector2(radius, height). Angle 0 points along +Z and grows towards +X, so
## Basis(Vector3.UP, angle) carries a mesh built at angle 0 to any other angle.

const CREASE_DEG := 35.0
const CHAMFER_TURN_DEG := 30.0


static func radial(angle: float) -> Vector3:
	return Vector3(sin(angle), 0.0, cos(angle))


static func at_angle(point: Vector2, angle: float) -> Vector3:
	return Vector3(point.x * sin(angle), point.y, point.x * cos(angle))


## `gap` is the clearance taken out of a sector's angular span (split between both ends) and `bevel`
## chamfers its edges; both are metres and are ignored on a full turn.
static func revolve(profile: PackedVector2Array, angle_from: float, angle_to: float, segments: int,
		bevel: float = 0.0, gap: float = 0.0) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	if angle_to - angle_from >= TAU - 0.0001:
		for i in segments:
			var angle := angle_from + TAU * i / segments
			var ring := PackedVector3Array()
			for point in profile:
				ring.append(at_angle(point, angle))
			rings.append(ring)
		return loft(rings, true)
	var full := profile
	var ends := profile
	if bevel > 0.0:
		full = chamfer(profile, bevel)
		# Inset before chamfering: the short flats of a chamfered outline turn inside out when inset.
		ends = chamfer(inset(profile, bevel), bevel)
		rings.append(_end_ring(ends, angle_from, gap * 0.5))
	for i in segments + 1:
		var ring := PackedVector3Array()
		for point in full:
			var trim := (gap * 0.5 + bevel) / maxf(point.x, 0.05)
			ring.append(at_angle(point, lerpf(angle_from + trim, angle_to - trim, float(i) / segments)))
		rings.append(ring)
	if bevel > 0.0:
		rings.append(_end_ring(ends, angle_to, -gap * 0.5))
	return loft(rings, false, ends)


## A ring lying in the plane of angle 0, between two outlines with matching point counts.
## `half_widths` are the tangential half thickness at each inner then each outer point.
static func swept_ring(inner: PackedVector2Array, outer: PackedVector2Array, inner_half: PackedFloat32Array,
		outer_half: PackedFloat32Array, bevel: float) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for i in inner.size():
		var a := inner[i]
		var b := outer[i]
		var along := (b - a).normalized()
		var edge := minf(bevel, minf(a.distance_to(b), minf(inner_half[i], outer_half[i]) * 2.0) * 0.3)
		var near := a + along * edge
		var far := b - along * edge
		var ri := inner_half[i]
		var ro := outer_half[i]
		rings.append(PackedVector3Array([
			Vector3(-ri, near.y, near.x), Vector3(-ro, far.y, far.x), Vector3(-ro + edge, b.y, b.x),
			Vector3(ro - edge, b.y, b.x), Vector3(ro, far.y, far.x), Vector3(ri, near.y, near.x),
			Vector3(ri - edge, a.y, a.x), Vector3(-ri + edge, a.y, a.x)]))
	return loft(rings, true)


## Joins equal-sized rings into a closed surface. An open path needs `cap`, the 2D outline of a ring
## in the same point order. Normals are smooth across faces closer than CREASE_DEG and hard otherwise.
static func loft(rings: Array[PackedVector3Array], closed_path: bool,
		cap: PackedVector2Array = PackedVector2Array()) -> ArrayMesh:
	var count := rings.size()
	var sides := rings[0].size()
	var spans := count if closed_path else count - 1
	var face_normals := PackedVector3Array()
	face_normals.resize(spans * sides)
	var volume := 0.0
	for i in spans:
		var next := (i + 1) % count
		for j in sides:
			var k := (j + 1) % sides
			var a := rings[i][j]
			var b := rings[next][j]
			var c := rings[next][k]
			var d := rings[i][k]
			face_normals[i * sides + j] = (c - a).cross(d - b)
			volume += a.dot(b.cross(c)) + a.dot(c.cross(d))
	var cap_triangles := PackedInt32Array()
	if not closed_path:
		cap_triangles = _cap_triangles(cap)
		for t in range(0, cap_triangles.size(), 3):
			var first := rings[0]
			var last := rings[count - 1]
			volume += first[cap_triangles[t]].dot(first[cap_triangles[t + 1]].cross(first[cap_triangles[t + 2]]))
			volume += last[cap_triangles[t]].dot(last[cap_triangles[t + 2]].cross(last[cap_triangles[t + 1]]))
	var outward := 1.0 if volume > 0.0 else -1.0

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var cos_crease := cos(deg_to_rad(CREASE_DEG))
	for i in spans:
		var next := (i + 1) % count
		for j in sides:
			var k := (j + 1) % sides
			var own := face_normals[i * sides + j]
			var corners: Array[Vector2i] = [Vector2i(i, j), Vector2i(next, j), Vector2i(next, k), Vector2i(i, k)]
			var corner_normals := PackedVector3Array()
			for corner in corners:
				corner_normals.append(outward * _corner_normal(face_normals, corner, own, count, sides,
						closed_path, cos_crease))
			for triangle: Vector3i in [Vector3i(0, 1, 2), Vector3i(0, 2, 3)]:
				var order := [triangle.x, triangle.z, triangle.y] if outward > 0.0 else [triangle.x, triangle.y, triangle.z]
				_append_triangle(vertices, normals,
						[rings[corners[order[0]].x][corners[order[0]].y],
						rings[corners[order[1]].x][corners[order[1]].y],
						rings[corners[order[2]].x][corners[order[2]].y]],
						[corner_normals[order[0]], corner_normals[order[1]], corner_normals[order[2]]])
	if not closed_path:
		for end in 2:
			var ring := rings[0] if end == 0 else rings[count - 1]
			for t in range(0, cap_triangles.size(), 3):
				var p := ring[cap_triangles[t]]
				var q := ring[cap_triangles[t + 1]]
				var r := ring[cap_triangles[t + 2]]
				if end == 1:
					var swap := q
					q = r
					r = swap
				var normal := (q - p).cross(r - p).normalized() * outward
				# Godot's front faces are clockwise, the reverse of the right-hand rule.
				if outward > 0.0:
					_append_triangle(vertices, normals, [p, r, q], [normal, normal, normal])
				else:
					_append_triangle(vertices, normals, [p, q, r], [normal, normal, normal])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Replaces every sharp corner of a closed outline with a flat of `size` along each edge.
static func chamfer(polygon: PackedVector2Array, size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := polygon.size()
	for i in count:
		var here := polygon[i]
		var before := polygon[(i - 1 + count) % count]
		var after := polygon[(i + 1) % count]
		if absf((here - before).angle_to(after - here)) < deg_to_rad(CHAMFER_TURN_DEG):
			out.append(here)
			continue
		out.append(here.move_toward(before, minf(size, here.distance_to(before) * 0.35)))
		out.append(here.move_toward(after, minf(size, here.distance_to(after) * 0.35)))
	return out


## The outline moved `distance` inwards (negative: outwards), point for point.
static func inset(polygon: PackedVector2Array, distance: float) -> PackedVector2Array:
	var side := 1.0 if signed_area(polygon) > 0.0 else -1.0
	var out := PackedVector2Array()
	var count := polygon.size()
	for i in count:
		var here := polygon[i]
		var into := (here - polygon[(i - 1 + count) % count]).normalized()
		var from := (polygon[(i + 1) % count] - here).normalized()
		var n1 := into.orthogonal() * -side
		var n2 := from.orthogonal() * -side
		out.append(here + (n1 + n2) * distance / maxf(1.0 + n1.dot(n2), 0.5))
	return out


static func signed_area(polygon: PackedVector2Array) -> float:
	var area := 0.0
	for i in polygon.size():
		area += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return area * 0.5


static func _end_ring(outline: PackedVector2Array, angle: float, trim_arc: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for point in outline:
		ring.append(at_angle(point, angle + trim_arc / maxf(point.x, 0.05)))
	return ring


static func _cap_triangles(cap: PackedVector2Array) -> PackedInt32Array:
	var triangles := Geometry2D.triangulate_polygon(cap)
	assert(not triangles.is_empty(), "SolidSweep: a sector's outline crosses itself")
	var want := signed_area(cap) > 0.0
	for t in range(0, triangles.size(), 3):
		var a := cap[triangles[t]]
		if ((cap[triangles[t + 1]] - a).cross(cap[triangles[t + 2]] - a) > 0.0) != want:
			var swap := triangles[t + 1]
			triangles[t + 1] = triangles[t + 2]
			triangles[t + 2] = swap
	return triangles


static func _corner_normal(face_normals: PackedVector3Array, vertex: Vector2i, own: Vector3, count: int,
		sides: int, closed_path: bool, cos_crease: float) -> Vector3:
	var own_unit := own.normalized()
	var sum := Vector3.ZERO
	for di in [-1, 0]:
		var i: int = vertex.x + di
		if closed_path:
			i = (i + count) % count
		elif i < 0 or i >= count - 1:
			continue
		for dj in [-1, 0]:
			var normal := face_normals[i * sides + (vertex.y + dj + sides) % sides]
			if own_unit == Vector3.ZERO or normal.normalized().dot(own_unit) > cos_crease:
				sum += normal
	return sum.normalized()


# Faces collapsed onto the axis have no area and are left out.
static func _append_triangle(vertices: PackedVector3Array, normals: PackedVector3Array, points: Array,
		point_normals: Array) -> void:
	var a: Vector3 = points[0]
	var b: Vector3 = points[1]
	var c: Vector3 = points[2]
	if a.is_equal_approx(b) or b.is_equal_approx(c) or c.is_equal_approx(a):
		return
	for i in 3:
		vertices.append(points[i])
		normals.append(point_normals[i])
