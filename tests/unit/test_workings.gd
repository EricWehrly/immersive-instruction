extends GutTest

const WORKING_IDS: Array[StringName] = [&"tokamak.plasma", &"tokamak.magnets.toroidal",
		&"tokamak.magnets.solenoid", &"tokamak.magnets.poloidal", &"tokamak.blanket", &"tokamak.divertor"]

var _hall: ExhibitHall


func _scene() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_hall)
	await wait_process_frames(2)
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
	_settle()


func _part(id: StringName) -> MachinePart:
	for part in _hall.disassembly.parts():
		if part.id == id:
			return part
	return null


func _working(id: StringName) -> PartWorking:
	for working in _hall.workings.workings():
		if working.part_id == id:
			return working
	return null


func _drawn() -> Array[StringName]:
	var out: Array[StringName] = []
	for working in _hall.workings.workings():
		if working.strength > 0.0:
			out.append(working.part_id)
	return out


# Every move and fade to its end, without waiting for frames.
func _settle() -> void:
	for i in 200:
		_hall.disassembly.step(0.02)
		_hall.workings.step(0.02)


func _clock() -> MachineClock:
	var clock := MachineClock.new()
	add_child_autofree(clock)
	clock.set_process(false)
	return clock


func _run(clock: MachineClock, seconds: float) -> void:
	for i in roundi(seconds * 100.0):
		clock.step(0.01)


func test_the_shader_global_is_declared() -> void:
	assert_true(ProjectSettings.has_setting("shader_globals/machine_time"))
	var code: String = load("res://addons/immersive_instruction/exhibits/tokamak/shaders/plasma.gdshader").code
	assert_string_contains(code, "LOOP_SECONDS = %.1f" % MachineClock.LOOP_SECONDS)
	assert_false("TIME *" in code)


func test_pausing_eases_to_a_stop_and_running_resumes_there() -> void:
	var clock := _clock()
	_run(clock, 2.0)
	assert_almost_eq(clock.time, 2.0, 0.001)
	EventBus.emit(MachineEvents.RunAsked.new(false))
	var before := clock.time
	clock.step(0.01)
	assert_between(clock.time - before, 0.008, 0.0101, "no jump on pausing")
	assert_between(clock.rate, 0.9, 1.0, "eases out")
	_run(clock, 1.0)
	assert_eq(clock.rate, 0.0, "stopped within a second")
	var held := clock.time
	_run(clock, 5.0)
	assert_eq(clock.time, held)
	EventBus.emit(MachineEvents.RunAsked.new(true))
	clock.step(0.01)
	assert_between(clock.time - held, 0.0, 0.002, "picks up where it stopped, easing in")
	_run(clock, 1.0)
	assert_eq(clock.rate, 1.0)


func test_the_time_stays_small_and_every_rate_repeats_in_it() -> void:
	var clock := _clock()
	clock.time = MachineClock.LOOP_SECONDS - 0.005
	clock.step(0.01)
	assert_between(clock.time, 0.0, 0.01)
	for rate: float in [1.0 / 7.0, -0.033, 0.0001, 2.7]:
		var looped := MachineClock.looped(rate)
		var cycles := looped * MachineClock.LOOP_SECONDS
		assert_almost_eq(cycles, roundf(cycles), 0.0001)
		assert_eq(signf(looped), signf(rate))


func test_every_design_has_workings_that_fit_it() -> void:
	for variant in TokamakSpec.VARIANTS:
		var spec := TokamakSpec.for_variant(variant)
		var workings := TokamakWorkings.build(spec)
		var widest := spec.num("tf_outer_radius") + spec.num("tf_width")
		for ring: Vector4 in spec.rings():
			widest = maxf(widest, ring.x + ring.z * 1.5)
		var tallest := spec.num("tf_half_height") + spec.num("tf_width")
		for ring: Vector4 in spec.rings():
			tallest = maxf(tallest, absf(ring.y) + ring.w * 1.5)
		var limit := AABB(Vector3(-widest, -tallest, -widest), Vector3(widest, tallest, widest) * 2.0)
		var ids: Array[StringName] = []
		for working in workings:
			ids.append(working.part_id)
			assert_ne(working.caption, "")
			assert_gt(working.drawings().size(), 0, String(working.part_id))
			for drawing in working.drawings():
				var box := drawing.get_aabb()
				if drawing is MultiMeshInstance3D:
					box = (drawing as MultiMeshInstance3D).custom_aabb
					assert_gt((drawing as MultiMeshInstance3D).multimesh.instance_count, 0)
				assert_true(box.position.is_finite() and box.size.is_finite() and box.size.length() > 0.0)
				assert_true(limit.encloses(box), "%s %s %s inside the machine" % [variant, working.part_id, box])
			working.free()
		assert_eq(ids, WORKING_IDS, String(variant))


func test_neutrons_start_in_the_plasma_and_stop_at_the_blocks() -> void:
	for variant in TokamakSpec.VARIANTS:
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		var wall := section.wall_outline(section.blanket_inner())
		var random := RandomNumberGenerator.new()
		random.seed = 3
		var landed := 0
		for i in 60:
			var flight := TokamakWorkings.neutron_flight(section, wall, random)
			if flight.is_empty():
				continue
			landed += 1
			var from: Vector3 = flight["from"]
			var to: Vector3 = flight["to"]
			assert_true(Geometry2D.is_point_in_polygon(Vector2(Vector2(from.x, from.z).length(), from.y),
					section.plasma_outline()))
			var at := Vector2(Vector2(to.x, to.z).length(), to.y)
			var nearest := INF
			for k in wall.size():
				nearest = minf(nearest, at.distance_to(
						Geometry2D.get_closest_point_to_segment(at, wall[k], wall[(k + 1) % wall.size()])))
			assert_lt(nearest, section.spec.num("minor_radius") * 0.02, "ends on the wall")
		assert_gt(landed, 30, String(variant))


func test_the_divertor_stream_runs_outside_the_plasma_to_its_plates() -> void:
	for variant in TokamakSpec.VARIANTS:
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		var plasma := section.plasma_outline()
		for side: float in [1.0, -1.0]:
			var way := TokamakWorkings.scrape_path(section, side)
			assert_eq(way.size(), TokamakWorkings.SCRAPE_POINTS)
			assert_gt(way[0].y, 0.0)
			assert_almost_eq(way[way.size() - 1], TokamakWorkings.strike_point(section, side), Vector2.ONE * 0.001)
			assert_lt(way[way.size() - 1].y, -section.spec.num("elongation") * section.spec.num("minor_radius"))
			for point in way:
				assert_false(Geometry2D.is_point_in_polygon(point, plasma), "%s stays outside" % variant)


func test_the_plasma_is_drawn_working_until_a_part_is_chosen() -> void:
	await _scene()
	_settle()
	assert_eq(_drawn(), [&"tokamak.plasma"] as Array[StringName])
	assert_string_starts_with(_caption().text, "Drawing: charged particles")


func test_a_part_is_drawn_working_only_while_it_is_home() -> void:
	await _scene()
	var coils := _part(&"tokamak.magnets.toroidal")
	coils.activate()
	_settle()
	assert_eq(_drawn(), [] as Array[StringName], "pulled out")
	assert_false(_caption().visible)
	coils.activate()
	_settle()
	assert_eq(_drawn(), [&"tokamak.magnets.toroidal"] as Array[StringName])
	assert_eq(_caption().text, "Drawing: current runs round each coil.")


func test_building_draws_particles_only_once_a_magnet_holds_them() -> void:
	await _scene()
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.BUILD))
	_hall.workings.show_for([&"tokamak.plasma"] as Array[StringName])
	_settle()
	assert_eq(_drawn(), [] as Array[StringName], "the plasma alone")
	while _hall.assembly.waiting() != &"tokamak.magnets.toroidal":
		EventBus.emit(MachineEvents.NextStepAsked.new())
	EventBus.emit(MachineEvents.NextStepAsked.new())
	_settle()
	assert_eq(_drawn(), [&"tokamak.magnets.toroidal"] as Array[StringName], "the part just seated")
	_hall.workings.show_for([&"tokamak.plasma"] as Array[StringName])
	_settle()
	assert_eq(_drawn(), [&"tokamak.plasma"] as Array[StringName])


func test_the_space_bar_pauses_on_foot() -> void:
	await _scene()
	EventBus.emit(MachineEvents.VisitAsked.new(MachineEvents.Place.HALL))
	await wait_process_frames(2)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	_hall.get_viewport().push_input(space)
	assert_string_starts_with(_control().run_button.text, "Run")
	EventBus.emit(MachineEvents.VisitEndAsked.new())


func test_the_vessel_has_nothing_to_draw() -> void:
	await _scene()
	_hall.workings.show_for([&"tokamak.vessel"] as Array[StringName])
	_settle()
	assert_eq(_drawn(), [] as Array[StringName])


func test_what_is_cut_away_takes_its_drawing_with_it() -> void:
	await _scene()
	for id: StringName in [&"tokamak.magnets.toroidal", &"tokamak.magnets.poloidal", &"tokamak.blanket"]:
		var drawings := _working(id).drawings()
		var hidden := drawings.filter(func(drawing: Node3D) -> bool: return not drawing.visible)
		assert_eq(hidden.size(), 1, String(id))
		EventBus.emit(MachineEvents.CutawayAsked.new(1.0))
		assert_true(drawings.all(func(drawing: Node3D) -> bool: return drawing.visible), String(id))
		EventBus.emit(MachineEvents.CutawayAsked.new(MachineDisassembly.CUT_FRONT))


func test_the_button_and_the_space_bar_pause_and_run() -> void:
	await _scene()
	var control := _control()
	var asked: Array[bool] = []
	var listen := func(event: MachineEvents.RunAsked) -> void: asked.append(event.running)
	EventBus.subscribe(MachineEvents.RunAsked, listen)
	control.run_button.pressed.emit()
	assert_string_starts_with(control.run_button.text, "Run")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	_hall.get_viewport().push_input(space)
	assert_string_starts_with(control.run_button.text, "Pause")
	var field := LineEdit.new()
	_hall.panel.add_child(field)
	field.grab_focus()
	_hall.get_viewport().push_input(space.duplicate())
	assert_eq(asked, [false, true] as Array[bool], "typing a space is only typing")
	EventBus.unsubscribe(MachineEvents.RunAsked, listen)


func _control() -> MachineRunControl:
	return _hall.panel.find_children("*", "VBoxContainer", true, false).filter(
			func(node: Node) -> bool: return node is MachineRunControl)[0]


func _caption() -> Label:
	return _control().caption_label
