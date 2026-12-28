class_name PowerPlantDisplay
extends Node3D
## The power plant and the socket round the machine on show: each design brings its own plant, shown or
## hidden, with the shaft and the monitor driven by the machine's clock.

## A real shaft turns 50 or 60 times a second, which would only be a blur.
const SHAFT_TURNS_PER_SECOND := 0.4

## The one that stands.
var plant: PowerPlant
var outlet: DemoOutlet
var spec := PowerPlantSpec.new()
var is_shown := false

## The design's own plant, unseen while a wider one stands in for it.
var _own: PowerPlant
var _clock: MachineClock
var _finishes := PowerFinishes.new()
var _clock_time := 0.0
var _mode := MachineEvents.Mode.TRACE
var _on_foot := false
## What the visitor's own switch says, for the modes in which it counts.
var _switched_on := false
## A start-up that has not opened the steam yet: nothing turns.
var _steam_held := false


func _init(clock: MachineClock) -> void:
	_clock = clock
	outlet = DemoOutlet.new(_finishes)
	add_child(outlet)


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.subscribe(MachineEvents.PlantAsked, _on_plant_asked)
	EventBus.subscribe(MachineEvents.SourceAsked, _on_source_asked)
	EventBus.subscribe(MachineEvents.StartUpChanged, _on_start_up_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.unsubscribe(MachineEvents.PlantAsked, _on_plant_asked)
	EventBus.unsubscribe(MachineEvents.SourceAsked, _on_source_asked)
	EventBus.unsubscribe(MachineEvents.StartUpChanged, _on_start_up_changed)


## `radius` and `floor_height` are the whole, assembled machine's; its pipes end at `ports`. Safe on a
## worker thread.
func build_plant(radius: float, ports: CoolantPorts, floor_height: float) -> PowerPlant:
	return PowerPlantBuilder.build(spec, radius, floor_height, ports, _finishes)


## The monitor starts on what this design would put out.
func set_machine(variant: StringName, its_plant: PowerPlant) -> void:
	put_own_back()
	if plant != null:
		_take_down()
	add_child(its_plant)
	_use(its_plant)
	# Nobody turned the monitor to something else, so it does not click.
	outlet.monitor.source = null
	show_source(variant)


## Puts a plant with more room in the middle in place of the design's own, until put_own_back().
func stand_in(wider: PowerPlant) -> void:
	put_own_back()
	_own = plant
	_own.visible = false
	_own.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(wider)
	_use(wider)


func put_own_back() -> void:
	if _own == null:
		return
	_take_down()
	_own.visible = true
	_own.process_mode = Node.PROCESS_MODE_INHERIT
	_use(_own)
	_own = null


func _take_down() -> void:
	remove_child(plant)
	plant.queue_free()


func _use(standing: PowerPlant) -> void:
	plant = standing
	outlet.position = plant.outlet_position
	_show_steam()
	_clock_time = _clock.time


func show_source(id: StringName) -> void:
	outlet.monitor.show_source(EnergySource.by_id(id))
	EventBus.emit(MachineEvents.SourceChanged.new(id))


func _process(_delta: float) -> void:
	step()


## Moves everything on by what the clock has moved since the last step.
func step() -> void:
	var passed := fposmod(_clock.time - _clock_time, MachineClock.LOOP_SECONDS)
	_clock_time = _clock.time
	if passed > 0.0 and not _steam_held:
		plant.shaft.rotate_x(TAU * SHAFT_TURNS_PER_SECOND * passed)
		outlet.monitor.advance(passed)


func _update() -> void:
	is_shown = _mode in [MachineEvents.Mode.TRACE, MachineEvents.Mode.START] or _on_foot or _switched_on
	visible = is_shown
	# Disabling also takes the click shapes out of the physics space, which hiding does not.
	process_mode = Node.PROCESS_MODE_INHERIT if is_shown else Node.PROCESS_MODE_DISABLED
	_clock_time = _clock.time
	EventBus.emit(MachineEvents.PlantChanged.new(is_shown))


func _show_steam() -> void:
	for stream in plant.steam:
		stream.visible = not _steam_held


func _on_start_up_changed(event: MachineEvents.StartUpChanged) -> void:
	_steam_held = event.active and not event.steam
	_show_steam()


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	_mode = event.mode
	_update()


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	_on_foot = event.on_foot
	_update()


func _on_plant_asked(event: MachineEvents.PlantAsked) -> void:
	_switched_on = event.on
	_update()


func _on_source_asked(event: MachineEvents.SourceAsked) -> void:
	show_source(event.id)
