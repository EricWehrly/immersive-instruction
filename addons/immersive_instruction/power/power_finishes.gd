class_name PowerFinishes
extends RefCounted
## The materials of the socket, the monitor and the power plant, one instance of each so that
## repeated things batch. The plant's tell its kinds of thing apart, kept duller than the machine.

var painted: StandardMaterial3D
var trim: StandardMaterial3D
var steel: StandardMaterial3D
var brass: StandardMaterial3D
var ivory: StandardMaterial3D
var rubber: StandardMaterial3D
var glass: StandardMaterial3D
var red: StandardMaterial3D
var vessel: StandardMaterial3D
var coolant_pipe: StandardMaterial3D
var steam_pipe: StandardMaterial3D
var casing: StandardMaterial3D
var pump: StandardMaterial3D
var inside: StandardMaterial3D
var moving: StandardMaterial3D
var concrete: StandardMaterial3D


func _init() -> void:
	painted = _solid(Color(0.16, 0.2, 0.24), 0.35, 0.42)
	trim = _solid(Color(0.045, 0.05, 0.055), 0.2, 0.35)
	steel = _solid(Color(0.55, 0.57, 0.6), 0.9, 0.32)
	brass = _solid(Color(0.72, 0.56, 0.24), 0.95, 0.3)
	ivory = _solid(Color(0.8, 0.77, 0.68), 0.0, 0.35)
	rubber = _solid(Color(0.025, 0.025, 0.028), 0.0, 0.55)
	glass = _solid(Color(0.006, 0.009, 0.012), 0.0, 0.08)
	red = _solid(Color(0.55, 0.05, 0.03), 0.0, 0.4)
	vessel = _solid(Color(0.42, 0.37, 0.29), 0.0, 0.65)
	coolant_pipe = _solid(Color(0.22, 0.32, 0.43), 0.6, 0.45)
	steam_pipe = _solid(Color(0.6, 0.57, 0.52), 0.6, 0.45)
	casing = _solid(Color(0.09, 0.2, 0.17), 0.2, 0.55)
	pump = _solid(Color(0.07, 0.09, 0.11), 0.35, 0.5)
	inside = _solid(Color(0.11, 0.113, 0.12), 0.0, 0.95)
	moving = _solid(Color(0.4, 0.41, 0.43), 0.25, 0.7)
	concrete = _solid(Color(0.12, 0.12, 0.125), 0.0, 1.0)


static func _solid(tint: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metal
	material.roughness = rough
	return material
