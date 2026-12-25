class_name PowerTraceStation
extends RefCounted
## One stop on the way from the socket to the plasma: what to look at and from where, in OrbitCamera's
## terms (radians; yaw 0 is the +Z side, a positive pitch looks down).

var id: StringName
## World space.
var focus: Vector3
var distance: float
var yaw: float
var pitch: float


func camera_position() -> Vector3:
	return focus + Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)) * distance
