class_name PartWorking
extends Node3D
## A drawing of what one machine part does: the part's id, a one-line caption and the meshes that move.

var part_id: StringName
var caption: String
## Parts that must be in place too, or there is nothing for this one to do.
var needs: Array[StringName] = []
## What it is drawn on when that is no part of the machine: it is drawn only while that is visible.
var drawn_on: Node3D
## 0 not drawn, 1 fully drawn.
var strength := 1.0

var _cut: Array[GeometryInstance3D] = []


static func make(of_part: StringName, says: String) -> PartWorking:
	var working := PartWorking.new()
	working.part_id = of_part
	working.caption = says
	working.name = String(of_part).replace(".", "_")
	return working


## `cut` marks what a cutaway view leaves out, as it leaves out the metal it is drawn on.
func add_drawing(drawing: GeometryInstance3D, cut: bool = false) -> void:
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawing)
	if cut:
		_cut.append(drawing)


func drawings() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for child in get_children():
		out.append(child)
	return out


func set_cutaway(on: bool) -> void:
	for drawing in _cut:
		drawing.visible = not on


func set_strength(value: float) -> void:
	strength = value
	visible = value > 0.0
	for drawing in drawings():
		drawing.set_instance_shader_parameter(&"fade", value)
