class_name MachineSounds
extends Node
## Which sound cue each thing in the hall plays: a loop for whatever is drawn running, stopped while the
## machine is paused, and one-shots as parts leave and come home. Sounds are picked in sfx_cues.json.

## By PartWorking.part_id. The socket is silent: its monitor has cues of its own.
const LOOPS: Dictionary[StringName, StringName] = {
	&"tokamak.plasma": &"plasma.run",
	&"tokamak.magnets.toroidal": &"magnets.run",
	&"tokamak.magnets.solenoid": &"magnets.run",
	&"tokamak.magnets.poloidal": &"magnets.run",
	&"fission.water": &"coolant.run",
	PowerPlantBuilder.COOLANT: &"coolant.run",
	PowerPlantBuilder.STEAM: &"steam.run",
	PowerPlantBuilder.TURBINE: &"turbine.run",
	PowerPlantBuilder.GENERATOR: &"generator.run",
}
const PLASMA := &"tokamak.plasma"

var _display: PowerPlantDisplay
var _running := true
var _drawn: Array[StringName] = []
var _voices: Dictionary[StringName, SfxVoice] = {}


func _init(display: PowerPlantDisplay) -> void:
	_display = display


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.WorkingsChanged, _on_workings_changed)
	EventBus.subscribe(MachineEvents.RunChanged, _on_run_changed)
	EventBus.subscribe(MachineEvents.PartMoved, _on_part_moved)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.WorkingsChanged, _on_workings_changed)
	EventBus.unsubscribe(MachineEvents.RunChanged, _on_run_changed)
	EventBus.unsubscribe(MachineEvents.PartMoved, _on_part_moved)
	_drawn.clear()
	_update()


## The loops that should be heard now.
func playing() -> Array[StringName]:
	return _voices.keys()


func _update() -> void:
	var wanted: Dictionary[StringName, StringName] = {}
	if _running:
		for id in _drawn:
			if LOOPS.has(id):
				wanted[LOOPS[id]] = id
	for cue: StringName in _voices.keys():
		if not wanted.has(cue):
			_voices[cue].stop()
			_voices.erase(cue)
	for cue in wanted:
		if not _voices.has(cue):
			_voices[cue] = Sfx.play(cue, {"position": _place_of(wanted[cue])})


# Every machine part's own origin is the machine's middle, which is where its sound belongs.
func _place_of(id: StringName) -> Vector3:
	var plant := _display.plant
	return plant.to_global(plant.bounds_of(id).get_center()) if plant.boxes.has(id) else _display.global_position


func _on_workings_changed(event: MachineEvents.WorkingsChanged) -> void:
	_drawn = event.ids
	_update()


func _on_run_changed(event: MachineEvents.RunChanged) -> void:
	if event.running == _running:
		return
	_running = event.running
	if PLASMA in _drawn:
		var at := {"position": _display.global_position}
		if _running:
			Sfx.play(&"plasma.shot.start", at)
		else:
			Sfx.play(&"plasma.shot.end", at)
	_update()


func _on_part_moved(event: MachineEvents.PartMoved) -> void:
	var at := {"position": event.part.global_position}
	if event.home:
		Sfx.play(&"machine.part.seat", at)
	else:
		Sfx.play(&"machine.part.out", at)
