extends Node
## Frame times of the exhibit, one EXHIBIT_PERF line per design and state while the camera orbits.
## Run: godot.sh --force-windowed res://tools/perf/exhibit_probe.tscn

const SECONDS := 5.0
const SETTLE_SECONDS := 2.0
const STATES: Array[String] = ["assembled", "start", "apart", "plant"]
## Picked: the blanket pulled out alone, which ghosts four parts.
const ITER_STATES: Array[String] = ["picked", "start_no_reflections", "no_workings", "work_magnets.toroidal",
		"work_magnets.solenoid", "work_magnets.poloidal", "work_blanket", "work_divertor"]

var _hall: ExhibitHall


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_hall)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
	await _run()
	get_tree().quit()


func _run() -> void:
	var environment := _hall.get_world_3d().environment
	for variant in DesignDiff.DESIGNS:
		if variant != _hall.design.id:
			EventBus.emit(MachineEvents.VariantAsked.new(variant))
			await _measure_arrival(str(variant), func() -> bool: return _hall.design.id == variant)
		for state in STATES + (ITER_STATES if variant == &"iter" else [] as Array[String]):
			EventBus.emit(MachineEvents.PutBackAsked.new())
			EventBus.emit(MachineEvents.CutawayAsked.new(1.0 if state == "assembled" else MachineDisassembly.CUT_FRONT))
			environment.ssr_enabled = state != "start_no_reflections"
			_hall.workings.visible = state != "no_workings"
			EventBus.emit(MachineEvents.PlantAsked.new(state == "plant"))
			if state.begins_with("work_"):
				_hall.workings.show_for([StringName("tokamak." + state.trim_prefix("work_"))])
			if state == "apart":
				EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
			elif state == "picked":
				for part in _hall.disassembly.parts():
					if part.id == &"tokamak.blanket":
						part.activate()
			await get_tree().create_timer(SETTLE_SECONDS).timeout
			while not _hall.disassembly.is_settled():
				await get_tree().process_frame
			await _measure(variant, state)
		if variant == &"iter":
			await _measure_on_foot()
			await _measure_change()


# The longest frames while a machine is built and as it comes on show, which takes a few frames.
func _measure_arrival(what: String, is_there: Callable) -> void:
	var start := Time.get_ticks_usec()
	var last := start
	var building := 0.0
	var arriving := 0.0
	var ready_after := 0.0
	var frames_after := 0
	while frames_after < 10:
		var was_there: bool = is_there.call()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if was_there or is_there.call():
			arriving = maxf(arriving, (now - last) / 1000.0)
			frames_after += 1
		else:
			building = maxf(building, (now - last) / 1000.0)
			ready_after = (now - start) / 1000.0
		last = now
	print("EXHIBIT_PERF: %s arrives | ready after %.0f ms | longest frame while building %.1f ms, as it arrives %.1f ms" % [
			what, ready_after, building, arriving])


# Standing in the chamber, turning on the spot.
func _measure_on_foot() -> void:
	EventBus.emit(MachineEvents.PutBackAsked.new())
	EventBus.emit(MachineEvents.CutawayAsked.new(MachineDisassembly.CUT_FRONT))
	EventBus.emit(MachineEvents.VisitAsked.new(MachineEvents.Place.CHAMBER))
	print("EXHIBIT_PERF: iter solids built in %.1f ms" % _hall.visit.solids_msec)
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await _measure(&"iter", "on_foot_chamber")
	EventBus.emit(MachineEvents.VisitEndAsked.new())


# ITER halfway to fission: both machines there, and the plant.
func _measure_change() -> void:
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.CHANGE))
	EventBus.emit(MachineEvents.SwapAsked.new(DesignDiff.FISSION))
	await _measure_arrival("fission beside iter", func() -> bool: return _hall.change.swap != null)
	EventBus.emit(MachineEvents.PlantAsked.new(true))
	for i in 5:
		EventBus.emit(MachineEvents.NextStepAsked.new())
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await _measure(&"iter", "halfway to fission")
	EventBus.emit(MachineEvents.PlantAsked.new(false))
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))


func _measure(variant: StringName, state: String) -> void:
	var viewport := get_viewport().get_viewport_rid()
	var rig := _hall.viewer.camera_rig
	var from := rig.yaw
	if _hall.resolution != null:
		_hall.resolution.stats = DynamicResolutionStats.new()
	var frames := PackedFloat32Array()
	var gpu := 0.0
	var draws := 0
	var primitives := 0
	await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < SECONDS * 1000000.0:
		rig.yaw = from + TAU * (last - start) / (SECONDS * 1000000.0)
		if _hall.visit.on_foot:
			_hall.visit.walker.face(Vector3.FORWARD.rotated(Vector3.UP, rig.yaw))
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives = maxi(primitives,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	rig.yaw = from
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for ms in frames:
		total += ms
	var resolution := "off"
	if _hall.resolution != null:
		resolution = "%s, levels %s" % [_hall.resolution.hud_line(),
				_hall.resolution.stats.summary()["frames_at_level"]]
	print("EXHIBIT_PERF: %s %s | frames %d | ms avg %.2f p95 %.2f p99 %.2f worst %.2f | gpu %.2f | draws %d | prims %d | %s" % [
			variant, state, frames.size(), total / frames.size(), sorted[int(sorted.size() * 0.95)],
			sorted[int(sorted.size() * 0.99)], sorted[-1], gpu / frames.size(), draws, primitives, resolution])
