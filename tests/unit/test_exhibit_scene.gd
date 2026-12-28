extends GutTest

var _hall: ExhibitHall


func before_each() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_hall)
	await wait_process_frames(2)


func _take_apart() -> void:
	(_hall.panel.mode_buttons[MachineEvents.Mode.TAKE_APART] as Button).pressed.emit()


func _part(id: StringName) -> MachinePart:
	for part in _hall.disassembly.parts():
		if part.id == id:
			return part
	return null


func test_taking_apart_starts_on_iter_cut_open_with_the_whole_machine_described() -> void:
	_take_apart()
	assert_eq(_hall.design.id, &"iter")
	assert_true(_hall.disassembly.cutaway)
	assert_eq(_hall.panel.cutaway_slider.value, 5.0)
	assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(&"tokamak").title)


func test_the_slider_takes_the_machine_apart_and_the_button_puts_it_back() -> void:
	_take_apart()
	_hall.panel.spread_slider.value = 0.8
	assert_almost_eq(_hall.disassembly.spread_asked, 0.8, 0.001)
	await wait_process_frames(30)
	assert_gt(_part(&"tokamak.cryostat").pieces()[0].position.length(), 1.0)
	_hall.panel.put_back_button.pressed.emit()
	assert_eq(_hall.disassembly.spread_asked, 0.0)
	assert_eq(_hall.panel.spread_slider.value, 0.0)
	assert_false(_hall.disassembly.cutaway)


func test_selecting_a_part_shows_its_text() -> void:
	_take_apart()
	_part(&"tokamak.divertor").activate()
	var entry := KnowledgeEntry.load_entry(&"tokamak.divertor")
	assert_eq(_hall.panel.part_title.text, entry.title)
	assert_eq(_hall.panel.part_text.said, entry.text)


func test_each_design_button_shows_that_design() -> void:
	for variant: StringName in [&"sparc", &"spherical", &"iter"]:
		(_hall.panel.variant_buttons[variant] as Button).pressed.emit()
		await wait_until(func() -> bool: return _hall.design.id == variant, 600.0)
		assert_eq(_hall.design.id, variant)
		assert_eq(_hall.panel.title_label.text, TokamakSpec.for_variant(variant).title)
		assert_between(_hall.panel.numbers.get_child_count() / 2, 4, 6)
		assert_eq(_hall.disassembly.spread_asked, 0.0)


func test_every_part_has_an_entry_and_every_entry_a_part() -> void:
	# The operators' entry is about people, not a part.
	var ids: Array[StringName] = [&"tokamak", &"tokamak.operators"]
	for part in _hall.disassembly.parts():
		ids.append(part.id)
	var found: Array[StringName] = []
	for file in DirAccess.get_files_at(KnowledgeEntry.ROOT + "/tokamak"):
		if file.get_extension() == "md":
			var id := StringName(file.get_basename())
			var entry := KnowledgeEntry.load_entry(id)
			assert_eq(entry.id, id, file)
			assert_ne(entry.title, "", file)
			assert_ne(entry.text, "", file)
			assert_gt(entry.sources.size(), 0, file)
			found.append(id)
	ids.sort()
	found.sort()
	assert_eq(found, ids)


func _mouse(at: Vector2, pressed: Variant = null) -> void:
	var event: InputEventMouse
	if pressed == null:
		event = InputEventMouseMotion.new()
		event.relative = Vector2(20.0, 0.0)
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
	event.position = at
	event.global_position = at
	_hall.get_viewport().push_input(event, true)


func test_a_drag_let_go_over_the_panel_stops_turning_the_view() -> void:
	var rig := _hall.viewer.camera_rig
	var window := _hall.get_viewport().get_visible_rect().size
	var open := window * Vector2(0.4, 0.5)
	var start := rig.yaw
	_mouse(open, true)
	_mouse(open + Vector2(20.0, 0.0))
	assert_ne(rig.yaw, start, "a drag turns the view")
	_mouse(window * Vector2(0.95, 0.5))
	_mouse(window * Vector2(0.95, 0.5), false)
	var let_go := rig.yaw
	_mouse(open)
	assert_eq(rig.yaw, let_go)


func test_a_click_on_the_machine_ends_typing_a_question() -> void:
	var edit := _hall.panel.question_block.edit
	edit.grab_focus()
	assert_true(FreeFlyCamera.is_typing(_hall.get_viewport()))
	var open := _hall.get_viewport().get_visible_rect().size * Vector2(0.4, 0.5)
	_mouse(open, true)
	_mouse(open, false)
	assert_false(FreeFlyCamera.is_typing(_hall.get_viewport()), "Space would go on being typed, not pause the machine")


func test_a_missing_entry_is_null() -> void:
	assert_null(KnowledgeEntry.load_entry(&"tokamak.nothing"))
