class_name PowerPlantWorkings
extends RefCounted
## What flows at each stop of the power plant, as sheaths of running dashes round the plant's own pipes and
## cable. What carries power is a shade of the amber the magnets' currents are drawn in; water going back is blue.

const CURRENT := Color(1.0, 0.74, 0.12)
const STEAM := Color(1.0, 0.86, 0.62)
const HOT_WATER := Color(1.0, 0.46, 0.1)
const RETURN_WATER := Color(0.35, 0.75, 1.0)
const SIDES := 16
## How much wider than its pipe a sheath is, so that its flat sides clear the pipe's.
const CLEARANCE := 1.06


## In the plant's space, one for each stop of the trace that is not in the machine.
static func build(plant: PowerPlant, spec: PowerPlantSpec) -> Array[PartWorking]:
	var cable := [&"cable", spec.num("cable_radius"), 2.5, 9.0, CURRENT]
	var steam := [&"steam", spec.num("steam_pipe_radius"), 6.0, 14.0, STEAM]
	var hot := [&"coolant_out", spec.num("coolant_pipe_radius"), 4.0, 5.0, HOT_WATER]
	var back := [&"coolant_back", spec.num("coolant_pipe_radius"), 4.0, 5.0, RETURN_WATER]
	return [
		_working(plant, DemoOutlet.ID, "current comes down the cable from the generator.", [cable]),
		_working(plant, PowerPlantBuilder.GENERATOR, "the magnet turns and pushes current into the cable.", [cable]),
		_working(plant, PowerPlantBuilder.TURBINE, "steam comes in and turns the shaft.", [steam]),
		_working(plant, PowerPlantBuilder.STEAM, "hot water comes in, steam goes out at the top.", [hot, back, steam]),
		_working(plant, PowerPlantBuilder.COOLANT, "hot water leaves the machine, cooler water goes back.", [hot, back]),
	]


# Each flow is [path, its pipe's radius, metres between dashes, metres a second, colour].
static func _working(plant: PowerPlant, id: StringName, says: String, flows: Array) -> PartWorking:
	var working := PartWorking.make(id, says)
	working.drawn_on = plant
	for flow: Array in flows:
		var path := plant.flow_paths[flow[0]]
		var radius: float = flow[1] * CLEARANCE
		var dashes := WorkingShapes.dash_count(path, flow[2])
		var mesh := WorkingShapes.tubes([path], PackedVector2Array([Vector2(0.0, dashes)]), radius, SIDES)
		working.add_drawing(WorkingShapes.tube_drawing(mesh, radius, flow[2], flow[3], flow[4]))
	return working
