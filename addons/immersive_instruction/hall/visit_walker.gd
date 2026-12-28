class_name VisitWalker
extends FirstPersonWalker
## The toolkit's walker, able to leave the ground: in the air it flies where it looks, at human size, and
## passes through everything.

var grounded := false
## Feet never go under this in the air.
var lowest := 0.0


func _physics_process(delta: float) -> void:
	if grounded:
		super(delta)
		return
	var typing := FreeFlyCamera.is_typing(get_viewport())
	var axes := Vector3.ZERO
	if not typing:
		axes = FreeFlyCamera.movement_axes(
				Input.is_physical_key_pressed(KEY_D), Input.is_physical_key_pressed(KEY_A),
				Input.is_physical_key_pressed(KEY_E), Input.is_physical_key_pressed(KEY_Q),
				Input.is_physical_key_pressed(KEY_S), Input.is_physical_key_pressed(KEY_W))
	fly(axes, not typing and Input.is_physical_key_pressed(KEY_SHIFT), delta)


## One physics step in the air. `axes` is x right, y up (in the world), z back (along the look).
func fly(axes: Vector3, fast: bool, delta: float) -> void:
	# Stands up without asking for headroom: nothing is in the way of a ghost.
	if _crouch > 0.0:
		_crouch_before = _crouch
		_crouch = move_toward(_crouch, 0.0, delta / CROUCH_SECONDS)
		_fit_capsule()
	else:
		_crouch_before = 0.0
	var wanted := Basis.from_euler(Vector3(_pitch, _yaw, 0.0)) * Vector3(axes.x, 0.0, axes.z) + Vector3.UP * axes.y
	var speed := RUN_SPEED if fast else WALK_SPEED
	velocity = velocity.move_toward(wanted.limit_length(1.0) * speed, ACCELERATION * delta)
	global_position += velocity * delta
	global_position.y = maxf(global_position.y, lowest)
