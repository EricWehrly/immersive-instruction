extends RefCounted
## Pre-capture hook for screenshot.sh: EXHIBIT_SHOT picks the state of the main scene to photograph.

const SETTLE_MSEC := 3000
const QUESTIONS := {
	"answer": "Why does it need to be hotter than the Sun?",
	"closest": "What does the tall coil right in the middle of the doughnut actually do?",
	"long": "How is SPARC different from ITER?",
	"gap": "Who won the football last night?",
	"solenoid": "What is the solenoid?",
}

var _started := -1
var _paused_at := -1
var _first: Image


func setup(scene: Node) -> Variant:
	var hall := scene as ExhibitHall
	var shot := OS.get_environment("EXHIBIT_SHOT")
	if _started < 0:
		_started = Time.get_ticks_msec()
		_arrange(hall, shot)
	var changing := shot.contains("_into-")
	if changing and (hall.change.swap == null or not hall.change.swap.is_settled()):
		# The last step goes on to true size once it has settled, so the wait starts again.
		_started = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _started < SETTLE_MSEC or not hall.disassembly.is_settled():
		return false
	if not hall.panel.question_block.edit.editable:
		return false
	if shot == "iter_close":
		return _close_up(hall)
	if shot.ends_with("paused"):
		return _paused_pair(hall, shot)
	return true


func _arrange(hall: ExhibitHall, shot: String) -> void:
	# A busy GPU would otherwise photograph a lowered shading rate.
	if hall.resolution != null:
		hall.resolution.queue_free()
	var variant := StringName(shot.get_slice("_", 0))
	if variant != hall.design.id:
		hall.show_variant(variant)
	# README pictures leave out the start-up report: a hidden desktop has no microphone to report well.
	if OS.get_environment("EXHIBIT_CLEAN") == "1":
		for node in hall.find_children("*", "PanelContainer", true, false):
			if node is FeatureBlock:
				node.modulate.a = 0.0
	var state := shot.get_slice("_", 1)
	# <design>_figure is the opening view; <design>_walk_<place> stands there.
	if state == "figure":
		EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.BUILD))
		return
	# <design>_ask_<a key of QUESTIONS>, or <design>_ask_<key>_apart: needs Ollama running, with all-minilm.
	if state == "ask":
		if shot.ends_with("_apart"):
			EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
		var edit := hall.panel.question_block.edit
		edit.text = QUESTIONS[shot.get_slice("_", 2)]
		edit.text_submitted.emit(edit.text)
		return
	# <design>_trace_<stop, from 1>
	if state == "trace":
		for i in int(shot.get_slice("_", 2)) - 1:
			EventBus.emit(MachineEvents.NextStepAsked.new())
		return
	# <design>_startup_<switches on>
	if state == "startup":
		EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.START))
		for i in int(shot.get_slice("_", 2)):
			EventBus.emit(MachineEvents.SwitchAsked.new(i))
		return
	# <design>_present_<part id without "tokamak.">: what asking about a part shows.
	if state == "present":
		EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
		EventBus.emit(MachineEvents.PresentAsked.new(StringName("tokamak." + shot.get_slice("_", 2))))
		return
	# <design>_into-<design>_<steps done>
	if state.begins_with("into-"):
		EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.CHANGE))
		EventBus.emit(MachineEvents.SwapAsked.new(StringName(state.trim_prefix("into-"))))
		for i in int(shot.get_slice("_", 2)):
			EventBus.emit(MachineEvents.NextStepAsked.new())
		return
	if state == "walk":
		var place: String = shot.get_slice("_", 2).to_upper()
		EventBus.emit(MachineEvents.VisitAsked.new(MachineEvents.Place[place]))
		# <design>_walk_<place>_<a key of QUESTIONS> also asks it there.
		if shot.get_slice_count("_") > 3:
			EventBus.emit(AskEvents.QuestionAsked.new(QUESTIONS[shot.get_slice("_", 3)]))
		return
	if state == "build":
		EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.BUILD))
		for i in int(shot.get_slice("_", 2)) - 1:
			EventBus.emit(MachineEvents.NextStepAsked.new())
		return
	EventBus.emit(MachineEvents.ModeAsked.new(MachineEvents.Mode.TAKE_APART))
	if state.begins_with("run-"):
		_show_working(hall, StringName("tokamak." + state.trim_prefix("run-")))
		if shot.ends_with("_whole"):
			EventBus.emit(MachineEvents.CutawayAsked.new(1.0))
	match state:
		"apart":
			EventBus.emit(MachineEvents.SpreadAsked.new(1.0))
		"mid":
			EventBus.emit(MachineEvents.SpreadAsked.new(0.5))
		"assembled":
			EventBus.emit(MachineEvents.PutBackAsked.new())
		"plant":
			EventBus.emit(MachineEvents.PutBackAsked.new())
			EventBus.emit(MachineEvents.PlantAsked.new(true))
		"selected", "blanket":
			var id := &"tokamak.blanket" if shot.ends_with("blanket") else &"tokamak.vessel"
			for part in hall.disassembly.parts():
				if part.id == id:
					part.activate()


# Out and back again, which leaves the part selected and home.
func _show_working(hall: ExhibitHall, id: StringName) -> void:
	for part in hall.disassembly.parts():
		if part.id == id and id != &"tokamak.plasma":
			part.activate()
			part.activate()


# Pauses, keeps one picture and lets screenshot.sh take the second some seconds later.
func _paused_pair(hall: ExhibitHall, shot: String) -> bool:
	if _paused_at < 0:
		_paused_at = Time.get_ticks_msec()
		EventBus.emit(MachineEvents.RunAsked.new(false))
	var waited := Time.get_ticks_msec() - _paused_at
	if _first == null and waited > 1500:
		_first = hall.get_viewport().get_texture().get_image()
		_first.save_png("res://screenshots/%s_first.png" % shot)
	if waited < 6000:
		return false
	var second := hall.get_viewport().get_texture().get_image()
	var metrics := _first.compute_image_metrics(second, false)
	print("PAUSED_PAIR: 4.5 s apart, largest channel difference %d of 255" % int(metrics["max"]))
	return true


func _close_up(hall: ExhibitHall) -> Camera3D:
	var camera := Camera3D.new()
	hall.add_child(camera)
	camera.fov = 40.0
	camera.position = Vector3(-1.0, 3.0, 19.0)
	camera.look_at(Vector3(4.2, -0.8, 3.0))
	camera.h_offset = 1.4
	return camera
