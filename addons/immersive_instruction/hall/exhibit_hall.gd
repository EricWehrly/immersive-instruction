class_name ExhibitHall
extends Node3D
## The room: light, floor, camera framing, and which exhibit is on show.

const VIEWER := preload("res://addons/edub_toolkit/interactive_viewer/interactive_viewer.tscn")
const SKY := preload("res://addons/immersive_instruction/hall/shaders/hall_sky.gdshader")
const HIGHLIGHT := preload("res://addons/immersive_instruction/hall/shaders/part_highlight.gdshader")

const FIELD_OF_VIEW := 40.0
const START_YAW := 0.45
const START_PITCH_DEG := 22.0
const FRAME_MARGIN := 1.05
## Extra room round a part shown on its own, which up close would otherwise touch the window's edges.
const PRESENT_MARGIN := 1.2
const FRAME_RATE := 4.0
const FLOOR_RADIUS := 600.0
## The floor is a thin disc and its node sits this far under its top.
const FLOOR_HALF_THICKNESS := 0.005
const ZOOM_LIMITS := Vector2(0.1, 2.5)

@export var start_variant: StringName = &"iter"

var viewer: InteractiveViewer
var disassembly: MachineDisassembly
var assembly: MachineAssembly
var panel: ExhibitPanel
var visit: MachineVisit
var figure: ScaleFigure
var design: MachineDesign
var machine: Node3D
var resolution: DynamicResolutionController
var workings: MachineWorkings
var plant: PowerPlantDisplay
var tour: PowerTour
var change: MachineChange

var _floor: MeshInstance3D
var _key: DirectionalLight3D
var _rim: DirectionalLight3D
var _fill: DirectionalLight3D
var _bounds := AABB()
var _boxes: Array[AABB] = []
var _fit_distance := 10.0
var _fit_height := 0.0
var _fit_ease := MotionEase.new()
var _height_ease := MotionEase.new()
var _zoom := 1.0
var _set_distance := 10.0
var _snap_frame := true
var _boxes_stale := false
## The underside of the whole machine, so that the floor does not rise while parts are missing.
var _base_height := 0.0
var _floor_ease := MotionEase.new()
## How far the whole machine reaches from its axis.
var _reach := 0.0
var _floor_outside := 0.0
var _on_foot := false
## The part the camera frames by itself, empty when it frames the machine.
var _presented := &""
var _yard := MachineYard.new()
var _plant_yard := MachineYard.new()
## The mode the design being built arrives in, -1 for the one now.
var _arrival_mode := -1


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.VariantAsked, _on_variant_asked)
	EventBus.subscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.subscribe(MachineEvents.PartPresented, _on_part_presented)
	EventBus.subscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.subscribe(MachineEvents.SwapChanged, _on_swap_changed)
	EventBus.subscribe(MachineEvents.StartUpChanged, _on_start_up_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.VariantAsked, _on_variant_asked)
	EventBus.unsubscribe(MachineEvents.PartChosen, _on_part_chosen)
	EventBus.unsubscribe(MachineEvents.PartPresented, _on_part_presented)
	EventBus.unsubscribe(MachineEvents.AssemblyChanged, _on_assembly_changed)
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)
	EventBus.unsubscribe(MachineEvents.SwapChanged, _on_swap_changed)
	EventBus.unsubscribe(MachineEvents.StartUpChanged, _on_start_up_changed)
	_yard.close()
	_plant_yard.close()


func _ready() -> void:
	# Everything here moves in _process, so physics interpolation would only fight it.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_room()
	viewer = VIEWER.instantiate()
	(viewer.get_node("Lighting") as PreviewLightingRig).lighting_scene = null
	add_child(viewer)
	viewer.camera.fov = FIELD_OF_VIEW
	viewer.camera.far = 2000.0
	viewer.camera_rig.yaw = START_YAW
	viewer.camera_rig.pitch = deg_to_rad(START_PITCH_DEG)
	var highlight := ShaderMaterial.new()
	highlight.shader = HIGHLIGHT
	disassembly = MachineDisassembly.new(highlight)
	add_child(disassembly)
	assembly = MachineAssembly.new(disassembly)
	add_child(assembly)
	add_child(StartUp.new(disassembly))
	add_child(AnswerGuide.new(disassembly))
	var clock := MachineClock.new()
	add_child(clock)
	plant = PowerPlantDisplay.new(clock)
	viewer.subject_anchor.add_child(plant)
	visit = MachineVisit.new(disassembly, plant)
	add_child(visit)
	figure = ScaleFigure.new()
	# The floor moves, and the figure stands on it.
	_floor.add_child(figure)
	panel = ExhibitPanel.new()
	add_child(panel)
	tour = PowerTour.new(viewer.camera_rig, viewer.subject_anchor, disassembly)
	add_child(tour)
	change = MachineChange.new(viewer.subject_anchor, disassembly)
	add_child(change)
	add_child(MachineSounds.new(plant))
	add_child(WorldInteractionSfx.new())
	add_child(QuestionDesk.new())
	add_child(MachinePointer.new())
	add_child(Narrator.new())
	if WhisperServer.available():
		add_child(TalkInput.new())
	add_child(FeatureCheck.new())
	workings = MachineWorkings.new()
	viewer.subject_anchor.add_child(workings)
	if ProjectSettings.get_setting("edub_toolkit/dynamic_resolution/enabled", false):
		resolution = DynamicResolutionController.new()
		add_child(resolution)
	show_variant(start_variant)


## Builds a design and shows it at once, which stops the picture; VariantAsked builds it alongside.
func show_variant(wanted: StringName) -> void:
	_yard.call_off()
	_show(BuiltExhibit.make(wanted, plant))


func _show(built: BuiltExhibit) -> void:
	visit.end()
	_plant_yard.call_off()
	if machine != null:
		viewer.subject_anchor.remove_child(machine)
		machine.queue_free()
	design = built.design
	machine = built.machine
	var its_plant := built.plant
	var drawings := built.drawings
	var whole := built.whole
	built.hand_over()
	built.free()
	viewer.subject_anchor.add_child(machine)
	change.set_machine(machine, design)
	var parts: Array[MachinePart] = []
	for child in machine.get_children():
		parts.append(child)
	EventBus.emit(MachineEvents.ExhibitShown.new(design))
	disassembly.set_machine(parts, MachineDisassembly.CUT_FRONT)
	_bounds = whole
	_base_height = whole.position.y
	_reach = MachinePart.reach_of(whole)
	visit.set_machine(design.spec as TokamakSpec, BuiltExhibit.floor_under(_base_height, whole.size.y), _reach)
	figure.stand_by(_reach)
	plant.set_machine(design.id, its_plant)
	tour.set_machine(its_plant, plant.outlet, machine, design)
	workings.set_machine(drawings, disassembly)
	_set_floor(visit.floor_height)
	assembly.set_machine(design.order)
	_show_working(disassembly.selected)
	_zoom = 1.0
	_snap_frame = true
	frame(0.0)


## Keeps the whole machine in the part of the window the panel leaves free, unless the tour has the camera.
func frame(delta: float) -> void:
	var rig := viewer.camera_rig
	if tour.tracing:
		tour.step(delta)
		_set_floor(visit.floor_height)
		_follow_camera()
		# Whatever comes after the tour starts from a fresh fit.
		_snap_frame = true
		return
	var swap := change.swap
	if swap != null:
		figure.stand_by(swap.shown_reach(), swap.person_scale())
	if _snap_frame or _boxes_stale or not disassembly.is_settled():
		_boxes = swap.boxes() if swap != null else disassembly.boxes()
		_bounds = _merged(_boxes)
		if _presented != &"":
			_boxes = disassembly.boxes(_presented)
		_boxes_stale = false
	var window := get_viewport().get_visible_rect().size
	var aspect := maxf(window.x - ExhibitPanel.WIDTH, 1.0) / maxf(window.y, 1.0)
	var height := _merged(_boxes).get_center().y
	var distance := _distance_for(height, rig.pitch, aspect)
	if _presented != &"":
		distance *= PRESENT_MARGIN
	if _snap_frame:
		_fit_distance = distance
		_fit_height = height
		_fit_ease.reset()
		_height_ease.reset()
	else:
		_fit_distance = _fit_ease.toward(_fit_distance, distance, FRAME_RATE, delta)
		_fit_height = _height_ease.toward(_fit_height, height, FRAME_RATE, delta)
		# The wheel writes follow_distance directly, so a change since last frame is the visitor's zoom.
		if not is_equal_approx(rig.follow_distance, _set_distance):
			_zoom = clampf(_zoom * rig.follow_distance / _set_distance, ZOOM_LIMITS.x, ZOOM_LIMITS.y)
	_set_distance = minf(_fit_distance * _zoom, OrbitCameraDragInput.MAX_FOLLOW_DISTANCE)
	rig.follow_distance = _set_distance
	rig.orbit_height = _fit_height
	var underside := _bounds.position.y if swap != null else minf(_base_height, _bounds.position.y)
	var floor_height := BuiltExhibit.floor_under(underside, _bounds.size.y)
	if _snap_frame:
		rig.snap_to_target()
	# A part that appears waiting below the machine would otherwise drop the floor in one frame.
	if _snap_frame or not (assembly.building or swap != null):
		_floor_ease.reset()
	else:
		floor_height = _floor_ease.toward(_floor.position.y, floor_height, FRAME_RATE, delta)
	_set_floor(floor_height)
	_snap_frame = false
	_follow_camera()


# The plant stands on the floor, which sinks while parts hang below the machine.
func _set_floor(height: float) -> void:
	_floor.position.y = height
	plant.position.y = height - visit.floor_height


# What depends on where the camera stands: its near plane, its shift past the panel, shadows and back light.
func _follow_camera() -> void:
	var rig := viewer.camera_rig
	var camera := viewer.camera
	var away := rig.follow_distance
	camera.near = maxf(away * 0.01, 0.05)
	camera.h_offset = away * tan(deg_to_rad(camera.fov) * 0.5) * ExhibitPanel.WIDTH \
			/ maxf(get_viewport().get_visible_rect().size.y, 1.0)
	_key.directional_shadow_max_distance = away + _bounds.size.length()
	_rim.rotation = Vector3(deg_to_rad(-18.0), rig.yaw + PI - 0.7, 0.0)
	_fill.rotation = Vector3(deg_to_rad(-10.0), rig.yaw + 0.5, 0.0)


static func _merged(boxes: Array[AABB]) -> AABB:
	var out := boxes[0]
	for box in boxes:
		out = out.merge(box)
	return out


# One box round everything would mostly hold air: what goes out sideways stays low, what goes up stays narrow.
func _distance_for(height: float, pitch: float, aspect: float) -> float:
	var out := 0.0
	for box in _boxes:
		var radius := MachinePart.reach_of(box)
		var reach := maxf(absf(box.end.y - height), absf(box.position.y - height))
		# Two crossed boxes make the octagon round a circle, whichever way the camera has turned.
		for half: Vector3 in [Vector3(radius, reach, radius * 0.414), Vector3(radius * 0.414, reach, radius)]:
			out = maxf(out, MeshBoundsCameraFit.fit_distance(
					AABB(-half, half * 2.0), 0.0, pitch, FIELD_OF_VIEW, aspect, FRAME_MARGIN, true))
	return out


func _process(delta: float) -> void:
	var wider := _plant_yard.collect() as PowerPlant
	if wider != null:
		plant.stand_in(wider)
	var built := _yard.collect() as BuiltExhibit
	if built != null:
		if _arrival_mode != -1:
			EventBus.emit(MachineEvents.ModeAsked.new(_arrival_mode as MachineEvents.Mode))
		_show(built)
	if not _on_foot:
		frame(delta)


func _on_variant_asked(event: MachineEvents.VariantAsked) -> void:
	_arrival_mode = event.mode
	if event.variant == design.id:
		_yard.call_off()
	else:
		_yard.ask(event.variant, BuiltExhibit.make.bind(event.variant, plant))


func _on_part_chosen(event: MachineEvents.PartChosen) -> void:
	_show_working(event.id)


func _on_part_presented(event: MachineEvents.PartPresented) -> void:
	_presented = event.id
	_boxes_stale = true
	_zoom = 1.0
	# The wheel is read as a change since the last frame.
	_set_distance = viewer.camera_rig.follow_distance
	if _presented != &"":
		_show_working(_presented)


# With nothing selected, that of the part everything else is there for. Between two designs nothing runs.
func _show_working(part_id: StringName) -> void:
	# While starting up, the switches say what runs.
	if workings == null or assembly.mode == MachineEvents.Mode.START:
		return
	if assembly.mode == MachineEvents.Mode.CHANGE:
		workings.show_for([])
	else:
		workings.show_for([part_id if part_id != &"" else design.heart])


func _on_assembly_changed(event: MachineEvents.AssemblyChanged) -> void:
	_boxes_stale = true
	if event.mode != MachineEvents.Mode.CHANGE:
		figure.stand_by(_reach)
		_plant_yard.call_off()
		plant.put_own_back()


func _on_start_up_changed(event: MachineEvents.StartUpChanged) -> void:
	if event.active:
		workings.show_for(event.working)


func _on_swap_changed(_event: MachineEvents.SwapChanged) -> void:
	_boxes_stale = true
	if change.swap != null:
		_make_room(change.swap.widest_reach())


# The plant stands clear of whatever is on show, and a second design can reach further than the first.
func _make_room(reach: float) -> void:
	if is_equal_approx(reach, plant.plant.machine_radius):
		_plant_yard.call_off()
	else:
		_plant_yard.ask(reach, plant.build_plant.bind(reach, design.ports, visit.floor_height))


# On foot the walker has the view: the outside camera and its rig are left as they were.
func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	if event.on_foot == _on_foot:
		return
	_on_foot = event.on_foot
	viewer.set_process_unhandled_input(not _on_foot)
	if _on_foot:
		_floor_outside = _floor.position.y
		_set_floor(visit.floor_height - FLOOR_HALF_THICKNESS)
		_key.directional_shadow_max_distance = maxf(_bounds.size.length(), 20.0)
	else:
		_set_floor(_floor_outside)
		_boxes_stale = true
		viewer.camera.make_current()


func _build_room() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 1.1
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.1
	environment.ssr_enabled = true
	environment.ssr_max_steps = 32
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	_key = _sun(Color(1.0, 0.94, 0.86), 2.0, Vector3(deg_to_rad(-48.0), deg_to_rad(-20.0), 0.0))
	_key.shadow_enabled = true
	# The camera stands far off, so a near split would cover only empty air.
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.shadow_blur = 1.5
	_rim = _sun(Color(0.45, 0.65, 1.0), 1.3, Vector3.ZERO)
	_fill = _sun(Color(0.8, 0.85, 1.0), 0.35, Vector3.ZERO)

	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.022, 0.025, 0.032)
	ground.metallic = 0.35
	ground.roughness = 0.22
	var plane := CylinderMesh.new()
	plane.top_radius = FLOOR_RADIUS
	plane.bottom_radius = FLOOR_RADIUS
	plane.height = FLOOR_HALF_THICKNESS * 2.0
	plane.radial_segments = 64
	plane.rings = 0
	plane.cap_bottom = false
	_floor = MeshInstance3D.new()
	_floor.mesh = plane
	_floor.material_override = ground
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor)


func _sun(color: Color, energy: float, angles: Vector3) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.rotation = angles
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)
	return light
