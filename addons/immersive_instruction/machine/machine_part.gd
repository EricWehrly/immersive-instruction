class_name MachinePart
extends InteractiveViewerPart
## One part of a machine, or one piece of a part: its meshes, its clickable shapes and how far it moves
## when taken out. A part with MachinePart children is a group and its pieces do the moving; a piece
## carries its part's id, so a click anywhere on a part reports that id.

## How clear a fully ghosted part is, 0..1.
const GHOST_CLEAR := 0.88

## Displacement from home when fully out.
var travel := Vector3.ZERO
## The parts this one goes through on its way out, while they are still home.
var passes_through: Array[StringName] = []
## False while the part is not part of the machine yet: unseen, unclickable and out of the framing.
var present := true

var _ghost := 0.0
## How solid the cut-away meshes are drawn, 0 (gone) to 1 (whole).
var _front := 1.0
var _cut_meshes: Array[MeshInstance3D] = []
var _cut_shapes: Array[CollisionShape3D] = []
var _hulls: Array[PackedVector3Array] = []
var _cut_hulls: Array[PackedVector3Array] = []


static func make(part_id: StringName, node_name: String = "", moves: Vector3 = Vector3.ZERO) -> MachinePart:
	var part := MachinePart.new()
	part.id = part_id
	# A node name cannot hold the id's dots.
	part.name = node_name if node_name != "" else String(part_id).replace(".", "_")
	part.travel = moves
	part.monitoring = false
	part.collision_mask = 0
	return part


func add_piece(node_name: String, moves: Vector3) -> MachinePart:
	var piece := MachinePart.make(id, node_name, moves)
	add_child(piece)
	return piece


func pieces() -> Array[MachinePart]:
	var out: Array[MachinePart] = []
	for child in get_children():
		if child is MachinePart:
			out.append(child)
	return out


## `cut` marks what a cutaway view leaves out.
func add_mesh(mesh: Mesh, material: Material, angle: float = 0.0, cut: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.rotation.y = angle
	add_child(instance)
	if cut:
		_cut_meshes.append(instance)
	return instance


## A clickable block. Its shape is made once the part is in the scene: parts are built on a worker thread, and
## there each physics shape would wait for the main thread's next physics tick.
func add_hull(points: PackedVector3Array, cut: bool = false) -> void:
	(_cut_hulls if cut else _hulls).append(points)


func _ready() -> void:
	for points in _hulls:
		_add_shape(points)
	for points in _cut_hulls:
		_cut_shapes.append(_add_shape(points))
	_hulls.clear()
	_cut_hulls.clear()


func _add_shape(points: PackedVector3Array) -> CollisionShape3D:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	return collider


func mesh_instances() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node in find_children("*", "MeshInstance3D", true, false):
		out.append(node)
	return out


## Whether it goes anywhere when taken out: the plasma does not.
func can_move() -> bool:
	return travel != Vector3.ZERO or pieces().any(func(piece: MachinePart) -> bool: return piece.can_move())


## One box for each set of pieces that rises or falls together, where they are now, cut-away meshes
## included.
func boxes() -> Array[AABB]:
	var by_rise: Dictionary[float, AABB] = {}
	for mesh in mesh_instances():
		var rise: float = (mesh.get_parent() as MachinePart).travel.y
		var box := mesh.global_transform * mesh.get_aabb()
		by_rise[rise] = by_rise[rise].merge(box) if by_rise.has(rise) else box
	return by_rise.values()


## How far a box reaches from the machine's axis.
static func reach_of(box: AABB) -> float:
	return maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))


func set_progress(progress: float) -> void:
	var parts := pieces()
	if parts.is_empty():
		position = travel * progress
	for piece in parts:
		piece.set_progress(progress)


## 0 solid, 1 a faint outline that casts no shadow. A ghost lets clicks through to what stands inside it.
func set_ghost(amount: float) -> void:
	if amount == _ghost:
		return
	_ghost = amount
	_update_look()
	for piece in pieces():
		piece.set_ghost(amount)
	_update_collision()


func set_present(on: bool) -> void:
	present = on
	visible = on
	_update_collision()


func _update_collision() -> void:
	collision_layer = 1 if present and _ghost == 0.0 else 0
	for piece in pieces():
		piece.collision_layer = collision_layer


## How solid what a cutaway view leaves out is drawn, 0 to 1. Below 1 it can be neither clicked nor walked
## into.
func set_cutaway(front: float) -> void:
	_front = front
	_update_look()
	for shape in _cut_shapes:
		shape.disabled = front < 1.0
	for piece in pieces():
		piece.set_cutaway(front)


## Whether a cutaway view leaves out `mesh`, one of this node's own.
func cuts(mesh: MeshInstance3D) -> bool:
	return mesh in _cut_meshes


## Whether `mesh`, one of this node's own, is cut away at the moment.
func is_cut_away(mesh: MeshInstance3D) -> bool:
	return _front < 1.0 and cuts(mesh)


# Its own meshes only: each piece does its own.
func _update_look() -> void:
	for child in get_children():
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		var cut := mesh in _cut_meshes
		var solid := (1.0 - _ghost * GHOST_CLEAR) * (_front if cut else 1.0)
		mesh.transparency = 1.0 - solid
		# The Compatibility renderer ignores `transparency`, so there a mostly clear mesh is left undrawn.
		mesh.visible = solid > (0.5 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.0)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _ghost > 0.5 or is_cut_away(mesh) \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func set_highlight(overlay: Material) -> void:
	for mesh in mesh_instances():
		mesh.material_overlay = overlay
