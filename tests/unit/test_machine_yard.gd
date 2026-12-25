extends GutTest
## Building the next machine while the one on show stays up.

## In game seconds: a headless frame passes far quicker than the 1/60 s it counts for.
const DEADLINE := 600.0

var _hall: ExhibitHall
var _shown: Array[StringName] = []


func before_each() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_hall)
	await wait_process_frames(2)
	_shown.clear()
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)


func after_each() -> void:
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	if is_instance_valid(_hall):
		_hall.free()


func _on_exhibit_shown(_event: MachineEvents.ExhibitShown) -> void:
	_shown.append(_hall.design.id)


func _ask(design: StringName) -> void:
	EventBus.emit(MachineEvents.VariantAsked.new(design))


func test_the_machine_on_show_stays_until_the_next_is_ready() -> void:
	var before := _hall.machine
	var standing := _hall.viewer.subject_anchor.get_child_count()
	_ask(&"spherical")
	await wait_process_frames(1)
	assert_eq(_hall.design.id, &"iter")
	assert_true(before.is_inside_tree())
	assert_true(await wait_until(func() -> bool: return _hall.design.id == &"spherical", DEADLINE))
	await wait_process_frames(2)
	assert_false(is_instance_valid(before))
	assert_eq(_hall.viewer.subject_anchor.get_child_count(), standing)
	assert_gt(_hall.workings.workings().size(), 0)
	for part: MachinePart in _hall.machine.get_children():
		assert_gt(part.find_children("*", "CollisionShape3D", true, false).size(), 0, "%s can be clicked" % part.id)


func test_the_last_design_asked_for_is_the_only_one_that_arrives() -> void:
	_ask(&"spherical")
	await wait_process_frames(1)
	_ask(&"sparc")
	_ask(DesignDiff.FISSION)
	assert_true(await wait_until(func() -> bool: return _hall.design.id == DesignDiff.FISSION, DEADLINE))
	assert_eq(_shown, [DesignDiff.FISSION] as Array[StringName])


func test_asking_for_the_one_on_show_calls_the_other_off() -> void:
	_ask(DesignDiff.FISSION)
	await wait_process_frames(1)
	_ask(&"iter")
	assert_true(await wait_until(func() -> bool: return _hall._yard._task == -1, DEADLINE))
	assert_eq(_shown, [] as Array[StringName])
	assert_eq(_hall.design.id, &"iter")


func test_the_plant_fits_the_machine_it_came_with() -> void:
	for id: StringName in [&"spherical", DesignDiff.FISSION, &"iter"]:
		_hall.show_variant(id)
		var parts: Array[MachinePart] = []
		parts.assign(_hall.machine.get_children())
		var whole := AABB()
		for part in parts:
			for box in part.boxes():
				whole = whole.merge(box) if whole.has_surface() else box
		assert_true(whole.is_equal_approx(BuiltExhibit.box_of(_hall.machine)), id)
		assert_almost_eq(_hall.plant.plant.machine_radius, MachinePart.reach_of(whole), 0.001, id)
		assert_eq(_hall.plant.plant.floor_height, _hall.visit.floor_height, id)
		assert_eq(_hall.plant.outlet.position, _hall.plant.plant.outlet_position, id)
		for kind: StringName in _hall.plant.plant.boxes:
			assert_eq(_hall.plant.plant.part(kind).find_children("*", "CollisionShape3D", true, false).size(),
					_hall.plant.plant.boxes[kind].size(), "%s can be clicked" % kind)


func test_leaving_while_one_is_being_built() -> void:
	for frames: int in [0, 1, 5]:
		var yard := MachineYard.new()
		yard.ask(&"spherical", BuiltExhibit.make.bind(&"spherical", _hall.plant))
		if frames > 0:
			await wait_process_frames(frames)
		yard.close()
		assert_null(yard.collect())
	_ask(&"sparc")
	_hall.free()
	assert_no_new_orphans()
