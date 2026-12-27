class_name MachinePointer
extends Node3D
## What the visitor is pointing at: the part under the mouse, or under the middle of the view when the
## mouse is taken for looking round. Only raises MachineEvents.PointedAt, when it changes.

const REACH := 200.0

var _pointed := &""


## The part a ray meets first, null for none. The plasma only when nothing is behind it. Any ray will do:
## the eye's, the mouse's, or a hand controller's.
static func part_along(world: World3D, from: Vector3, direction: Vector3) -> InteractiveViewerPart:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * REACH, 1)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var space := world.direct_space_state
	var plasma: InteractiveViewerPart
	var hit := space.intersect_ray(query)
	while not hit.is_empty() and (hit["collider"] as InteractiveViewerPart).id == MachineVisit.PLASMA:
		plasma = hit["collider"]
		query.exclude = query.exclude + [hit["rid"]]
		hit = space.intersect_ray(query)
	return plasma if hit.is_empty() else hit["collider"]


func _physics_process(_delta: float) -> void:
	var view := get_viewport()
	var camera := view.get_camera_3d()
	var looking := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Over the panel the mouse points at the panel.
	var id := &""
	if camera != null and (looking or view.gui_get_hovered_control() == null):
		var at := view.get_visible_rect().size * 0.5 if looking else view.get_mouse_position()
		var part := part_along(get_world_3d(), camera.project_ray_origin(at), camera.project_ray_normal(at))
		id = part.id if part != null else &""
	if id != _pointed:
		_pointed = id
		EventBus.emit(MachineEvents.PointedAt.new(id))
