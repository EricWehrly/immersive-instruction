class_name DemoOutlet
extends Node3D
## The socket a visitor can believe in: a post with an American socket at true size, the joule
## monitor's plug in it and the lead between them. The plug comes out and goes back, and the monitor
## is dead while it is out. Origin on the floor between post and monitor, facing +Z.

const ID := &"power.outlet"
const POST_X := -0.56
const MONITOR_X := 0.16
const POST_HEIGHT := 1.14
const SOCKET_HEIGHT := 0.98
## The front of the faceplate, local to this node.
const PLATE_FRONT := 0.048
const BLADE_LENGTH := 0.0165
## Seconds for the plug to come out or go back.
const PLUG_SECONDS := 0.9
const PULL_OUT := 0.075
const DROP := 0.13
const LEAD_LENGTH := 1.3

var monitor: JouleMonitor
## Plugged in and live. Raise PowerSupplyRequested with this device's parent to make the socket dead.
var device: PoweredDevice

var _part: InteractiveViewerPart
var _plug: Node3D
var _lead: VerletRopeMesh
## 0 home in the socket, 1 resting on the hook.
var _out := 0.0
var _wanted := 0.0


func _init(finishes: PowerFinishes = null) -> void:
	name = "DemoOutlet"
	var made := finishes if finishes != null else PowerFinishes.new()
	_part = InteractiveViewerPart.new()
	_part.name = "power_outlet"
	_part.id = ID
	_part.monitoring = false
	_part.collision_mask = 0
	add_child(_part)
	_build_post(made)
	_build_socket(made)
	_build_plug(made)
	monitor = JouleMonitor.new(made)
	monitor.position.x = MONITOR_X
	add_child(monitor)
	var rope := VerletRope.new(18, LEAD_LENGTH)
	rope.collision_mask = 0
	_lead = VerletRopeMesh.new(rope, 0.0055, made.rubber)
	_lead.name = "lead"
	add_child(_lead)
	device = PoweredDevice.new()
	device.name = "device"
	add_child(device)
	_add_shape(Vector3(0.2, POST_HEIGHT, 0.16), Vector3(POST_X, POST_HEIGHT * 0.5, 0.0))
	_add_shape(JouleMonitor.CASE_SIZE, Vector3(MONITOR_X, JouleMonitor.CASE_HEIGHT, 0.0))


func _ready() -> void:
	set_notify_transform(true)


func _enter_tree() -> void:
	EventBus.subscribe(PowerChanged, _on_power_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(PowerChanged, _on_power_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		set_physics_process(true)


func set_plugged(on: bool, at_once: bool = false) -> void:
	var wanted := 0.0 if on else 1.0
	if wanted == _wanted and not at_once:
		return
	if not at_once and not on and _out == 0.0:
		_raise(WorldInteraction.OPEN)
	_wanted = wanted
	if at_once:
		_out = wanted
		_place_plug()
	set_physics_process(true)


func is_plugged() -> bool:
	return _wanted == 0.0


func _physics_process(delta: float) -> void:
	var moving := _out != _wanted
	if moving:
		_out = move_toward(_out, _wanted, delta / PLUG_SECONDS)
		_place_plug()
		if _out == 0.0:
			_raise(WorldInteraction.CLOSE)
	_lead.rope.pin_start(to_global(_plug.position + Vector3(0.0, 0.0, 0.052)))
	_lead.rope.pin_end(to_global(monitor.position + monitor.inlet_point()))
	if not _lead.advance(delta) and not moving:
		set_physics_process(false)


## Straight out first, then down onto the hook, eased on each leg.
func _place_plug() -> void:
	var pull := smoothstep(0.0, 1.0, clampf(_out * 2.0, 0.0, 1.0))
	var drop := smoothstep(0.0, 1.0, clampf(_out * 2.0 - 1.0, 0.0, 1.0))
	_plug.position = Vector3(POST_X, SOCKET_HEIGHT - 0.019 - DROP * drop, PLATE_FRONT + PULL_OUT * pull)
	device.plugged_in = _out == 0.0


func _raise(action: StringName) -> void:
	var at := to_global(_plug.position) if is_inside_tree() else transform * _plug.position
	EventBus.emit(WorldInteraction.new(action, _plug, at, 0.6))


func _on_power_changed(event: PowerChanged) -> void:
	if event.device == device:
		monitor.set_live(device.powered)


func _build_post(finishes: PowerFinishes) -> void:
	var post := SolidShapes.group("post", _part)
	post.position.x = POST_X
	SolidShapes.place(post, "base", SolidShapes.bevel_box(Vector3(0.3, 0.03, 0.3), 0.01), finishes.painted,
			Vector3(0.0, 0.015, 0.0))
	var bolt := SolidShapes.cylinder(0.012, 0.012, 0.003, 6)
	for x: float in [-0.11, 0.11]:
		for z: float in [-0.11, 0.11]:
			SolidShapes.place(post, "bolt_%d_%d" % [roundi(x * 100.0), roundi(z * 100.0)], bolt, finishes.steel,
					Vector3(x, 0.028, z))
	SolidShapes.place(post, "column", SolidShapes.bevel_box(Vector3(0.11, POST_HEIGHT - 0.04, 0.08), 0.012),
			finishes.painted, Vector3(0.0, POST_HEIGHT * 0.5, 0.0))
	SolidShapes.place(post, "cap", SolidShapes.bevel_box(Vector3(0.13, 0.025, 0.1), 0.008), finishes.steel,
			Vector3(0.0, POST_HEIGHT - 0.01, 0.0))


func _build_socket(finishes: PowerFinishes) -> void:
	var socket := SolidShapes.group("socket", _part)
	socket.position = Vector3(POST_X, SOCKET_HEIGHT, 0.0)
	SolidShapes.place(socket, "faceplate", SolidShapes.bevel_box(Vector3(0.07, 0.114, 0.008), 0.003),
			finishes.ivory, Vector3(0.0, 0.0, PLATE_FRONT - 0.004))
	var forward := Basis(Vector3.RIGHT, PI * 0.5)
	var face := SolidShapes.cylinder(0.0172, 0.003, 0.001)
	var blade_slot := SolidShapes.bevel_box(Vector3(0.0022, 0.0085, 0.001), 0.0003)
	var earth_hole := SolidShapes.cylinder(0.0027, 0.001, 0.0002, 12)
	for which in 2:
		var y := 0.019 if which == 1 else -0.019
		var receptacle := SolidShapes.group("receptacle_%d" % which, socket)
		receptacle.position = Vector3(0.0, y, PLATE_FRONT)
		SolidShapes.place(receptacle, "face", face, finishes.ivory, Vector3(0.0, 0.0, -0.001), forward)
		for side: float in [-1.0, 1.0]:
			SolidShapes.place(receptacle, "slot_%d" % int(side), blade_slot, finishes.trim,
					Vector3(side * 0.00635, 0.003, 0.0022))
		SolidShapes.place(receptacle, "earth", earth_hole, finishes.trim, Vector3(0.0, -0.008, 0.0012), forward)
	SolidShapes.place(socket, "screw", SolidShapes.cylinder(0.0036, 0.0016, 0.0005, 12), finishes.steel,
			Vector3(0.0, 0.0, PLATE_FRONT), forward)
	# What the plug rests on while it is out.
	SolidShapes.place(socket, "hook", SolidShapes.bevel_box(Vector3(0.044, 0.006, 0.1), 0.002), finishes.steel,
			Vector3(0.0, -DROP - 0.019 - 0.021, 0.085))
	SolidShapes.place(socket, "hook_lip", SolidShapes.bevel_box(Vector3(0.044, 0.018, 0.006), 0.002),
			finishes.steel, Vector3(0.0, -DROP - 0.019 - 0.015, 0.135))


## Origin where the blades leave the plug's face; the blades point back, into the socket.
func _build_plug(finishes: PowerFinishes) -> void:
	_plug = SolidShapes.group("plug", _part)
	var forward := Basis(Vector3.RIGHT, PI * 0.5)
	SolidShapes.place(_plug, "body", SolidShapes.cylinder(0.018, 0.032, 0.005), finishes.rubber,
			Vector3(0.0, 0.0, 0.0005), forward)
	SolidShapes.place(_plug, "strain_relief", SolidShapes.cylinder(0.0095, 0.022, 0.004), finishes.rubber,
			Vector3(0.0, 0.0, 0.03), forward)
	var blade := SolidShapes.bevel_box(Vector3(0.0015, 0.0064, BLADE_LENGTH), 0.0004)
	for side: float in [-1.0, 1.0]:
		SolidShapes.place(_plug, "blade_%d" % int(side), blade, finishes.brass,
				Vector3(side * 0.00635, 0.003, -BLADE_LENGTH * 0.5))
	SolidShapes.place(_plug, "earth_pin", SolidShapes.cylinder(0.0024, BLADE_LENGTH, 0.0012, 12), finishes.brass,
			Vector3(0.0, -0.008, -BLADE_LENGTH), forward)
	_place_plug_home()


func _place_plug_home() -> void:
	_plug.position = Vector3(POST_X, SOCKET_HEIGHT - 0.019, PLATE_FRONT)


func _add_shape(size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = at
	_part.add_child(collider)
