class_name ScaleFigure
extends Sprite3D
## The pair of people that shows how big the machine is. Stands on whatever it is a child of, at its own
## origin, and is not there while the visitor is on foot.

const PICTURE := preload("res://addons/immersive_instruction/hall/textures/scale_figure.png")
## What the whole height of the picture stands for.
const HEIGHT_M := 1.81
const ANGLE := deg_to_rad(-38.0)


func _init() -> void:
	texture = PICTURE
	pixel_size = HEIGHT_M / PICTURE.get_height()
	offset = Vector2(0.0, PICTURE.get_height() * 0.5)
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	modulate = Color(0.72, 0.76, 0.82)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _enter_tree() -> void:
	EventBus.subscribe(MachineEvents.VisitChanged, _on_visit_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(MachineEvents.VisitChanged, _on_visit_changed)


## `radius` is the whole machine's horizontal reach from its axis. `size` is for beside a machine that is not
## drawn at its true size.
func stand_by(radius: float, size: float = 1.0) -> void:
	var away := radius + maxf(radius * 0.12, 1.2 * size)
	position = SolidSweep.at_angle(Vector2(away, ExhibitHall.FLOOR_HALF_THICKNESS), ANGLE)
	scale = Vector3.ONE * size


func _on_visit_changed(event: MachineEvents.VisitChanged) -> void:
	visible = not event.on_foot
