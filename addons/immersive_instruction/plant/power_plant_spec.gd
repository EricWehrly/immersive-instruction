class_name PowerPlantSpec
extends RefCounted
## The sizes of the power plant behind the machine, as [value, source] like TokamakSpec's. One plant for
## every design, sized for ITER's heat. Metres. Only the turbine's size is a published figure.

## A second-hand table of a 150 MW turbine's size.
const SST800_URL := "https://enginesphysics.blogspot.com/2025/09/siemens-sst-800.html"

var entries: Dictionary = {}


func _init() -> void:
	_add(SST800_URL, {"turbine_length": 20.0, "turbine_width": 8.5, "turbine_height": 6.0})
	_add(TokamakSpec.ESTIMATED, {
		"steam_generator_height": 20.0, "steam_generator_radius": 2.2, "steam_drum_radius": 2.7,
		"steam_pipe_radius": 0.6, "cable_radius": 0.12,
		# Above the floor, from the reactor room's wall to the steam generators.
		"coolant_hot_height": 5.5, "coolant_cold_height": 2.2,
		"generator_length": 9.0, "generator_radius": 2.7,
		"wall_height": 4.0, "wall_thickness": 1.0,
	})


func num(key: String) -> float:
	return float(entries[key][0])


func source(key: String) -> String:
	return entries[key][1]


func _add(from: String, values: Dictionary) -> void:
	for key: String in values:
		entries[key] = [values[key], from]
