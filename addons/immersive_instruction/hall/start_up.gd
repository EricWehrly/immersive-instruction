class_name StartUp
extends Node
## Starting a tokamak: the switches in their order, how many are on, and what that wakes. Each switch needs
## those before it, so one number says which are on. Add it after MachineAssembly, whose AssemblyChanged it
## answers by taking the plasma away again.

const PLASMA := &"tokamak.plasma"
## `part` lights up when the switch is flipped; `wakes` are the workings drawn from then on. docs/plans/start-up.md
## has the sources.
const SWITCHES: Array[Dictionary] = [
	{"name": "Pump out vessel", "part": &"tokamak.vessel", "wakes": [],
		"says": "The pumps take the air out. Then the walls are baked, and cleaned with a glow discharge."},
	{"name": "Cool magnets", "part": &"tokamak.cryostat", "wakes": [],
		"says": "Liquid helium takes the coils down to about 4 K. At ITER that can take up to 30 days."},
	{"name": "Toroidal field", "part": &"tokamak.magnets.toroidal", "wakes": [&"tokamak.magnets.toroidal"],
		"says": "Current runs in the D-shaped coils and makes a field round the ring."},
	{"name": "Charge solenoid", "part": &"tokamak.magnets.solenoid", "wakes": [&"tokamak.magnets.solenoid"],
		"says": "The central column is charged, ready for the swing that will drive the plasma's current."},
	{"name": "Puff in gas", "part": &"tokamak.vessel", "wakes": [],
		"says": "A little hydrogen fuel goes into the empty vessel."},
	{"name": "Break it down", "part": &"", "wakes": [PLASMA],
		"says": "The solenoid's current swings. In thousandths of a second the gas avalanches into plasma."},
	{"name": "Hold its shape", "part": &"tokamak.magnets.poloidal",
		"wakes": [&"tokamak.magnets.poloidal", &"tokamak.divertor"],
		"says": "The outer coils place the plasma while its current ramps up."},
	{"name": "Heat it", "part": &"tokamak.blanket", "wakes": [&"tokamak.blanket"],
		"says": "Beams and microwaves heat the plasma, and its heat lands in the blanket."},
	{"name": "Open the steam", "part": &"",
		"wakes": [PowerPlantBuilder.COOLANT, PowerPlantBuilder.STEAM, PowerPlantBuilder.TURBINE,
				PowerPlantBuilder.GENERATOR, DemoOutlet.ID],
		"says": "The blanket's heat boils water and the steam turns the turbine. No tokamak has done this yet."},
]

var level := 0

var _disassembly: MachineDisassembly
var _active := false
var _tokamak := true


func _init(disassembly: MachineDisassembly) -> void:
	_disassembly = disassembly


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.SwitchAsked, _on_switch_asked)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.ExhibitShown, _on_exhibit_shown)
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.SwitchAsked, _on_switch_asked)


func _apply(says: String, lit: StringName = &"") -> void:
	var working: Array[StringName] = []
	for i in level:
		working.append_array(SWITCHES[i]["wakes"])
	_disassembly.set_present(PLASMA, PLASMA in working)
	_disassembly.step(0.0)
	EventBus.emit(MachineEvents.PartSpokenOf.new(lit))
	# A design with no start-up keeps its plant running.
	var steam: bool = not _tokamak or level == SWITCHES.size()
	EventBus.emit(MachineEvents.StartUpChanged.new(true, _tokamak, level, says, working, steam))


func _standing() -> String:
	if not _tokamak:
		return "Only the tokamaks have a start-up so far."
	if level == 0:
		return "Flip the switches in order, starting with the pumps."
	if level == SWITCHES.size():
		return "Running. Flip a switch off to take it down."
	return "Next: %s." % SWITCHES[level]["name"]


func _on_exhibit_shown(event: MachineEvents.ExhibitShown) -> void:
	level = 0
	_tokamak = event.design.spec is TokamakSpec


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	var was := _active
	_active = event.mode == MachineEvents.Mode.START
	if _active:
		_apply(_standing())
	elif was:
		EventBus.emit(MachineEvents.PartSpokenOf.new(&""))
		EventBus.emit(MachineEvents.StartUpChanged.new(false, _tokamak, level, "", [] as Array[StringName], true))


func _on_switch_asked(event: MachineEvents.SwitchAsked) -> void:
	if not _active or not _tokamak or event.index < 0 or event.index >= SWITCHES.size():
		return
	var flipped: Dictionary = SWITCHES[event.index]
	if event.index > level:
		_apply("Not yet: %s waits for %s." % [flipped["name"], SWITCHES[level]["name"]])
	elif event.index == level:
		level += 1
		_apply(flipped["says"], flipped["part"])
	else:
		level = event.index
		_apply("%s is off, and everything after it." % flipped["name"])
