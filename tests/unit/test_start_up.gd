extends GutTest

var _hall: ExhibitHall


func before_each() -> void:
	_hall = add_child_autofree(ExhibitHall.new())
	_press(MachineEvents.Mode.START)


func _press(mode: MachineEvents.Mode) -> void:
	(_hall.panel.mode_buttons[mode] as Button).pressed.emit()


func _flip(index: int) -> void:
	_hall.panel.start_block.buttons[index].pressed.emit()


func _plasma_there() -> bool:
	for part in _hall.disassembly.parts():
		if part.id == StartUp.PLASMA:
			return part.present
	return false


func _steam_flowing() -> bool:
	return _hall.plant.plant.steam.any(func(stream: SteamPuffs) -> bool: return stream.visible)


func test_start_up_begins_cold_with_the_plant_there() -> void:
	assert_true(_hall.panel.start_block.visible)
	assert_false(_plasma_there())
	assert_true(_hall.plant.is_shown)
	assert_false(_steam_flowing())


func test_a_switch_out_of_turn_stays_off_and_says_what_it_waits_for() -> void:
	_flip(2)
	assert_false(_hall.panel.start_block.buttons[2].button_pressed)
	assert_string_contains(_hall.panel.start_block.says_label.text, StartUp.SWITCHES[0]["name"])


func test_all_switches_in_order_make_plasma_and_then_steam() -> void:
	for i in StartUp.SWITCHES.size():
		assert_eq(_plasma_there(), i > 5, "plasma before switch %d" % i)
		assert_false(_steam_flowing())
		_flip(i)
	assert_true(_steam_flowing())
	var drawn := _hall.workings.workings().filter(
			func(working: PartWorking) -> bool: return working.part_id == StartUp.PLASMA)
	_hall.workings.step(1.0)
	assert_gt((drawn[0] as PartWorking).strength, 0.0)


func test_a_switch_off_takes_down_everything_after_it() -> void:
	for i in StartUp.SWITCHES.size():
		_flip(i)
	_flip(2)
	assert_false(_plasma_there())
	assert_false(_steam_flowing())
	assert_false(_hall.panel.start_block.buttons[3].button_pressed)
	assert_true(_hall.panel.start_block.buttons[1].button_pressed)


func test_leaving_brings_the_plasma_and_steam_back() -> void:
	_press(MachineEvents.Mode.TAKE_APART)
	assert_false(_hall.panel.start_block.visible)
	assert_true(_plasma_there())
	assert_true(_steam_flowing())
