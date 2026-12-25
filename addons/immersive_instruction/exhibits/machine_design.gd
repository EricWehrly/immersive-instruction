class_name MachineDesign
extends RefCounted
## One design the hall can show, whichever kind of machine it is: its numbers, how to build it and in what
## order, and what the rest of the hall has to know about it.

var id: StringName
var spec: MachineSpec
## Part ids in the order they go in. The first is the heart, where the heat comes from.
var order: Array[StringName] = []
## The part the heart's heat lands in.
var catcher: StringName
## How far out from the axis the plant's pipes begin.
var wall_radius: float
var can_walk: bool
## Whether machines of this kind run power plants today.
var has_plants: bool
var heart: StringName:
	get:
		return order[0]
## The knowledge entry about the machine as a whole.
var whole: StringName:
	get:
		return StringName(String(heart).get_slice(".", 0))


static func of(design: StringName) -> MachineDesign:
	var out := MachineDesign.new()
	out.id = design
	out.order = DesignDiff.parts_of(design)
	if design == DesignDiff.FISSION:
		out.spec = FissionSpec.pwr()
		out.catcher = &"fission.water"
		out.has_plants = true
		out.wall_radius = out.spec.num("shield_inner_radius") + out.spec.num("shield_wall")
	else:
		var tokamak := TokamakSpec.for_variant(design)
		out.spec = tokamak
		out.catcher = &"tokamak.blanket"
		out.wall_radius = PowerPlantBuilder.tokamak_wall_radius(tokamak)
		out.can_walk = true
	return out


func build() -> Node3D:
	return FissionBuilder.build(spec) if id == DesignDiff.FISSION else TokamakBuilder.build(spec)


func workings() -> Array[PartWorking]:
	return FissionWorkings.build(spec) if id == DesignDiff.FISSION else TokamakWorkings.build(spec)
