class_name BuiltExhibit
extends Node
## A design ready to be put on show: the machine, the power plant round it and the drawings of both at work.
## They are its children until the hall takes them out; freeing it before that frees them.

var design: MachineDesign
var machine: Node3D
var plant: PowerPlant
var drawings: Array[PartWorking] = []
## The box round the whole, assembled machine.
var whole := AABB()


## Safe on a worker thread. `display` lends the plant its numbers and materials.
static func make(id: StringName, display: PowerPlantDisplay) -> BuiltExhibit:
	var made := BuiltExhibit.new()
	made.design = MachineDesign.of(id)
	made.machine = made.design.build()
	made.add_child(made.machine)
	made.whole = box_of(made.machine)
	made.plant = display.build_plant(MachinePart.reach_of(made.whole), made.design.wall_radius,
			floor_under(made.whole.position.y, made.whole.size.y))
	made.add_child(made.plant)
	made.drawings = made.design.workings()
	var makes_power := EnergySource.by_id(id).joules > 0.0
	for drawing in PowerPlantWorkings.build(made.plant, display.spec):
		if makes_power or drawing.part_id != DemoOutlet.ID:
			made.drawings.append(drawing)
		else:
			drawing.free()
	for drawing in made.drawings:
		made.add_child(drawing)
	return made


## Lets go of everything it holds. Free it after.
func hand_over() -> void:
	for child in get_children():
		remove_child(child)


## Where the floor belongs under a machine: a little below it, so that the two never touch.
static func floor_under(underside: float, height: float) -> float:
	return underside - maxf(height * 0.004, 0.02)


## The box round all of a machine's meshes, in its own space. Works outside the tree, where nothing has a
## global transform.
static func box_of(machine: Node3D) -> AABB:
	var out := AABB()
	for mesh: MeshInstance3D in machine.find_children("*", "MeshInstance3D", true, false):
		var at := mesh.transform
		var above := mesh.get_parent() as Node3D
		while above != machine:
			at = above.transform * at
			above = above.get_parent() as Node3D
		var box := at * mesh.get_aabb()
		out = out.merge(box) if out.has_surface() else box
	return out
