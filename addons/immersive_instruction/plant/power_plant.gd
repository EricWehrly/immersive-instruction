class_name PowerPlant
extends Node3D
## A built power plant: what turns, where the energy flows, and the space each thing takes. It stands
## at the origin on the machine's axis, behind the machine (-Z). PowerPlantBuilder makes it.

## Turbine and generator rotors, on one axis: turn it with `shaft.rotate_x`.
var shaft: Node3D
## The streams of steam, where the plant is cut open.
var steam: Array[SteamPuffs] = []
## `cable`, `steam`, `coolant_out` and `coolant_back`, each a line of points in the direction energy
## moves (`coolant_back` is the water returning).
var flow_paths: Dictionary[StringName, PackedVector3Array] = {}
## Where the DemoOutlet the cable ends at is to stand.
var outlet_position: Vector3
## The coolant pipes', which each machine sets.
var coolant_radius: float
var machine_radius: float
var floor_height: float
## Id -> the boxes its thing fills, in this node's space: the click shapes, and what a camera must
## see past.
var boxes: Dictionary[StringName, Array] = {}
var wall_boxes: Array[AABB] = []


# Not while building: that happens on a worker thread, where each physics shape waits for a physics tick.
func _ready() -> void:
	for id in boxes:
		for box: AABB in boxes[id]:
			var shape := BoxShape3D.new()
			shape.size = box.size
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position = box.get_center()
			part(id).add_child(collider)


func part(id: StringName) -> InteractiveViewerPart:
	return get_node_or_null(String(id).replace(".", "_")) as InteractiveViewerPart


## Everything a visitor cannot walk through, walls included.
func solid_boxes() -> Array[AABB]:
	var out := wall_boxes.duplicate()
	for id in boxes:
		out.append_array(boxes[id])
	return out


## The box round everything one id covers.
func bounds_of(id: StringName) -> AABB:
	var out: AABB = boxes[id][0]
	for box: AABB in boxes[id]:
		out = out.merge(box)
	return out
