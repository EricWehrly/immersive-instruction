extends GutTest

const VARIANTS: Array[StringName] = [&"iter", &"sparc", &"spherical"]
const PLACES := [MachineEvents.Place.HALL, MachineEvents.Place.MAGNETS, MachineEvents.Place.CHAMBER]

var _scene: Node
var _hall: ExhibitHall


func before_each() -> void:
	_scene = add_child_autofree(load("res://scenes/main.tscn").instantiate())
	_hall = _scene if _scene is ExhibitHall else _scene.find_children("*", "ExhibitHall", true, false)[0]
	await wait_process_frames(2)
	EventBus.emit(MachineEvents.GroundedAsked.new(true))


func after_each() -> void:
	_hall.visit.end()


func _show(variant: StringName) -> void:
	if _hall.design.id != variant:
		_hall.show_variant(variant)
	await wait_physics_frames(2)


func _walk_to(place: MachineEvents.Place) -> void:
	EventBus.emit(MachineEvents.VisitAsked.new(place))
	await wait_physics_frames(1)


func _steps(count: int, direction: Vector3) -> Array[Object]:
	var touched: Array[Object] = []
	var walker := _hall.visit.walker
	walker.set_physics_process(false)
	for i in count:
		walker.walk(direction, false, 1.0 / 60.0)
		for slide in walker.get_slide_collision_count():
			touched.append(walker.get_slide_collision(slide).get_collider())
		await get_tree().physics_frame
	return touched


func _radius() -> float:
	var at := _hall.visit.walker.global_position
	return Vector2(at.x, at.z).length()


func _overlaps_a_solid() -> bool:
	var walker := _hall.visit.walker
	var capsule := CapsuleShape3D.new()
	capsule.radius = FirstPersonWalker.RADIUS - 0.03
	capsule.height = (FirstPersonWalker.CROUCH_HEIGHT if walker.is_crouched() else FirstPersonWalker.HEIGHT) - 0.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform.origin = walker.global_position + Vector3.UP * (capsule.height * 0.5 + 0.08)
	query.collision_mask = MachineVisit.SOLID_LAYER
	return not _hall.get_world_3d().direct_space_state.intersect_shape(query).is_empty()


func test_leaving_gives_back_the_take_apart_state_and_the_view() -> void:
	var rig := _hall.viewer.camera_rig
	for variant in VARIANTS:
		await _show(variant)
		_hall.disassembly.set_out(&"tokamak.cryostat" if variant != &"spherical" else &"tokamak.vessel", true, true)
		_hall.disassembly.select(&"tokamak.blanket")
		rig.yaw = 1.2
		rig.pitch = -0.3
		var zoom := rig.follow_distance * 1.3
		rig.follow_distance = zoom
		await wait_process_frames(2)
		var before := _hall.disassembly.state()
		var distance := rig.follow_distance

		await _walk_to(MachineEvents.Place.HALL)
		assert_true(_hall.visit.on_foot)
		for part in _hall.disassembly.parts():
			assert_true(part.present, "%s %s" % [variant, part.id])
		await _walk_to(MachineEvents.Place.CHAMBER)
		EventBus.emit(MachineEvents.VisitEndAsked.new())
		await wait_process_frames(2)

		assert_false(_hall.visit.on_foot)
		assert_eq(_hall.disassembly.state(), before, "%s state" % variant)
		assert_eq(get_viewport().get_camera_3d(), _hall.viewer.camera)
		assert_almost_eq(rig.yaw, 1.2, 0.001)
		assert_almost_eq(rig.pitch, -0.3, 0.001)
		assert_almost_eq(rig.follow_distance, distance, distance * 0.01, "%s zoom" % variant)


func test_leaving_gives_back_the_build_step() -> void:
	for variant in VARIANTS:
		await _show(variant)
		_hall.panel.mode_buttons[MachineEvents.Mode.BUILD].pressed.emit()
		EventBus.emit(MachineEvents.NextStepAsked.new())
		EventBus.emit(MachineEvents.NextStepAsked.new())
		var step := _hall.assembly.step
		var waiting := _hall.assembly.waiting()
		var before := _hall.disassembly.state()

		await _walk_to(MachineEvents.Place.HALL)
		for part in _hall.disassembly.parts():
			assert_true(part.present, "%s %s" % [variant, part.id])
			if part.id == waiting:
				part.activate()
		assert_eq(_hall.assembly.step, step, "a click on foot builds nothing")
		EventBus.emit(MachineEvents.VisitEndAsked.new())

		assert_true(_hall.assembly.building)
		assert_eq(_hall.assembly.step, step)
		assert_eq(_hall.disassembly.state(), before, "%s state" % variant)


func test_the_figure_is_person_sized_and_gone_on_foot() -> void:
	for variant in VARIANTS:
		await _show(variant)
		var figure := _hall.figure
		assert_true(figure.is_visible_in_tree(), variant)
		assert_almost_eq(figure.get_aabb().size.y, ScaleFigure.HEIGHT_M, 0.001)
		assert_almost_eq(figure.global_position.y + figure.get_aabb().position.y,
				_hall._floor.position.y + ExhibitHall.FLOOR_HALF_THICKNESS, 0.001, "%s feet on the floor" % variant)
		_hall.panel.mode_buttons[MachineEvents.Mode.BUILD].pressed.emit()
		while true:
			for step in 30:
				_hall.disassembly.step(0.1)
			# The floor eases down to a part waiting under the machine.
			await wait_process_frames(90)
			_assert_room_for_the_figure("%s step %d" % [variant, _hall.assembly.step])
			if _hall.assembly.waiting() == &"":
				break
			EventBus.emit(MachineEvents.NextStepAsked.new())
		_hall.panel.mode_buttons[MachineEvents.Mode.TAKE_APART].pressed.emit()
		await _walk_to(MachineEvents.Place.HALL)
		assert_false(figure.is_visible_in_tree())
		EventBus.emit(MachineEvents.VisitEndAsked.new())
		assert_true(figure.is_visible_in_tree())


# No part, in place or waiting, comes within the picture's half width at a height the picture reaches.
func _assert_room_for_the_figure(label: String) -> void:
	var feet := _hall.figure.global_position
	var half := _hall.figure.get_aabb().size.x * 0.5
	var nearest := INF
	for part in _hall.disassembly.parts():
		if not part.present:
			continue
		for mesh in part.mesh_instances():
			for vertex: Vector3 in mesh.mesh.get_faces():
				var at := mesh.global_transform * vertex
				if at.y > feet.y and at.y < feet.y + ScaleFigure.HEIGHT_M:
					nearest = minf(nearest, Vector2(at.x - feet.x, at.z - feet.z).length())
	assert_gt(nearest, half, label + " keeps clear of the figure")
	gut.p("%s: nearest part %.2f m from the figure" % [label, nearest])


func test_every_place_holds_a_person_up() -> void:
	for variant in VARIANTS:
		await _show(variant)
		await _walk_to(MachineEvents.Place.HALL)
		gut.p("%s: solids built in %.1f ms" % [variant, _hall.visit.solids_msec])
		for place: MachineEvents.Place in PLACES:
			await _walk_to(place)
			await wait_physics_frames(2)
			var from := _hall.visit.walker.global_position
			await wait_physics_frames(60)
			var at := _hall.visit.walker.global_position
			var label := "%s place %d" % [variant, place]
			assert_true(_hall.visit.walker.is_on_floor(), label + " stands on something")
			assert_lt(from.distance_to(at), 0.15, label + " stays put")
			assert_false(_overlaps_a_solid(), label + " is clear")
			gut.p("%s: at %s, %s" % [label, at, "crouched" if _hall.visit.walker.is_crouched() else "standing"])
		_hall.visit.end()


func test_stepping_off_the_edge_falls_and_comes_back() -> void:
	await _walk_to(MachineEvents.Place.HALL)
	await wait_physics_frames(30)
	var walker := _hall.visit.walker
	var home := walker.global_position
	walker.global_position = Vector3(ExhibitHall.FLOOR_RADIUS + 1.0, home.y, 0.0)
	await wait_physics_frames(20)
	assert_lt(walker.global_position.y, home.y - 0.1, "falls")
	await wait_physics_frames(120)
	assert_lt(walker.global_position.distance_to(home), 0.2, "is back where the walk began")
	assert_true(walker.is_on_floor(), "and stands")


func test_the_blanket_stops_a_walker_going_outward() -> void:
	for variant in VARIANTS:
		await _show(variant)
		# The whole torus, so there is no opening to walk out of.
		EventBus.emit(MachineEvents.CutawayAsked.new(1.0))
		var section := TokamakSection.new(TokamakSpec.for_variant(variant))
		await _walk_to(MachineEvents.Place.CHAMBER)
		await wait_physics_frames(5)
		var walker := _hall.visit.walker
		var at := walker.global_position
		walker.face(Vector3(at.x, 0.0, at.z).normalized())
		await _steps(240, Vector3(at.x, 0.0, at.z).normalized())
		var furthest := 0.0
		for point in section.wall_outline(section.blanket_inner()):
			furthest = maxf(furthest, point.x)
		assert_lt(_radius(), furthest, "%s stays inside the wall" % variant)
		assert_gt(walker.global_position.y, at.y - 0.6, "%s does not fall" % variant)
		gut.p("%s: stopped at R %.2f of %.2f" % [variant, _radius(), furthest])
		_hall.visit.end()
		EventBus.emit(MachineEvents.CutawayAsked.new(MachineDisassembly.CUT_FRONT))


## False for a machine part the cutaway hides. The floor, decks and rails are always drawn.
func _is_seen(body: CollisionObject3D) -> bool:
	var shape := (body.get_child(0) as CollisionShape3D).shape
	var of_a_part := false
	for part in _hall.disassembly.parts():
		for mesh in part.mesh_instances():
			if _hall.visit._shapes.get(mesh.mesh) == shape:
				of_a_part = true
				if mesh.visible and not (mesh.get_parent() as MachinePart).is_cut_away(mesh) \
						and mesh.global_transform.is_equal_approx(body.global_transform):
					return true
	return not of_a_part


func test_walking_in_from_the_hall_meets_only_what_is_seen() -> void:
	for variant in VARIANTS:
		await _show(variant)
		await _walk_to(MachineEvents.Place.HALL)
		var walker := _hall.visit.walker
		var at := walker.global_position
		walker.face(Vector3(-at.x, 0.0, -at.z).normalized())
		await wait_physics_frames(3)
		var from := _radius()
		var touched := await _steps(900, Vector3(-at.x, 0.0, -at.z).normalized())
		var seen: Dictionary = {}
		for body: CollisionObject3D in touched:
			seen[body] = true
		for body: CollisionObject3D in seen:
			assert_true(_is_seen(body), "%s touched something unseen at %s" % [variant, body.global_transform])
		assert_lt(_radius(), from - 2.0, "%s gets closer" % variant)
		gut.p("%s: walked from R %.2f to R %.2f" % [variant, from, _radius()])
		_hall.visit.end()


func test_a_click_on_foot_describes_and_takes_nothing_out() -> void:
	for variant in VARIANTS:
		await _show(variant)
		await _walk_to(MachineEvents.Place.CHAMBER)
		await wait_physics_frames(5)
		var walker := _hall.visit.walker
		var at := walker.global_position
		walker.face(Vector3(at.x, 0.0, at.z).normalized())
		await wait_physics_frames(3)
		_hall.visit.describe_aim()
		var chosen := _hall.disassembly.selected
		assert_ne(chosen, &"", "%s something is described" % variant)
		assert_ne(chosen, MachineVisit.PLASMA)
		assert_eq(_hall.panel.visit_block.part_title.text, KnowledgeEntry.load_entry(chosen).title)
		_hall.visit.describe_aim()
		for id: StringName in _hall.disassembly.state()["out"]:
			assert_false(_hall.disassembly.state()["out"][id], "%s %s stays in" % [variant, id])
		_hall.visit.end()


## Headless, the mouse is never captured, so its release cannot be tested here.
func test_escape_does_not_end_the_walk() -> void:
	await _walk_to(MachineEvents.Place.HALL)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await wait_process_frames(2)
	assert_true(_hall.visit.on_foot)


func test_the_way_out_and_the_keys_are_on_screen_on_foot() -> void:
	await _walk_to(MachineEvents.Place.HALL)
	await wait_process_frames(2)
	var block := _hall.panel.visit_block
	var screen := block.get_viewport_rect()
	assert_almost_eq(block.get_global_rect().size, screen.size, Vector2.ONE, "covers the screen")
	var leave := block.leave_button
	assert_true(leave.is_visible_in_tree() and leave.size.x > 0.0)
	assert_true(screen.encloses(leave.get_global_rect()), "Leave is at %s of %s" % [leave.get_global_rect(), screen])


func test_keys_pick_the_place_and_leave() -> void:
	await _walk_to(MachineEvents.Place.HALL)
	for press: Key in [KEY_3, KEY_BACKSPACE]:
		var key := InputEventKey.new()
		key.physical_keycode = press
		key.pressed = true
		Input.parse_input_event(key)
		await wait_process_frames(2)
		if press == KEY_3:
			assert_eq(_hall.visit.place, MachineEvents.Place.CHAMBER)
	assert_false(_hall.visit.on_foot)


func test_a_visitor_flies_through_things_until_put_on_the_ground() -> void:
	EventBus.emit(MachineEvents.GroundedAsked.new(false))
	await _walk_to(MachineEvents.Place.HALL)
	var walker := _hall.visit.walker
	walker.set_physics_process(false)
	var from := walker.global_position
	walker.face(Vector3(-from.x, 0.0, -from.z).normalized())
	# In to past the axis, through whatever stands there.
	for i in 1200:
		walker.fly(Vector3(0, 0, -1), true, 1.0 / 60.0)
		if from.dot(walker.global_position) < 0.0:
			break
	assert_lt(from.dot(walker.global_position), 0.0, "nothing stops it")
	for i in 60:
		walker.fly(Vector3(0, 1, 0), false, 1.0 / 60.0)
	assert_gt(walker.global_position.y, from.y + 1.0, "rises")
	for i in 600:
		walker.fly(Vector3(0, -1, 0), true, 1.0 / 60.0)
	assert_almost_eq(walker.global_position.y, _hall.visit.floor_height, 0.001, "not under the floor")
