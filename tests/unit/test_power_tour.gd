extends GutTest

const MODE := MachineEvents.Mode
const STOPS: Array[StringName] = [&"power.outlet", &"power.generator", &"power.turbine", &"power.steam",
		&"power.coolant", &"tokamak.blanket", &"tokamak.plasma"]

var _hall: ExhibitHall


func before_each() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_hall)
	await wait_process_frames(2)


func after_each() -> void:
	EventBus.emit(MachineEvents.RunAsked.new(true))


func _block() -> PowerTraceBlock:
	return _hall.panel.trace_block


func _mode(mode: MachineEvents.Mode) -> void:
	(_hall.panel.mode_buttons[mode] as Button).pressed.emit()


func _show(variant: StringName) -> void:
	if _hall.design.id != variant:
		EventBus.emit(MachineEvents.VariantAsked.new(variant))
		await wait_process_frames(2)


func _arrive() -> void:
	for i in 100:
		_hall.frame(0.1)
		if not _hall.tour.is_moving():
			# The rig places the camera in its own next frame.
			await wait_process_frames(2)
			return
	fail_test("never arrived")


func _camera() -> Vector3:
	return _hall.viewer.camera_rig.global_position


func test_the_exhibit_opens_at_the_socket() -> void:
	assert_eq(_hall.assembly.mode, MODE.TRACE)
	assert_eq(_hall.tour.index, 0)
	assert_true(_hall.plant.is_visible_in_tree())
	assert_true(_block().visible)
	assert_true(_block().back_button.disabled)
	assert_string_contains(_block().progress_label.text, "Stop 1 of 7")
	assert_eq(_block().question_label.text, KnowledgeEntry.load_entry(STOPS[0]).need)
	assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(STOPS[0]).title)
	for control: Control in [_hall.panel.spread_slider, _hall.panel.numbers, _hall.panel.cutaway_check,
			_hall.panel.step_button]:
		assert_false(control.is_visible_in_tree(), control.name)


func test_one_button_goes_from_the_socket_to_the_heart_and_on_to_building() -> void:
	for variant in DesignDiff.DESIGNS:
		await _show(variant)
		var wanted := STOPS.slice(0, -2) + [_hall.design.catcher, _hall.design.heart]
		_mode(MODE.TRACE)
		await wait_process_frames(2)
		for i in STOPS.size():
			var stop := _hall.tour.stops[i]
			assert_eq(_hall.tour.index, i, variant)
			assert_eq(stop.id, wanted[i])
			assert_lt(_camera().distance_to(stop.camera_position()), 0.05, "%s %s" % [variant, stop.id])
			assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(stop.id).title)
			assert_ne(_block().question_label.text, "", stop.id)
			assert_eq(_block().imagined_label.visible, i < 5 and variant != DesignDiff.FISSION,
					"%s: %s said to be added" % [variant, stop.id])
			if i < STOPS.size() - 1:
				_block().next_button.pressed.emit()
				await _arrive()
		for i in STOPS.size() - 1:
			_block().back_button.pressed.emit()
			await _arrive()
		assert_eq(_hall.tour.index, 0)
		for i in STOPS.size() - 1:
			_block().next_button.pressed.emit()
			await _arrive()
		_block().next_button.pressed.emit()
		assert_eq(_hall.assembly.mode, MODE.BUILD, "the last button builds")
		_hall.tour.index = 0


func test_only_what_the_stop_is_about_is_drawn_running() -> void:
	for i in STOPS.size():
		await wait_process_frames(90)
		var drawn: Array[StringName] = []
		for working in _hall.workings.workings():
			if working.visible and working.part_id not in drawn:
				drawn.append(working.part_id)
		assert_has(drawn, STOPS[i], "%s runs" % STOPS[i])
		for id in STOPS:
			if id != STOPS[i] and id != &"tokamak.plasma":
				assert_does_not_have(drawn, id, "at %s" % STOPS[i])
		_block().next_button.pressed.emit()
		await _arrive()


func test_no_current_is_drawn_into_a_dead_socket() -> void:
	for variant in DesignDiff.DESIGNS:
		await _show(variant)
		var fed := _hall.workings.workings().any(
				func(working: PartWorking) -> bool: return working.part_id == DemoOutlet.ID)
		assert_eq(fed, _hall.plant.outlet.monitor.source.joules > 0.0, variant)


# Outside the machine, over the floor and not inside anything the plant is made of.
func test_the_camera_never_goes_through_anything_on_the_way() -> void:
	for variant in DesignDiff.DESIGNS:
		await _show(variant)
		var whole := AABB()
		for box in _hall.disassembly.boxes():
			whole = box if whole.size == Vector3.ZERO else whole.merge(box)
		var radius := whole.size.x * 0.5
		var stops := _hall.tour.stops
		for i in stops.size() - 1:
			var hits: Array[String] = []
			for sample in 101:
				var at := PowerTour.between(stops[i], stops[i + 1], sample / 100.0).camera_position()
				# The wedge cut out of a machine is open air.
				if Vector2(at.x, at.z).length() < radius and at.y < whole.end.y \
						and not TokamakBuilder.is_cut(atan2(at.x, at.z)):
					hits.append("machine at %d%%" % sample)
				if at.y < _hall.visit.floor_height + 0.2:
					hits.append("floor at %d%%" % sample)
				for box in _hall.plant.plant.solid_boxes():
					if box.grow(0.2).has_point(at):
						hits.append("plant at %d%% to %s %s" % [sample, stops[i + 1].id, box])
			assert_eq(hits, [] as Array[String], "%s %s to %s" % [variant, stops[i].id, stops[i + 1].id])


func test_pausing_stops_shaft_monitor_and_sound_but_not_the_visitor() -> void:
	_block().next_button.pressed.emit()
	await _arrive()
	await wait_process_frames(90)
	var sounds := _sounds()
	assert_eq(sounds.playing(), [&"generator.run"] as Array[StringName])
	EventBus.emit(MachineEvents.RunAsked.new(false))
	assert_eq(sounds.playing(), [] as Array[StringName])
	# The clock eases to a stand.
	await wait_process_frames(120)
	var shaft := _hall.plant.plant.shaft.rotation.x
	var count := _hall.plant.outlet.monitor.count_joules
	assert_gt(count, 0.0)
	await wait_process_frames(30)
	assert_eq(_hall.plant.plant.shaft.rotation.x, shaft)
	assert_eq(_hall.plant.outlet.monitor.count_joules, count)
	assert_eq(sounds.playing(), [] as Array[StringName])
	_block().next_button.pressed.emit()
	await _arrive()
	assert_eq(_hall.tour.index, 2, "the tour goes on while the machine stands still")
	EventBus.emit(MachineEvents.RunAsked.new(true))
	await wait_process_frames(90)
	assert_ne(_hall.plant.plant.shaft.rotation.x, shaft)
	assert_gt(_hall.plant.outlet.monitor.count_joules, count)
	assert_eq(sounds.playing(), [&"turbine.run"] as Array[StringName])


func _sounds() -> MachineSounds:
	for child in _hall.get_children():
		if child is MachineSounds:
			return child
	return null


func test_the_monitor_shows_the_source_picked() -> void:
	var monitor := _hall.plant.outlet.monitor
	assert_eq(monitor.source.id, &"iter")
	for source in EnergySource.all():
		(_block().source_buttons[source.id] as Button).pressed.emit()
		assert_eq(monitor.source.id, source.id)
		assert_eq(monitor.count_joules, 0.0)
		for id: StringName in _block().source_buttons:
			assert_eq((_block().source_buttons[id] as Button).button_pressed, id == source.id, id)
	await _show(&"sparc")
	assert_eq(_hall.plant.outlet.monitor.source.id, &"sparc")


func test_leaving_the_trace_gives_back_the_view_of_the_machine() -> void:
	_mode(MODE.TAKE_APART)
	await wait_process_frames(4)
	var rig := _hall.viewer.camera_rig
	rig.yaw = 1.1
	rig.pitch = 0.5
	EventBus.emit(MachineEvents.CutawayAsked.new(true))
	await wait_process_frames(90)
	var distance := rig.follow_distance
	var height := rig.orbit_height
	_mode(MODE.TRACE)
	_hall.tour._go(3)
	await _arrive()
	_mode(MODE.TAKE_APART)
	await wait_process_frames(90)
	assert_almost_eq(rig.yaw, 1.1, 0.001)
	assert_almost_eq(rig.pitch, 0.5, 0.001)
	assert_almost_eq(rig.follow_distance, distance, 0.01)
	assert_almost_eq(rig.orbit_height, height, 0.01)
	assert_true(_hall.disassembly.cutaway)
	_mode(MODE.TRACE)
	assert_eq(_hall.tour.index, 3, "the trace is where it was left")


func test_the_machine_stands_alone_unless_the_plant_is_switched_on() -> void:
	for mode: MachineEvents.Mode in [MODE.BUILD, MODE.TAKE_APART]:
		_mode(mode)
		await wait_process_frames(120)
		var rig := _hall.viewer.camera_rig
		assert_false(_hall.plant.is_visible_in_tree())
		assert_false(_hall.panel.plant_check.button_pressed)
		var before := [rig.follow_distance, rig.orbit_height, rig.yaw, rig.pitch, _hall._floor.position.y]
		_hall.panel.plant_check.button_pressed = true
		await wait_process_frames(30)
		assert_true(_hall.plant.is_visible_in_tree())
		var after := [rig.follow_distance, rig.orbit_height, rig.yaw, rig.pitch, _hall._floor.position.y]
		for i in before.size():
			assert_almost_eq(after[i], before[i], 0.01)
		_hall.panel.plant_check.button_pressed = false
		await wait_process_frames(2)
		assert_false(_hall.plant.is_visible_in_tree())


func test_a_whole_machine_opens_for_the_inside_stops_only() -> void:
	_mode(MODE.TAKE_APART)
	EventBus.emit(MachineEvents.CutawayAsked.new(false))
	_mode(MODE.TRACE)
	for i in STOPS.size():
		assert_eq(_hall.disassembly.cutaway, i >= 5, STOPS[i])
		_block().next_button.pressed.emit()
	assert_eq(_hall.assembly.mode, MODE.BUILD)
	_mode(MODE.TAKE_APART)
	assert_false(_hall.disassembly.cutaway)


func test_a_click_on_the_plant_tells_about_it() -> void:
	_mode(MODE.TAKE_APART)
	EventBus.emit(MachineEvents.PlantAsked.new(true))
	_hall.plant.plant.part(&"power.turbine").activate()
	assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(&"power.turbine").title)
	_mode(MODE.TRACE)
	_hall.plant.plant.part(&"power.steam").activate()
	await _arrive()
	assert_eq(_hall.tour.stops[_hall.tour.index].id, &"power.steam", "while tracing it goes there")


func test_walking_from_the_trace_comes_back_to_the_same_stop() -> void:
	_block().next_button.pressed.emit()
	await _arrive()
	EventBus.emit(MachineEvents.VisitAsked.new(MachineEvents.Place.HALL))
	await wait_process_frames(60)
	assert_true(_hall.visit.on_foot)
	assert_true(_hall.plant.is_visible_in_tree())
	EventBus.emit(MachineEvents.VisitEndAsked.new())
	await wait_process_frames(2)
	assert_eq(_hall.assembly.mode, MODE.TRACE)
	assert_eq(_hall.tour.index, 1)
	assert_lt(_camera().distance_to(_hall.tour.stops[1].camera_position()), 0.05)


func test_parts_sound_as_they_leave_and_come_home() -> void:
	_mode(MODE.TAKE_APART)
	var played: Array[StringName] = []
	var listen := func(event: SfxCuePlayed) -> void: played.append(event.key)
	EventBus.subscribe(SfxCuePlayed, listen)
	_hall.disassembly.set_out(&"tokamak.divertor", true)
	await wait_process_frames(5)
	assert_has(played, &"machine.part.out")
	assert_does_not_have(played, &"machine.part.seat")
	_hall.disassembly.set_out(&"tokamak.divertor", false)
	for i in 600:
		_hall.disassembly.step(1.0 / 60.0)
	assert_eq(played.count(&"machine.part.seat"), 1)
	EventBus.unsubscribe(SfxCuePlayed, listen)
