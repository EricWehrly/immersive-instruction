extends GutTest

const MODE := MachineEvents.Mode

var _hall: ExhibitHall
var _moved: Array[String] = []
## Machine, plant and drawings: what stands in the hall while nothing changes.
var _standing := 0


func before_each() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_hall)
	await wait_process_frames(2)
	_standing = _hall.viewer.subject_anchor.get_child_count()
	_moved.clear()
	EventBus.subscribe(MachineEvents.PartMoved, _on_part_moved)


func after_each() -> void:
	EventBus.unsubscribe(MachineEvents.PartMoved, _on_part_moved)


func _on_part_moved(event: MachineEvents.PartMoved) -> void:
	_moved.append("%s %s" % [event.part.id, "home" if event.home else "out"])


func _block() -> DesignChangeBlock:
	return _hall.panel.change_block


func _mode(mode: MachineEvents.Mode) -> void:
	(_hall.panel.mode_buttons[mode] as Button).pressed.emit()


# Changing `from` into `to`, both machines there and nothing swapped yet.
func _change(from: StringName, to: StringName) -> void:
	if _hall.design.id != from:
		_hall.show_variant(from)
	_mode(MODE.CHANGE)
	EventBus.emit(MachineEvents.SwapAsked.new(to))
	await _until(func() -> bool: return _hall.change.swap != null)
	await wait_process_frames(2)


# By the clock: headless frames take next to no time, building a machine does.
func _until(done: Callable) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 10000:
		if done.call():
			return
		await wait_process_frames(1)
	fail_test("waited for nothing")


func _settle() -> void:
	for i in 600:
		_hall.change.swap.advance(1.0 / 30.0)
		_hall.frame(1.0 / 30.0)
		if _hall.change.swap.is_settled():
			await wait_process_frames(2)
			return
	fail_test("did not settle")


func _shown(machine: Node3D) -> Array[StringName]:
	var out: Array[StringName] = []
	for part: MachinePart in machine.get_children():
		if part.present and part.visible:
			out.append(part.id)
	out.sort()
	return out


func _second() -> Node3D:
	return _hall.change.swap.get_child(0)


func test_steps_across_and_back_with_the_panel_saying_what_changed() -> void:
	for to: StringName in [&"spherical", DesignDiff.FISSION]:
		await _change(&"iter", to)
		var steps := DesignDiff.between(&"iter", to)
		var first := _shown(_hall.machine)
		assert_eq(_shown(_second()), [] as Array[StringName], "nothing of %s yet" % to)
		assert_true(_block().back_button.disabled)
		for i in steps.size():
			_block().next_button.pressed.emit()
			await _settle()
			assert_string_contains(_block().progress_label.text, "Step %d of %d" % [i + 1, steps.size()])
			assert_eq(_block().reason_label.text, steps[i].text)
			assert_ne(_block().reason_label.text, "")
			var told := steps[i].arrives if steps[i].arrives != &"" else steps[i].leaves
			assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(told).title)
		assert_eq(_shown(_hall.machine), [] as Array[StringName], "nothing of iter left")
		assert_eq(_shown(_second()), _sorted(DesignDiff.parts_of(to)))
		for i in steps.size():
			_block().back_button.pressed.emit()
			await _settle()
		assert_eq(_shown(_hall.machine), first)
		assert_eq(_shown(_second()), [] as Array[StringName])
		_mode(MODE.TAKE_APART)


func _sorted(ids: Array[StringName]) -> Array[StringName]:
	var out := ids.duplicate()
	out.sort()
	return out


func test_ends_on_the_same_machine_as_picking_it_directly() -> void:
	for to: StringName in [&"spherical", DesignDiff.FISSION]:
		await _change(&"iter", to)
		for step in DesignDiff.between(&"iter", to):
			_block().next_button.pressed.emit()
		await _settle()
		await _until(func() -> bool: return _hall.change.swap.asked_scale() == 1.0)
		await _settle()
		assert_false(_block().size_label.visible, "true size at the end")
		assert_almost_eq(_hall.change.swap.person_scale(), 1.0, 0.001)
		var swapped := _hall.change.swap.boxes()
		_block().next_button.pressed.emit()
		await _until(func() -> bool: return _hall.design.id == to)
		await wait_process_frames(2)
		assert_eq(_hall.assembly.mode, MODE.TAKE_APART)
		assert_null(_hall.change.swap)
		assert_eq(_hall.viewer.subject_anchor.get_child_count(), _standing, "only the new machine is left")
		assert_eq(_total(_hall.disassembly.boxes()), _total(swapped), to)


func _total(boxes: Array[AABB]) -> AABB:
	var whole := boxes[0]
	for box in boxes:
		whole = whole.merge(box)
	return AABB(whole.position.snappedf(0.01), whole.size.snappedf(0.01))


func test_leaving_halfway_puts_the_first_machine_back() -> void:
	for mode: MachineEvents.Mode in [MODE.TRACE, MODE.BUILD, MODE.TAKE_APART]:
		_mode(MODE.TAKE_APART)
		await wait_process_frames(2)
		var before := _shown(_hall.machine)
		await _change(&"iter", &"spherical")
		for i in 3:
			_block().next_button.pressed.emit()
		await _settle()
		assert_ne(_shown(_hall.machine), before)
		_mode(mode)
		await wait_process_frames(2)
		assert_null(_hall.change.swap)
		assert_eq(_hall.viewer.subject_anchor.get_child_count(), _standing)
		assert_eq(_hall.figure.scale, Vector3.ONE)
		if mode == MODE.BUILD:
			continue
		assert_eq(_shown(_hall.machine), before, "after mode %d" % mode)
		for part: MachinePart in _hall.machine.get_children():
			assert_eq(part.position, Vector3.ZERO, part.id)


func test_changing_the_target_halfway_starts_over() -> void:
	await _change(&"iter", &"spherical")
	var whole := _shown(_hall.machine)
	_block().next_button.pressed.emit()
	await _settle()
	(_block().target_buttons[&"sparc"] as Button).pressed.emit()
	await _until(func() -> bool: return _hall.change.swap != null)
	assert_eq(_shown(_hall.machine), whole)
	assert_string_contains(_block().progress_label.text, "Step 0 of")
	assert_eq(_shown(_second()), [] as Array[StringName])
	assert_true((_block().target_buttons[&"iter"] as Button).disabled, "not into itself")
	assert_true((_block().target_buttons[&"sparc"] as Button).button_pressed)


func test_matched_sizes_scale_the_person_and_say_so() -> void:
	await _change(&"iter", &"spherical")
	assert_eq(_hall.figure.scale, Vector3.ONE, "true to the first machine before anything is swapped")
	assert_true(_block().size_label.visible)
	var steps := DesignDiff.between(&"iter", &"spherical").size()
	for i in steps - 1:
		_block().next_button.pressed.emit()
	await _settle()
	assert_gt(_hall.figure.scale.x, 1.5, "a person beside parts drawn too big is drawn too big")
	var reach := 0.0
	for box in _hall.change.swap.boxes():
		reach = maxf(reach, MachinePart.reach_of(box))
	assert_gt(Vector2(_hall.figure.position.x, _hall.figure.position.z).length(), reach * 0.9)


func test_the_plant_makes_room_for_the_wider_machine_and_comes_back() -> void:
	var walls := _hall.plant.plant.solid_boxes()
	for to: StringName in [&"spherical", DesignDiff.FISSION]:
		await _change(&"iter", to)
		var reach := _hall.change.swap.widest_reach()
		assert_true(await wait_until(
				func() -> bool: return is_equal_approx(_hall.plant.plant.machine_radius, reach), 600.0), to)
		for box in _hall.plant.plant.solid_boxes():
			var nearest := Vector2(clampf(0.0, box.position.x, box.end.x), clampf(0.0, box.position.z, box.end.z))
			assert_gt(nearest.length(), reach, "%s clear of %s" % [box, to])
		_mode(MODE.TAKE_APART)
		await wait_process_frames(2)
		assert_eq(_hall.plant.plant.solid_boxes(), walls)


func test_every_part_that_moves_is_told_of_once_each_way() -> void:
	await _change(&"iter", &"spherical")
	var steps := DesignDiff.between(&"iter", &"spherical")
	_moved.clear()
	for step in steps:
		_block().next_button.pressed.emit()
	await _settle()
	var wanted: Array[String] = []
	for part: MachinePart in _hall.machine.get_children():
		if part.can_move():
			wanted.append("%s out" % part.id)
	for part: MachinePart in _second().get_children():
		if part.can_move():
			wanted.append("%s home" % part.id)
	wanted.sort()
	_moved.sort()
	assert_eq(_moved, wanted)


func test_nothing_runs_and_nobody_walks_between_two_designs() -> void:
	await _change(&"iter", &"spherical")
	for working in _hall.workings.workings():
		assert_false(working.visible, working.part_id)
	assert_true(_hall.panel.walk_button.disabled)
	_mode(MODE.TAKE_APART)
	assert_false(_hall.panel.walk_button.disabled)


func test_the_second_machines_parts_answer_a_click() -> void:
	await _change(&"iter", &"spherical")
	_block().next_button.pressed.emit()
	_block().next_button.pressed.emit()
	await _settle()
	for part: MachinePart in _second().get_children():
		if part.present:
			var clicked: MachinePart = part if part.pieces().is_empty() else part.pieces()[0]
			clicked.activate()
			assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(part.id).title)
			assert_eq(part.position, Vector3.ZERO, "a click only selects")
