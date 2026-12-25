class_name MeshProbe
extends RefCounted
## Measurements of a built mesh for the tests.


static func vertices(mesh: Mesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


static func triangles(mesh: Mesh) -> int:
	var indices: Variant = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	@warning_ignore("integer_division")
	return (indices.size() if indices != null and indices.size() > 0 else vertices(mesh).size()) / 3


static func _corners(mesh: Mesh) -> PackedInt32Array:
	var indices: Variant = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	if indices != null and indices.size() > 0:
		return indices
	var out := PackedInt32Array(range(vertices(mesh).size()))
	return out


## Positive when the surface faces outward (Godot's front faces are clockwise).
static func volume(mesh: Mesh) -> float:
	var points := vertices(mesh)
	var corners := _corners(mesh)
	var total := 0.0
	for t in range(0, corners.size(), 3):
		total += points[corners[t]].dot(points[corners[t + 1]].cross(points[corners[t + 2]]))
	return -total / 6.0


## Edges not matched by exactly one edge running the other way.
static func open_edges(mesh: Mesh) -> int:
	var points := vertices(mesh)
	var corners := _corners(mesh)
	var balance: Dictionary = {}
	for t in range(0, corners.size(), 3):
		for i in 3:
			var a := Vector3i((points[corners[t + i]] * 10000.0).round())
			var b := Vector3i((points[corners[t + (i + 1) % 3]] * 10000.0).round())
			if a == b:
				continue
			var forward := [a, b]
			var back := [b, a]
			if balance.get(back, 0) > 0:
				balance[back] -= 1
			else:
				balance[forward] = balance.get(forward, 0) + 1
	var open := 0
	for count: int in balance.values():
		open += count
	return open


## Triangles whose shading normals point the other way from the side they are drawn on.
static func inward_triangles(mesh: Mesh) -> int:
	var arrays := mesh.surface_get_arrays(0)
	var points := vertices(mesh)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var corners := _corners(mesh)
	var wrong := 0
	for t in range(0, corners.size(), 3):
		var a := points[corners[t]]
		var front := (points[corners[t + 2]] - a).cross(points[corners[t + 1]] - a)
		if front.length() < 0.0000001:
			continue
		var shading := normals[corners[t]] + normals[corners[t + 1]] + normals[corners[t + 2]]
		if front.dot(shading) <= 0.0:
			wrong += 1
	return wrong
