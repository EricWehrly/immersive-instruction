extends GutTest

const SOLENOID := &"tokamak.magnets.solenoid"
const VESSEL := &"tokamak.vessel"

var _hall: ExhibitHall


func before_each() -> void:
	_hall = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_hall)
	await wait_process_frames(2)


func _answer(id: StringName, sure: bool = true) -> void:
	var entries: Array[KnowledgeEntry] = [KnowledgeEntry.load_entry(id)]
	EventBus.emit(AskEvents.AnswerFound.new("What is that?", entries, sure))
	for i in 240:
		_hall.disassembly.step(1.0 / 60.0)
		_hall.frame(1.0 / 60.0)


## That of its most solid mesh, since the cut-away front is nearly clear to begin with.
func _solidity(id: StringName) -> float:
	var most := -1.0
	for part in _hall.disassembly.parts():
		if part.id == id:
			for mesh in part.mesh_instances():
				most = maxf(most, 1.0 - mesh.transparency)
	return most


func test_an_answer_about_a_part_shows_it_alone_and_goes_to_it() -> void:
	var away := _hall.viewer.camera_rig.follow_distance
	_answer(SOLENOID)
	assert_eq(_hall.assembly.mode, MachineEvents.Mode.TAKE_APART)
	assert_eq(_hall.disassembly.presented, SOLENOID)
	assert_almost_eq(_solidity(SOLENOID), 1.0, 0.01)
	assert_lt(_solidity(VESSEL), 0.2)
	assert_ne(_hall.viewer.camera_rig.follow_distance, away)
	assert_eq(_hall.panel.part_title.text, KnowledgeEntry.load_entry(SOLENOID).title)
	assert_true(_hall.panel.whole_button.visible)


func test_the_button_shows_the_whole_machine_again() -> void:
	_answer(SOLENOID)
	_hall.panel.whole_button.pressed.emit()
	for i in 240:
		_hall.disassembly.step(1.0 / 60.0)
	assert_eq(_hall.disassembly.presented, &"")
	assert_almost_eq(_solidity(VESSEL), 1.0, 0.01)
	assert_false(_hall.panel.whole_button.visible)


func test_an_unsure_answer_moves_nothing() -> void:
	_answer(SOLENOID, false)
	assert_eq(_hall.disassembly.presented, &"")
	assert_eq(_hall.assembly.mode, MachineEvents.Mode.TRACE)


func test_an_answer_about_the_plant_traces_to_it() -> void:
	_answer(&"power.turbine")
	assert_eq(_hall.assembly.mode, MachineEvents.Mode.TRACE)
	assert_eq(_hall.tour.stops[_hall.tour.index].id, &"power.turbine")
	assert_eq(_hall.disassembly.presented, &"")
