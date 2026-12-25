class_name MachineVisit
extends Node3D
## A walk in and round the machine: starting and ending it, the walker and its place, what is solid while
## it lasts (floor, parts, decks and rails), the lights for it, and what a click describes.

## Parts' clickable areas are on layer 1 only, so a walker masked to this meets bodies and nothing else.
const SOLID_LAYER := 1 << 1
const PLASMA := &"tokamak.plasma"
const FADE_SECONDS := 0.25
const RAIL_HEIGHT := 1.05
const AIM_REACH := 200.0
## Feet this far under the floor have fallen off.
const FALLEN := 5.0

var on_foot := false
var place := MachineEvents.Place.HALL
var walker: FirstPersonWalker
## What a person on foot cannot walk through besides the machine, in the hall's space.
var plant_boxes: Array[AABB] = []
var floor_height := 0.0
## What the last start spent making things solid.
var solids_msec := 0.0

var _disassembly: MachineDisassembly
var _spec: TokamakSpec
var _radius := 0.0
var _plan: TokamakWalkPlan
var _saved: Dictionary
var _solids: Node3D
# Mesh -> its trimesh shape, kept while the machine is.
var _shapes: Dictionary = {}
var _fade := ColorRect.new()
var _fading: Tween
var _deck_material := StandardMaterial3D.new()


func _init(disassembly: MachineDisassembly) -> void:
	_disassembly = disassembly
	_deck_material.albedo_color = Color(0.2, 0.2, 0.2)
	_deck_material.roughness = 0.9


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.VisitAsked, _on_visit_asked)
	EventBus.subscribe(MachineEvents.VisitEndAsked, _on_visit_end_asked)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.VisitAsked, _on_visit_asked)
	EventBus.unsubscribe(MachineEvents.VisitEndAsked, _on_visit_end_asked)


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0, 0, 0, 0)
	layer.add_child(_fade)


## `floor_under` and `radius` describe the whole, assembled machine.
## Without a `spec` there is nothing laid out to walk through.
func set_machine(spec: TokamakSpec, floor_under: float, radius: float) -> void:
	_spec = spec
	floor_height = floor_under
	_radius = radius
	_shapes.clear()


func start(wanted: MachineEvents.Place) -> void:
	if _spec == null:
		return
	if not on_foot:
		_saved = _disassembly.state()
		_disassembly.show_finished()
		var began := Time.get_ticks_usec()
		_plan = TokamakWalkPlan.make(_spec, floor_height, _radius, _disassembly.cutaway)
		_build_solids()
		solids_msec = (Time.get_ticks_usec() - began) / 1000.0
		walker = FirstPersonWalker.new()
		walker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		walker.collision_mask = SOLID_LAYER
		walker.position = _plan.places[wanted]["feet"]
		add_child(walker)
		MouseCapture.capture()
		on_foot = true
	_go_to(wanted)
	_fade_in()
	EventBus.emit(MachineEvents.VisitChanged.new(true, place))


func end() -> void:
	if not on_foot:
		return
	on_foot = false
	remove_child(walker)
	walker.queue_free()
	walker = null
	remove_child(_solids)
	_solids.queue_free()
	_disassembly.restore(_saved)
	_fade_in()
	EventBus.emit(MachineEvents.VisitChanged.new(false, place))


## Selects the part under the middle of the view. The plasma only when nothing is behind it.
func describe_aim() -> void:
	var from := walker.camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - walker.camera.global_basis.z * AIM_REACH, 1)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var space := get_world_3d().direct_space_state
	var plasma: InteractiveViewerPart
	var hit := space.intersect_ray(query)
	while not hit.is_empty() and (hit["collider"] as InteractiveViewerPart).id == PLASMA:
		plasma = hit["collider"]
		query.exclude = query.exclude + [hit["rid"]]
		hit = space.intersect_ray(query)
	var part: InteractiveViewerPart = plasma if hit.is_empty() else hit["collider"]
	if part != null:
		part.activate()


func _input(event: InputEvent) -> void:
	# In _input, ahead of the walker: a click that only takes the mouse back must not count.
	var click := event as InputEventMouseButton
	if on_foot and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		describe_aim()


func _physics_process(_delta: float) -> void:
	if on_foot and walker.global_position.y < floor_height - FALLEN:
		_go_to(place)


func _go_to(wanted: MachineEvents.Place) -> void:
	place = wanted
	walker.global_position = _plan.places[place]["feet"]
	walker.velocity = Vector3.ZERO
	walker.face((_plan.places[place]["look"] as Vector3).normalized())
	# Arrives crouched; it stands up by itself where there is room.
	walker.crouch(true, FirstPersonWalker.CROUCH_SECONDS)
	walker.reset_physics_interpolation()


func _fade_in() -> void:
	if _fading != null:
		_fading.kill()
	_fade.color.a = 1.0
	_fading = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fading.tween_property(_fade, "color:a", 0.0, FADE_SECONDS)


func _build_solids() -> void:
	_solids = Node3D.new()
	add_child(_solids)
	var ground := BoxShape3D.new()
	ground.size = Vector3(ExhibitHall.FLOOR_RADIUS * 2.0, 1.0, ExhibitHall.FLOOR_RADIUS * 2.0)
	_body(ground, Transform3D(Basis.IDENTITY, Vector3.UP * (floor_height - 0.495)))
	for part in _disassembly.parts():
		if part.id == PLASMA:
			continue
		for mesh in part.mesh_instances():
			# The cutaway hides meshes; what is hidden does not block.
			if not mesh.visible:
				continue
			if not _shapes.has(mesh.mesh):
				_shapes[mesh.mesh] = mesh.mesh.create_trimesh_shape()
			_body(_shapes[mesh.mesh], mesh.global_transform)
	for box in plant_boxes:
		var block := BoxShape3D.new()
		block.size = box.size
		_body(block, Transform3D(Basis.IDENTITY, box.get_center()))
	for deck in _plan.decks:
		_build_deck(deck)
	for spec in _plan.lights:
		var light := OmniLight3D.new()
		light.position = spec["at"]
		light.light_color = spec["colour"]
		light.light_energy = spec["energy"]
		light.omni_range = spec["range"]
		light.light_specular = spec["specular"]
		_solids.add_child(light)


func _body(shape: Shape3D, at: Transform3D) -> void:
	var body := StaticBody3D.new()
	# Layer 1 as well, where the walker looks for what is underfoot.
	body.collision_layer = 1 | SOLID_LAYER
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.transform = at
	_solids.add_child(body)


func _solid_mesh(mesh: ArrayMesh, shown: bool = true, solid: bool = true) -> void:
	if shown:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = _deck_material
		_solids.add_child(instance)
	if solid:
		_body(mesh.create_trimesh_shape(), Transform3D.IDENTITY)


func _build_deck(deck: Dictionary) -> void:
	var top: float = deck["height"]
	_solid_mesh(SolidSweep.revolve(TokamakSection.rectangle(
			Vector2(deck["inner"], top - TokamakWalkPlan.DECK_THICKNESS), Vector2(deck["outer"], top)),
			0.0, TAU, 128))
	for side: Array in [[deck["inner"], deck["inner_rail"], 1.0], [deck["outer"], deck["outer_rail"], -1.0]]:
		var span: Array = side[1]
		if span.is_empty():
			continue
		var radius: float = side[0] + 0.03 * side[2]
		var from: float = span[0]
		var to: float = span[1]
		var segments := maxi(int((to - from) / TAU * 128), 8)
		for height: float in [RAIL_HEIGHT * 0.5, RAIL_HEIGHT]:
			_solid_mesh(SolidSweep.revolve(TokamakSection.rectangle(Vector2(radius - 0.02, top + height - 0.04),
					Vector2(radius + 0.02, top + height)), from, to, segments), true, false)
		# The wall that stops a walker is as high as the top rail that is seen.
		_solid_mesh(SolidSweep.revolve(TokamakSection.rectangle(Vector2(radius - 0.02, top),
				Vector2(radius + 0.02, top + RAIL_HEIGHT)), from, to, segments), false, true)
		var posts := maxi(int((to - from) * radius / 1.5), 2)
		var post := BoxMesh.new()
		post.size = Vector3(0.04, RAIL_HEIGHT, 0.04)
		for i in posts + 1:
			var instance := MeshInstance3D.new()
			instance.mesh = post
			instance.material_override = _deck_material
			instance.position = SolidSweep.at_angle(
					Vector2(radius, top + RAIL_HEIGHT * 0.5), lerpf(from, to, float(i) / posts))
			_solids.add_child(instance)


func _on_visit_asked(event: MachineEvents.VisitAsked) -> void:
	start(event.place)


func _on_visit_end_asked(_event: MachineEvents.VisitEndAsked) -> void:
	end()
