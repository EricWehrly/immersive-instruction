class_name PartCard
extends PanelContainer
## One part on a card: a picture taken of its own model, cut open, and its name.

const SIZE := Vector2(128, 178)
const PICTURE := 232
const YAW := deg_to_rad(35.0)
const PITCH := deg_to_rad(-28.0)

var id: StringName
var name_label := Label.new()
var picture := TextureRect.new()

var _style := StyleBoxFlat.new()
var _edge := Color.WHITE


func _init(part: MachinePart, edge: Color) -> void:
	id = part.id
	_edge = edge
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style.bg_color = Color(0.1, 0.13, 0.18)
	_style.set_corner_radius_all(10)
	_style.set_border_width_all(3)
	_style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", _style)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var studio := _studio(part)
	add_child(studio)
	picture.texture = studio.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(0, SIZE.x - 26)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(picture)
	var entry := KnowledgeEntry.load_entry(part.id)
	name_label.text = entry.title if entry != null else String(part.id)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Unclipped, a wrapping label asks for a line per letter before it has a width, and the card grows to fit.
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", 14)
	column.add_child(name_label)
	mark(false, false)


## The front card gets the bright edge; a part not yet in the machine is washed out.
func mark(at_front: bool, in_machine: bool) -> void:
	_style.border_color = _edge if at_front else Color(0.3, 0.36, 0.45)
	picture.modulate = Color.WHITE if in_machine else Color(0.55, 0.6, 0.7, 0.75)


# A world of its own with the part's meshes where they are at home, drawn once.
static func _studio(part: MachinePart) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(PICTURE, PICTURE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var box := AABB()
	var first := true
	for source in part.mesh_instances():
		if (source.get_parent() as MachinePart).cuts(source):
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		copy.material_override = source.material_override
		copy.transform = source.transform
		viewport.add_child(copy)
		var around := source.transform * source.get_aabb()
		box = around if first else box.merge(around)
		first = false
	var basis := Basis.from_euler(Vector3(PITCH, YAW, 0.0))
	var reach := 0.0
	for i in 8:
		var off := box.get_endpoint(i) - box.get_center()
		reach = maxf(reach, maxf(absf(off.dot(basis.x)), absf(off.dot(basis.y))))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(reach * 2.15, 0.1)
	camera.far = box.size.length() * 3.0 + 10.0
	camera.transform = Transform3D(basis, box.get_center() + basis.z * (box.size.length() + 1.0))
	viewport.add_child(camera)
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var environment := Environment.new()
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, -20.0, 0.0)
	light.light_energy = 1.3
	viewport.add_child(light)
	return viewport
