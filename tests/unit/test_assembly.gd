extends GutTest

const TOROIDAL := &"tokamak.magnets.toroidal"
const SOLENOID := &"tokamak.magnets.solenoid"

var _hall: ExhibitHall


func before_each() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_hall)
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.BUILD))
	await wait_process_frames(2)
	_settle()


func _part(id: StringName) -> MachinePart:
	for part in _hall.disassembly.parts():
		if part.id == id:
			return part
	return null


func _settle() -> void:
	for i in 2000:
		_hall.disassembly.step(1.0 / 60.0)
		if _hall.disassembly.is_settled():
			return
	fail_test("never settled")


func _present() -> Array[StringName]:
	var out: Array[StringName] = []
	for part in _hall.disassembly.parts():
		if part.present:
			out.append(part.id)
	return out


func _next(times: int = 1) -> void:
	for i in times:
		_hall.panel.carousel.choose(_hall.assembly.step)
	_settle()


func _mode(mode: MachineEvents.Mode) -> void:
	(_hall.panel.mode_buttons[mode] as Button).pressed.emit()
	_settle()


func _design(variant: StringName) -> void:
	_hall.show_variant(variant)
	await wait_process_frames(2)


func test_building_starts_with_the_plasma_and_the_first_coils_waiting() -> void:
	assert_true(_hall.assembly.building)
	assert_eq(_present(), [TOROIDAL, &"tokamak.plasma"] as Array[StringName])
	assert_eq(_hall.assembly.waiting(), TOROIDAL)
	assert_eq(_hall.disassembly.progress_of(TOROIDAL), 1.0)
	assert_eq(_hall.panel.progress_label.text, "1 of 8 parts in")
	assert_string_contains(_hall.panel.need_label.text, KnowledgeEntry.load_entry(TOROIDAL).need)
	assert_string_contains(_hall.panel.need_label.text, KnowledgeEntry.load_entry(&"tokamak.plasma").need)
	assert_eq(_hall.panel.carousel.front, 0)
	assert_eq(_hall.panel.carousel.cards.size(), 8)
	assert_false(_hall.panel.spread_slider.visible)


func _clear() -> Array[StringName]:
	var out: Array[StringName] = []
	for part in _hall.disassembly.parts():
		# What a cutaway leaves out is faint by design; this is about the rest.
		var meshes := part.mesh_instances().filter(func(mesh: MeshInstance3D) -> bool:
				return not (mesh.get_parent() as MachinePart).cuts(mesh))
		if part.present and meshes[0].transparency > 0.01:
			out.append(part.id)
	return out


func test_what_is_in_is_seen_whole_except_as_the_next_part_goes_through_it() -> void:
	var went_through: Array[StringName] = []
	for step in range(1, TokamakBuilder.BUILD_ORDER.size()):
		assert_eq(_clear(), [] as Array[StringName], "waiting for %s" % TokamakBuilder.BUILD_ORDER[step])
		_hall.panel.carousel.choose(step)
		for i in 2000:
			_hall.disassembly.step(1.0 / 60.0)
			for id in _clear():
				if id not in went_through:
					went_through.append(id)
			if _hall.disassembly.is_settled():
				break
	assert_eq(_clear(), [] as Array[StringName], "finished")
	assert_has(went_through, TOROIDAL)
	_mode(MachineEvents.Mode.TAKE_APART)
	_hall.disassembly.set_out(SOLENOID, true)
	_settle()
	assert_eq(_clear(), [&"tokamak.cryostat"] as Array[StringName], "taken apart, it stays clear")


func test_parts_go_in_in_the_story_order_and_stop_at_the_ends() -> void:
	_hall.panel.carousel.choose(_hall.assembly.step - 2)
	assert_eq(_hall.assembly.step, 1)
	for step in range(1, TokamakBuilder.BUILD_ORDER.size()):
		var id := TokamakBuilder.BUILD_ORDER[step]
		assert_eq(_hall.assembly.waiting(), id)
		_next()
		assert_eq(_hall.disassembly.progress_of(id), 0.0, "%s is in" % id)
		assert_eq(_hall.disassembly.selected, id)
		assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(id).title)
	assert_eq(_hall.assembly.waiting(), &"")
	assert_eq(_hall.panel.need_label.text, "The machine is complete.")
	EventBus.emit(MachineEvents.NextStepAsked.new())
	assert_eq(_hall.assembly.step, 8)
	_hall.panel.step_button.pressed.emit()
	assert_false(_hall.assembly.building, "the last button takes it apart")


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	_hall.panel.carousel._gui_input(event)


func test_dragging_the_cards_builds_and_highlights_and_a_click_goes_to_that_card() -> void:
	var carousel := _hall.panel.carousel
	await wait_process_frames(2)
	var middle := carousel.size / 2.0
	_mouse(middle, true)
	var motion := InputEventMouseMotion.new()
	motion.position = middle + Vector2(-2.0 * PartCarousel.DRAG_PER_CARD, 0.0)
	carousel._gui_input(motion)
	_settle()
	assert_eq(_hall.assembly.step, 3)
	assert_eq(_hall.disassembly.selected, TokamakBuilder.BUILD_ORDER[2])
	_mouse(motion.position, false)
	assert_eq(_hall.assembly.step, 3, "letting go of a drag is not a click")
	await wait_seconds(PartCarousel.TURN_SECONDS + 0.1)
	var before := carousel.cards[1]
	_mouse(before.get_transform() * (before.size / 2.0) - Vector2(before.size.x * 0.3, 0.0), true)
	_mouse(before.get_transform() * (before.size / 2.0) - Vector2(before.size.x * 0.3, 0.0), false)
	assert_eq(_hall.assembly.step, 2)


func test_back_takes_the_last_part_out_to_wait_again() -> void:
	_next(2)
	_hall.panel.carousel.choose(_hall.assembly.step - 2)
	_settle()
	assert_eq(_hall.assembly.step, 2)
	assert_eq(_hall.assembly.waiting(), SOLENOID)
	assert_eq(_hall.disassembly.progress_of(SOLENOID), 1.0)
	assert_false(_part(&"tokamak.magnets.poloidal").present)


func test_the_spherical_design_has_no_cryostat_step() -> void:
	await _design(&"spherical")
	_next(6)
	assert_eq(_hall.panel.progress_label.text, "7 of 7 parts in")
	assert_eq(_hall.assembly.waiting(), &"")


func test_parts_not_reached_take_no_clicks_and_are_not_framed() -> void:
	var vessel := _part(&"tokamak.vessel")
	assert_false(vessel.visible)
	assert_eq(vessel.collision_layer, 0)
	for piece in vessel.pieces():
		assert_eq(piece.collision_layer, 0)
	var before := _hall.disassembly.boxes().size()
	vessel.activate()
	_settle()
	assert_eq(_hall.disassembly.selected, &"tokamak.plasma")
	assert_eq(_hall.disassembly.progress_of(&"tokamak.vessel"), 0.0)
	vessel.set_present(true)
	assert_gt(_hall.disassembly.boxes().size(), before)


func test_clicking_the_waiting_part_puts_it_in() -> void:
	_part(TOROIDAL).pieces()[0].activate()
	_settle()
	assert_eq(_hall.assembly.step, 2)
	assert_eq(_hall.disassembly.progress_of(TOROIDAL), 0.0)
	assert_eq(_hall.disassembly.selected, TOROIDAL)


func test_clicking_a_part_that_is_in_only_describes_it_until_taking_apart() -> void:
	_next()
	_part(&"tokamak.plasma").activate()
	_part(TOROIDAL).activate()
	_settle()
	assert_eq(_hall.disassembly.selected, TOROIDAL)
	assert_eq(_hall.disassembly.progress_of(TOROIDAL), 0.0)
	assert_eq(_hall.assembly.step, 2)
	_mode(MachineEvents.Mode.TAKE_APART)
	_part(TOROIDAL).activate()
	_settle()
	assert_eq(_hall.disassembly.progress_of(TOROIDAL), 1.0)


func test_taking_apart_shows_it_all_and_building_returns_to_the_step() -> void:
	_next(2)
	_mode(MachineEvents.Mode.TAKE_APART)
	assert_eq(_present().size(), 8)
	for id in _present():
		assert_eq(_hall.disassembly.progress_of(id), 0.0)
	assert_eq(_hall.disassembly.selected, &"")
	assert_true(_hall.panel.spread_slider.visible)
	assert_true(_hall.panel.numbers.visible)
	_hall.panel.spread_slider.value = 1.0
	_settle()
	_mode(MachineEvents.Mode.BUILD)
	assert_eq(_hall.assembly.step, 3)
	assert_eq(_present().size(), 4)
	assert_eq(_hall.disassembly.spread_asked, 0.0)
	assert_eq(_hall.disassembly.progress_of(TOROIDAL), 0.0)


func test_changing_design_keeps_the_step_within_what_it_has() -> void:
	_next(2)
	await _design(&"sparc")
	assert_eq(_hall.assembly.step, 3)
	assert_eq(_hall.assembly.waiting(), &"tokamak.magnets.poloidal")
	_next(5)
	await _design(&"spherical")
	assert_eq(_hall.assembly.step, 7)
	assert_eq(_hall.assembly.waiting(), &"")


func test_the_waiting_part_can_be_clicked_from_the_opening_view_at_every_step() -> void:
	for variant: StringName in TokamakSpec.VARIANTS:
		await _design(variant)
		while _hall.assembly.step > 1:
			_hall.panel.carousel.choose(_hall.assembly.step - 2)
		_settle()
		while _hall.assembly.waiting() != &"":
			var id := _hall.assembly.waiting()
			_hall.frame(100.0)
			await wait_physics_frames(3)
			assert_gt(_clickable_shapes(_part(id)), 0, "%s %s" % [variant, id])
			_next()


# How many of a part's shapes a ray from the camera reaches first, inside the window left of the panel.
func _clickable_shapes(part: MachinePart) -> int:
	var camera := _hall.viewer.camera
	var space := camera.get_world_3d().direct_space_state
	var window := camera.get_viewport().get_visible_rect().size
	var open := Rect2(Vector2.ZERO, window - Vector2(ExhibitPanel.WIDTH, 0.0))
	var reached := 0
	for node in part.find_children("*", "CollisionShape3D", true, false):
		var collider := node as CollisionShape3D
		if collider.disabled:
			continue
		var centre := Vector3.ZERO
		var points := (collider.shape as ConvexPolygonShape3D).points
		for point in points:
			centre += point / points.size()
		var at := collider.global_transform * centre
		if not open.has_point(camera.unproject_position(at)):
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, at)
		query.collide_with_areas = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and (hit.collider as MachinePart).id == part.id:
			reached += 1
	return reached


func test_every_part_says_what_problem_it_answers() -> void:
	for id in TokamakBuilder.BUILD_ORDER:
		assert_ne(KnowledgeEntry.load_entry(id).need, "", String(id))
