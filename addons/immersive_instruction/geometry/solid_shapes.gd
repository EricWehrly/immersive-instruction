class_name SolidShapes
extends RefCounted
## Closed solids SolidSweep's two shapes do not cover: a bevelled box, a bevelled cylinder, a round
## tube along a path, joining many meshes that share a material into one, and hanging a mesh or a named
## group under a node.

const BEND_STEPS := 6


## A box centred on the origin with every edge flattened by `bevel`.
static func bevel_box(size: Vector3, bevel: float) -> ArrayMesh:
	var half := Vector2(size.x, size.y) * 0.5
	var edge := minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.3)
	var full := SolidSweep.chamfer(_rectangle(half), edge)
	var end := SolidSweep.chamfer(_rectangle(half - Vector2(edge, edge)), edge * 0.6)
	var depth := size.z * 0.5
	var rings: Array[PackedVector3Array] = []
	for layer: Array in [[end, -depth], [full, -depth + edge], [full, depth - edge], [end, depth]]:
		var ring := PackedVector3Array()
		for point: Vector2 in layer[0]:
			ring.append(Vector3(point.x, point.y, layer[1]))
		rings.append(ring)
	return SolidSweep.loft(rings, false, end)


## Upright on the origin: its foot at y = 0.
static func cylinder(radius: float, height: float, bevel: float, sides: int = 24) -> ArrayMesh:
	var edge := minf(bevel, minf(radius, height) * 0.3)
	return SolidSweep.revolve(PackedVector2Array([Vector2(0.0, 0.0), Vector2(radius - edge, 0.0),
			Vector2(radius, edge), Vector2(radius, height - edge), Vector2(radius - edge, height),
			Vector2(0.0, height)]), 0.0, TAU, sides)


## `path` with each inner corner replaced by a curve that starts `radius` short of it.
static func rounded_path(path: PackedVector3Array, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array([path[0]])
	for i in range(1, path.size() - 1):
		var corner := path[i]
		var enter := corner.move_toward(path[i - 1], minf(radius, corner.distance_to(path[i - 1]) * 0.45))
		var leave := corner.move_toward(path[i + 1], minf(radius, corner.distance_to(path[i + 1]) * 0.45))
		for step in BEND_STEPS + 1:
			var t := float(step) / BEND_STEPS
			out.append(enter.lerp(corner, t).lerp(corner.lerp(leave, t), t))
	out.append(path[path.size() - 1])
	return out


static func tube(path: PackedVector3Array, radius: float, sides: int = 10) -> ArrayMesh:
	var outline := PackedVector2Array()
	for side in sides:
		outline.append(Vector2.from_angle(TAU * side / sides) * radius)
	var rings: Array[PackedVector3Array] = []
	var first := (path[1] - path[0]).normalized()
	var across := first.cross(Vector3.UP if absf(first.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in path.size():
		var into := (path[i] - path[maxi(i - 1, 0)]).normalized()
		var from := (path[mini(i + 1, path.size() - 1)] - path[i]).normalized()
		var along := (into + from).normalized()
		# Carried from ring to ring, so the tube does not twist.
		across = (across - along * across.dot(along)).normalized()
		var up := along.cross(across)
		var ring := PackedVector3Array()
		for point in outline:
			ring.append(path[i] + across * point.x + up * point.y)
		rings.append(ring)
	return SolidSweep.loft(rings, false, outline)


## One mesh from many, so that everything of one material is one draw call. An entry is [mesh, transform].
static func merged(entries: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry: Array in entries:
		tool.append_from(entry[0], 0, entry[1])
	return tool.commit()


static func group(node_name: String, under: Node) -> Node3D:
	var made := Node3D.new()
	made.name = node_name
	under.add_child(made)
	return made


static func place(under: Node, node_name: String, mesh: Mesh, material: Material, at: Vector3 = Vector3.ZERO,
		basis := Basis.IDENTITY) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = Transform3D(basis, at)
	under.add_child(instance)
	return instance


static func _rectangle(half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y),
			Vector2(-half.x, half.y)])
