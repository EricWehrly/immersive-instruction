extends ExhibitHall
## Capture scene for the fission reactor and the design swaps, in the hall's own room. DESIGN_SHOT picks:
## fission_start, fission_apart, fission_core, or <from>_<to>_<steps done> / <from>_<to>_true.

var _camera: Camera3D


# The hall calls this from _ready, once its room is up.
func show_variant(_wanted: StringName) -> void:
	panel.hide()
	# A busy GPU would otherwise photograph a lowered shading rate.
	if resolution != null:
		resolution.queue_free()
	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW
	_camera.far = 2000.0
	add_child(_camera)
	_camera.make_current()
	var shot := OS.get_environment("DESIGN_SHOT")
	if shot.begins_with("fission_"):
		_show_fission(shot.get_slice("_", 1))
	else:
		_show_swap(StringName(shot.get_slice("_", 0)), StringName(shot.get_slice("_", 1)), shot.get_slice("_", 2))


func _process(_delta: float) -> void:
	pass


func _show_fission(state: String) -> void:
	var fission := FissionBuilder.build(FissionSpec.pwr())
	add_child(fission)
	var parts: Array[MachinePart] = []
	parts.assign(fission.get_children())
	disassembly.set_machine(parts, true)
	if state == "apart":
		disassembly.spread_asked = 1.0
		for i in 600:
			disassembly.step(1.0 / 60.0)
	if state == "core":
		# The core itself: what stands round it is left out.
		for part in parts:
			part.set_present(part.id in [&"fission.fuel", &"fission.control", &"fission.water", &"fission.vessel"])
		_floor.position.y = -8.0
		_aim(Vector3(0.0, 0.3, 0.0), 0.3, deg_to_rad(24.0), 13.0)
		return
	_frame_on(_boxes_of([fission], false), 0.4)


func _show_swap(from: StringName, to: StringName, done: String) -> void:
	var swap := DesignSwap.new()
	add_child(swap)
	swap.make(_built(from), _built(to), DesignDiff.between(from, to))
	swap.set_cutaway(true)
	var at_end := done == "true"
	swap.set_step(swap.steps().size() if at_end else int(done), true)
	if at_end:
		swap.settle_true_size()
		for i in 600:
			swap.advance(1.0 / 60.0)
	var machines: Array = swap.get_children()
	_frame_on(_boxes_of(machines, not at_end), START_YAW)
	# The floor goes under what is on show, not under the machine still to arrive.
	var lowest := _merged(_boxes_of(machines, false))
	_floor.position.y = lowest.position.y - maxf(lowest.size.y * 0.004, 0.02)
	print("shot %s to %s %s: scale %.3f, step text: %s" % [from, to, done, swap.shown_scale,
			swap.steps()[int(done) - 1].text if int(done) > 0 else ""])


func _built(design: StringName) -> Node3D:
	if design == DesignDiff.FISSION:
		return FissionBuilder.build(FissionSpec.pwr())
	return TokamakBuilder.build(TokamakSpec.for_variant(design))


func _boxes_of(machines: Array, hidden_too: bool) -> Array[AABB]:
	var out: Array[AABB] = []
	for machine: Node3D in machines:
		for part: MachinePart in machine.get_children():
			for instance in part.mesh_instances():
				if hidden_too or instance.is_visible_in_tree():
					out.append(instance.global_transform * instance.get_aabb())
	return out


func _frame_on(boxes: Array[AABB], yaw: float) -> void:
	_boxes = boxes
	var all := _merged(boxes)
	var height := all.get_center().y
	var window := get_viewport().get_visible_rect().size
	var pitch := deg_to_rad(START_PITCH_DEG)
	_floor.position.y = all.position.y - maxf(all.size.y * 0.004, 0.02)
	_aim(Vector3(0.0, height, 0.0), yaw, pitch, _distance_for(height, pitch, window.x / window.y))


func _aim(target: Vector3, yaw: float, pitch: float, distance: float) -> void:
	_camera.position = target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	_camera.look_at(target)
	_camera.near = maxf(distance * 0.01, 0.05)
	_key.directional_shadow_max_distance = distance * 2.0
	_rim.rotation = Vector3(deg_to_rad(-18.0), yaw + PI - 0.7, 0.0)
	_fill.rotation = Vector3(deg_to_rad(-10.0), yaw + 0.5, 0.0)
