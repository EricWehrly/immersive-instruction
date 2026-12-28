class_name SteamPuffs
extends MultiMeshInstance3D
## A stream of steam along this node's +Y, for where the plant is cut open and it would be seen.

const SHADER := preload("res://addons/immersive_instruction/plant/shaders/steam.gdshader")


## `ring_from` and `ring_to` are the inner and outer radius at each end. Safe on a worker thread.
static func make(count: int, length: float, ring_from: Vector2, ring_to: Vector2, puff: Vector2,
		metres_per_second: float, turns: float = 0.0) -> SteamPuffs:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"length_m", length)
	material.set_shader_parameter(&"ring_from", ring_from)
	material.set_shader_parameter(&"ring_to", ring_to)
	material.set_shader_parameter(&"puff_m", puff)
	material.set_shader_parameter(&"turns", turns)
	material.set_shader_parameter(&"trips_per_second", MachineClock.looped(metres_per_second / length))
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var puffs := MultiMesh.new()
	puffs.transform_format = MultiMesh.TRANSFORM_3D
	puffs.use_custom_data = true
	puffs.mesh = quad
	puffs.instance_count = count
	var random := RandomNumberGenerator.new()
	random.seed = count
	for i in count:
		puffs.set_instance_transform(i, Transform3D.IDENTITY)
		puffs.set_instance_custom_data(i,
				Color((i + random.randf()) / count, random.randf(), random.randf(), random.randf()))
	var stream := SteamPuffs.new()
	stream.name = "steam"
	stream.multimesh = puffs
	stream.material_override = material
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader puts each puff where it is, so the engine cannot tell what is in view.
	var wide := maxf(ring_from.y, ring_to.y) + puff.y * 1.4
	stream.custom_aabb = AABB(Vector3(-wide, -puff.y, -wide), Vector3(wide * 2.0, length + puff.y * 2.0, wide * 2.0))
	return stream
