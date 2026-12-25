class_name JouleMonitor
extends Node3D
## A bench instrument on a stand that counts energy: which source, how much it makes or holds, and a
## running count. Origin on the floor under the stand, screen facing +Z. It has no clock of its own:
## `advance` is driven by the machine's, so that it stops when the machine does.

## Seconds on screen for something that only holds energy to be counted out.
const FILL_SECONDS := 6.0
const UNITS: Array[String] = ["J", "kJ", "MJ", "GJ", "TJ"]
const CASE_SIZE := Vector3(0.64, 0.48, 0.16)
const CASE_HEIGHT := 1.28
const SCREEN_SIZE := Vector2(0.58, 0.38)
const PIXEL := 0.0006
const LIT := Color(1.0, 0.55, 0.12)
const GHOST := Color(0.05, 0.028, 0.01)

var source: EnergySource
var count_joules := 0.0
var live := true

var _screen: Node3D
var _title: Label3D
var _rate_digits: SegmentDigits3D
var _rate_unit: Label3D
var _count_digits: SegmentDigits3D
var _count_unit: Label3D
var _note: Label3D


func _init(finishes: PowerFinishes = null) -> void:
	name = "JouleMonitor"
	var made := finishes if finishes != null else PowerFinishes.new()
	_build_stand(made)
	_build_case(made)
	_build_screen(made)
	_refresh()


func show_source(wanted: EnergySource) -> void:
	if source != null and source.id != wanted.id:
		Sfx.play(&"power.monitor.source_change", {"position": screen_point()})
	source = wanted
	count_joules = 0.0
	_refresh()


func advance(delta: float) -> void:
	if not live or source == null or delta <= 0.0:
		return
	if not source.holds:
		count_joules += source.joules * delta
	elif count_joules < source.joules:
		count_joules = minf(count_joules + source.joules / FILL_SECONDS * delta, source.joules)
		if count_joules >= source.joules:
			Sfx.play(&"power.monitor.full", {"position": screen_point()})
	_refresh()


func reset_count() -> void:
	count_joules = 0.0
	_refresh()


## A dead monitor shows nothing and counts nothing; its count is kept.
func set_live(on: bool) -> void:
	live = on
	_refresh()


## The middle of the screen, in world space (local to this node's parents while it is out of the tree).
func screen_point() -> Vector3:
	var local := Vector3(0.0, CASE_HEIGHT + _screen.position.y, CASE_SIZE.z * 0.5)
	return to_global(local) if is_inside_tree() else transform * local


## Where the lead goes in, local to this node.
func inlet_point() -> Vector3:
	return Vector3(-0.22, CASE_HEIGHT - CASE_SIZE.y * 0.5, -0.02)


## A whole number and its unit, for a display of four digits with no decimal point.
static func reading(joules: float) -> Array:
	var value := joules
	var unit := 0
	while value >= 9999.5 and unit < UNITS.size() - 1:
		value /= 1000.0
		unit += 1
	return [str(mini(roundi(value), 9999)), UNITS[unit]]


func _refresh() -> void:
	var on := live and source != null
	for label: Label3D in [_title, _rate_unit, _count_unit, _note]:
		label.visible = on
	if not on:
		_rate_digits.blank()
		_count_digits.blank()
		return
	var total := reading(source.joules)
	var counted := reading(count_joules)
	var full := source.holds and count_joules >= source.joules
	_title.text = source.title
	_rate_digits.show_reading(total[0], false)
	_rate_unit.text = "%s in all" % total[1] if source.holds else "%s each second" % total[1]
	_count_digits.show_reading(counted[0], false)
	_count_unit.text = "%s counted: that is all" % counted[1] if full else "%s so far" % counted[1]
	var note := source.line
	if source.holds:
		note = "%s %s" % [source.line, source.match_line()]
	_note.text = note


func _build_stand(finishes: PowerFinishes) -> void:
	var stand := SolidShapes.group("stand", self)
	var top := CASE_HEIGHT - CASE_SIZE.y * 0.5
	SolidShapes.place(stand, "base", SolidShapes.bevel_box(Vector3(0.42, 0.035, 0.34), 0.012), finishes.painted,
			Vector3(0.0, 0.0175, 0.0))
	SolidShapes.place(stand, "column", SolidShapes.cylinder(0.028, top - 0.055, 0.004), finishes.steel, Vector3(0.0, 0.035, -0.02))
	SolidShapes.place(stand, "collar", SolidShapes.cylinder(0.042, 0.05, 0.008), finishes.painted, Vector3(0.0, 0.035, -0.02))
	SolidShapes.place(stand, "tray", SolidShapes.bevel_box(Vector3(0.44, 0.02, 0.18), 0.006), finishes.steel,
			Vector3(0.0, top - 0.01, 0.0))


func _build_case(finishes: PowerFinishes) -> void:
	var case := SolidShapes.group("case", self)
	case.position.y = CASE_HEIGHT
	var front := CASE_SIZE.z * 0.5
	SolidShapes.place(case, "shell", SolidShapes.bevel_box(CASE_SIZE, 0.022), finishes.painted, Vector3.ZERO)
	var knob := SolidShapes.cylinder(0.017, 0.022, 0.005)
	var forward := Basis(Vector3.RIGHT, PI * 0.5)
	for x: float in [0.16, 0.215]:
		SolidShapes.place(case, "knob_%d" % roundi(x * 1000.0), knob, finishes.trim, Vector3(x, -0.207, front - 0.004), forward)
	SolidShapes.place(case, "reset_button", SolidShapes.cylinder(0.012, 0.016, 0.004), finishes.red,
			Vector3(0.265, -0.207, front - 0.004), forward)
	var slot := SolidShapes.bevel_box(Vector3(0.006, 0.2, 0.008), 0.002)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			SolidShapes.place(case, "vent_%d_%d" % [int(side), i], slot, finishes.trim,
					Vector3(side * (CASE_SIZE.x * 0.5 - 0.001), 0.01, -0.04 + 0.02 * i))
	var grip := SolidShapes.rounded_path(PackedVector3Array([Vector3(-0.14, 0.23, 0.0), Vector3(-0.14, 0.285, 0.0),
			Vector3(0.14, 0.285, 0.0), Vector3(0.14, 0.23, 0.0)]), 0.035)
	SolidShapes.place(case, "handle", SolidShapes.tube(grip, 0.01), finishes.steel, Vector3.ZERO)


func _build_screen(finishes: PowerFinishes) -> void:
	var case := get_node("case")
	_screen = SolidShapes.group("screen", case)
	_screen.position.y = 0.028
	var front := CASE_SIZE.z * 0.5
	SolidShapes.place(_screen, "bezel", SolidShapes.bevel_box(Vector3(SCREEN_SIZE.x + 0.028, SCREEN_SIZE.y + 0.028, 0.012), 0.004),
			finishes.trim, Vector3(0.0, 0.0, front))
	SolidShapes.place(_screen, "glass", SolidShapes.bevel_box(Vector3(SCREEN_SIZE.x, SCREEN_SIZE.y, 0.008), 0.002),
			finishes.glass, Vector3(0.0, 0.0, front + 0.0045))
	var face := front + 0.01
	_title = _label("title", Vector3(0.0, 0.142, face), 50, Color(0.92, 0.94, 0.96))
	_rate_digits = _digits("rate_digits", Vector3(-0.14, 0.058, face))
	_rate_unit = _label("rate_unit", Vector3(-0.015, 0.058, face), 42, LIT, HORIZONTAL_ALIGNMENT_LEFT)
	_count_digits = _digits("count_digits", Vector3(-0.14, -0.032, face))
	_count_unit = _label("count_unit", Vector3(-0.015, -0.032, face), 42, LIT, HORIZONTAL_ALIGNMENT_LEFT)
	_note = _label("note", Vector3(0.0, -0.128, face), 34, Color(0.72, 0.77, 0.82))


func _digits(node_name: String, at: Vector3) -> SegmentDigits3D:
	var digits := SegmentDigits3D.new()
	digits.name = node_name
	digits.digit_size = Vector2(0.038, 0.066)
	digits.digit_gap = 0.012
	digits.thickness = 0.008
	digits.lit_color = LIT
	digits.ghost_color = GHOST
	digits.position = at
	_screen.add_child(digits)
	return digits


func _label(node_name: String, at: Vector3, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.position = at
	label.pixel_size = PIXEL
	label.font_size = font_size
	label.outline_size = 0
	label.modulate = color
	label.horizontal_alignment = align
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var room := SCREEN_SIZE.x - 0.03
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		room = SCREEN_SIZE.x * 0.5 - 0.01
	label.width = room / PIXEL
	_screen.add_child(label)
	return label
