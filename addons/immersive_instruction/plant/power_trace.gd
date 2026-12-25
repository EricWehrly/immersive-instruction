class_name PowerTrace
extends RefCounted
## The seven stops that follow the power backwards, from the socket to the plasma, for a camera with a
## 40 degree field of view. The last two look into the machine through its cutaway, which has to be on.

const BLANKET := &"tokamak.blanket"
const PLASMA := &"tokamak.plasma"
## Turns the camera into the cutaway, facing the cut face on its -X side.
const CUT_FACE_YAW := 0.45
const CUT_FACE_ANGLE := -PI / 3.0


## In order. `plant`, `outlet` and `machine_root` must be in the tree.
static func stations(plant: PowerPlant, outlet: DemoOutlet, machine_root: Node3D) -> Array[PowerTraceStation]:
	var turbine := plant.bounds_of(PowerPlantBuilder.TURBINE).get_center()
	var generator := plant.bounds_of(PowerPlantBuilder.GENERATOR).get_center()
	var cut_generator: AABB = plant.boxes[PowerPlantBuilder.STEAM][0]
	var loop: AABB = plant.boxes[PowerPlantBuilder.COOLANT][0].merge(plant.boxes[PowerPlantBuilder.COOLANT][1])
	var out: Array[PowerTraceStation] = [
		_station(DemoOutlet.ID, outlet.monitor.screen_point(), 2.5, 0.0, 8.0),
		_station(PowerPlantBuilder.GENERATOR, plant.to_global(generator), 19.0, PI, 32.0),
		_station(PowerPlantBuilder.TURBINE, plant.to_global(turbine), 28.0, PI, 30.0),
		_station(PowerPlantBuilder.STEAM, plant.to_global(cut_generator.get_center()), 38.0,
				PowerPlantBuilder.CUT_YAW, 14.0),
		_station(PowerPlantBuilder.COOLANT, plant.to_global(loop.get_center()), 28.0, -PI * 0.5 + 0.4, 36.0),
	]
	out.append(_inside(BLANKET, machine_root, 0.8))
	out.append(_inside(PLASMA, machine_root, 0.72))
	return out


## The part's cross-section where the cutaway slices it, `reach` of the way out to its rim.
static func _inside(id: StringName, machine_root: Node3D, reach: float) -> PowerTraceStation:
	var bounds := AABB()
	for node in machine_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var owner_part := mesh.get_parent() as MachinePart
		if owner_part == null or owner_part.id != id:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	if bounds.size == Vector3.ZERO:
		push_error("PowerTrace: no meshes of %s under %s" % [id, machine_root.name])
		return _station(id, machine_root.global_position, 20.0, CUT_FACE_YAW, 10.0)
	var rim := maxf(bounds.size.x, bounds.size.z) * 0.5
	var focus := Vector3(machine_root.global_position.x, bounds.get_center().y, machine_root.global_position.z) \
			+ SolidSweep.at_angle(Vector2(rim * reach, 0.0), CUT_FACE_ANGLE)
	return _station(id, focus, bounds.size.y * 2.6, CUT_FACE_YAW, 10.0)


static func _station(id: StringName, focus: Vector3, distance: float, yaw: float, pitch_deg: float) -> PowerTraceStation:
	var station := PowerTraceStation.new()
	station.id = id
	station.focus = focus
	station.distance = distance
	station.yaw = yaw
	station.pitch = deg_to_rad(pitch_deg)
	return station
