class_name WorkingShapes
extends RefCounted
## Meshes for drawings that move: glowing tubes that dashes run along, and swarms of beads whose places
## a shader works out. Pure functions.

const TUBE_SIDES := 6
const CURRENT := preload("res://addons/immersive_instruction/workings/shaders/flow_tube.gdshader")


## One tube per path, in one mesh. `dashes` holds a Vector2 per path: the dash count at its start and end.
static func tubes(paths: Array[PackedVector3Array], dashes: PackedVector2Array, radius: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for p in paths.size():
		var path := paths[p]
		var total := length(path)
		var base := vertices.size()
		var along := 0.0
		var across := Vector3.ZERO
		for i in path.size():
			if i > 0:
				along += path[i].distance_to(path[i - 1])
			var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			# Carried from ring to ring, so the tube does not twist.
			var flat := across - ahead * across.dot(ahead)
			if flat.length_squared() < 1e-6:
				flat = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT)
			across = flat.normalized()
			var up := ahead.cross(across)
			var u := lerpf(dashes[p].x, dashes[p].y, along / maxf(total, 0.0001))
			for side in TUBE_SIDES:
				var angle := TAU * side / TUBE_SIDES
				var normal := across * cos(angle) + up * sin(angle)
				vertices.append(path[i] + normal * radius)
				normals.append(normal)
				uvs.append(Vector2(u, 0.0))
		for i in path.size() - 1:
			for side in TUBE_SIDES:
				var a := base + i * TUBE_SIDES + side
				var b := base + i * TUBE_SIDES + (side + 1) % TUBE_SIDES
				indices.append_array(PackedInt32Array([a, a + TUBE_SIDES, b, b, a + TUBE_SIDES, b + TUBE_SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func length(path: PackedVector3Array) -> float:
	var out := 0.0
	for i in path.size() - 1:
		out += path[i].distance_to(path[i + 1])
	return out


## The whole number of dashes nearest `spacing` apart that fits a path, so a closed one has no seam.
static func dash_count(path: PackedVector3Array, spacing: float) -> float:
	return maxf(roundf(length(path) / spacing), 1.0)


## A tube drawing with dashes running along it at `speed` metres a second; no speed, a steady line.
static func tube_drawing(mesh: ArrayMesh, radius: float, spacing: float, speed: float, colour: Color,
		base: float = 0.12) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = CURRENT
	material.set_shader_parameter(&"colour", colour)
	material.set_shader_parameter(&"radius_m", radius)
	material.set_shader_parameter(&"dashes_per_second",
			0.0 if speed == 0.0 else MachineClock.looped(speed / spacing))
	material.set_shader_parameter(&"base_alpha", base)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	return instance


## `colours` and `data` are one per leader; each leader is drawn as `per_leader` beads in a row, which the
## shader tells apart by INSTANCE_ID. `reach` must hold everywhere a bead can go, or it is culled wrongly.
static func swarm(material: ShaderMaterial, colours: PackedColorArray, data: PackedColorArray, per_leader: int,
		reach: AABB) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var beads := MultiMesh.new()
	beads.transform_format = MultiMesh.TRANSFORM_3D
	beads.use_colors = true
	beads.use_custom_data = true
	beads.mesh = quad
	beads.instance_count = data.size() * per_leader
	for leader in data.size():
		for bead in per_leader:
			var i := leader * per_leader + bead
			beads.set_instance_transform(i, Transform3D.IDENTITY)
			beads.set_instance_color(i, colours[leader])
			beads.set_instance_custom_data(i, data[leader])
	material.set_shader_parameter(&"per_leader", per_leader)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = beads
	instance.material_override = material
	instance.custom_aabb = reach
	return instance
