extends RefCounted
## Pre-capture hook for screenshot.sh: EXHIBIT_SHOT picks the state of the main scene to photograph.

const SETTLE_MSEC := 3000

var _started := -1


func setup(scene: Node) -> Variant:
	var hall := scene as ExhibitHall
	var shot := OS.get_environment("EXHIBIT_SHOT")
	if _started < 0:
		_started = Time.get_ticks_msec()
		_arrange(hall, shot)
	if Time.get_ticks_msec() - _started < SETTLE_MSEC or not hall.disassembly.is_settled():
		return false
	if shot == "iter_close":
		return _close_up(hall)
	return true


func _arrange(hall: ExhibitHall, shot: String) -> void:
	# A busy GPU would otherwise photograph a lowered shading rate.
	if hall.resolution != null:
		hall.resolution.queue_free()
	var variant := StringName(shot.get_slice("_", 0))
	if variant != hall.variant:
		EventBus.emit(MachineEvents.VariantAsked.new(variant))
	# <design>_figure is the opening view; <design>_walk_<place> stands there.
	if shot.get_slice("_", 1) == "figure":
		return
	if shot.get_slice("_", 1) == "walk":
		var place: String = shot.get_slice("_", 2).to_upper()
		EventBus.emit(MachineEvents.VisitAsked.new(MachineEvents.Place[place]))
		return
	if shot.get_slice("_", 1) == "build":
		for i in int(shot.get_slice("_", 2)) - 1:
			EventBus.emit(MachineEvents.NextStepAsked.new())
		return
	EventBus.emit(MachineEvents.ModeAsked.new(false))
	match shot.get_slice("_", 1):
		"apart":
			EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
		"mid":
			EventBus.emit(MachineEvents.SpreadAsked.new(0.5))
		"assembled":
			EventBus.emit(MachineEvents.PutBackAsked.new())
		"selected", "blanket":
			var id := &"tokamak.blanket" if shot.ends_with("blanket") else &"tokamak.vessel"
			for part in hall.disassembly.parts():
				if part.id == id:
					part.activate()


func _close_up(hall: ExhibitHall) -> Camera3D:
	var camera := Camera3D.new()
	hall.add_child(camera)
	camera.fov = 40.0
	camera.position = Vector3(-1.0, 3.0, 19.0)
	camera.look_at(Vector3(4.2, -0.8, 3.0))
	camera.h_offset = 1.4
	return camera
