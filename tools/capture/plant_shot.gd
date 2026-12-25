extends RefCounted
## Pre-capture hook for screenshot.sh on scenes/main.tscn: stands the power plant and the socket in the
## hall and picks the view named by PLANT_SHOT.

const SETTLE_MSEC := 4000

var _started := -1
var _camera: Camera3D
var _plant: PowerPlant
var _outlet: DemoOutlet


func setup(scene: Node) -> Variant:
	var hall := scene as ExhibitHall
	var shot := OS.get_environment("PLANT_SHOT")
	if _started < 0:
		_started = Time.get_ticks_msec()
		_arrange(hall, shot)
		return false
	if Time.get_ticks_msec() - _started < SETTLE_MSEC or not hall.disassembly.is_settled():
		return false
	if _camera == null:
		_add_plant(hall, shot)
		_started = Time.get_ticks_msec()
		return false
	return _camera


func _arrange(hall: ExhibitHall, shot: String) -> void:
	# A busy GPU would otherwise photograph a lowered shading rate.
	if hall.resolution != null:
		hall.resolution.queue_free()
	hall.panel.visible = false
	if shot.begins_with("sparc"):
		EventBus.emit(MachineEvents.VariantAsked.new(&"sparc"))
	EventBus.emit(MachineEvents.ModeAsked.new(false))
	EventBus.emit(MachineEvents.PutBackAsked.new())
	EventBus.emit(MachineEvents.CutawayAsked.new(true))


func _add_plant(hall: ExhibitHall, shot: String) -> void:
	var boxes := hall.disassembly.boxes()
	var bounds := boxes[0]
	for box in boxes:
		bounds = bounds.merge(box)
	var radius := maxf(bounds.size.x, bounds.size.z) * 0.5
	var floor_height := bounds.position.y - maxf(bounds.size.y * 0.004, 0.02)
	var variant := &"sparc" if shot.begins_with("sparc") else &"iter"
	var wall := PowerPlantBuilder.tokamak_wall_radius(TokamakSpec.for_variant(variant))
	_plant = PowerPlantBuilder.build(PowerPlantSpec.new(), radius, floor_height, null, wall)
	hall.add_child(_plant)
	_outlet = DemoOutlet.new()
	_outlet.position = _plant.outlet_position
	hall.add_child(_outlet)
	var source := &"sparc" if shot.begins_with("sparc") else (&"aa" if shot.contains("aa") else &"iter")
	_outlet.monitor.show_source(EnergySource.by_id(source))
	_outlet.monitor.advance(20.0 if source == &"aa" else 3.0)

	_camera = Camera3D.new()
	_camera.fov = ExhibitHall.FIELD_OF_VIEW
	_camera.far = 2000.0
	_camera.near = 0.05
	hall.add_child(_camera)
	var screen := _outlet.monitor.screen_point()
	match shot:
		"monitor_aa", "monitor_iter":
			_look_from(screen + Vector3(0.0, 0.08, 1.05), screen)
		"socket":
			var low := _outlet.global_position + Vector3(-0.25, 0.9, 0.0)
			_look_from(low + Vector3(-0.45, 0.25, 0.95), low)
		"plant_high", "sparc_high":
			var middle := Vector3(0.0, floor_height, -radius)
			_orbit(hall, middle, radius * 4.0 + 55.0, 0.55, deg_to_rad(38.0))
		"plant_eye":
			_look_from(Vector3(radius * 1.7, floor_height + 1.7, radius + 16.0),
					Vector3(-radius * 0.3, floor_height + 7.0, -radius - 8.0))
		_:
			var wanted := shot.trim_prefix("station_")
			for station in PowerTrace.stations(_plant, _outlet, hall.machine):
				if String(station.id).get_slice(".", 1) == wanted:
					_orbit(hall, station.focus, station.distance, station.yaw, station.pitch)


func _orbit(hall: ExhibitHall, focus: Vector3, distance: float, yaw: float, pitch: float) -> void:
	# The hall's rim and fill lights follow the rig's yaw.
	hall.viewer.camera_rig.yaw = yaw
	hall.viewer.camera_rig.pitch = pitch
	var station := PowerTraceStation.new()
	station.focus = focus
	station.distance = distance
	station.yaw = yaw
	station.pitch = pitch
	_look_from(station.camera_position(), focus)


func _look_from(from: Vector3, at: Vector3) -> void:
	_camera.position = from
	_camera.look_at(at)
