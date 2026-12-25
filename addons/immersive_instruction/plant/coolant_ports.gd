class_name CoolantPorts
extends RefCounted
## Where one machine takes the power plant's four coolant loops, in the machine's own space: each loop's hot
## pipe above its cold one, straight out from the axis.

## How much wider than its pipe a collar is.
const COLLAR := 1.33

var pipe_radius: float
var hot_height: float
var cold_height: float
## Where each loop leaves the machine, as an angle off straight back (-Z), radians.
var angles: Array[float] = [-0.75, -0.25, 0.25, 0.75]
## How far out from the axis the pipes begin, and where the collars round their beginnings end.
var from_radius: float
var collar_to: float
## A second wall the pipes go through: how far out its two faces are, or zero.
var outer_wall := Vector2.ZERO
var collar_radius: float:
	get:
		return pipe_radius * COLLAR


static func of_tokamak(spec: TokamakSpec) -> CoolantPorts:
	var ports := CoolantPorts.new(spec)
	if spec.has("cryostat_radius"):
		var wall := spec.num("cryostat_radius")
		ports._start_at(wall, wall * (1.0 + TokamakBuilder.CRYOSTAT_TRIM_SHARE))
		return ports
	# With no cryostat the pipes go between the bare coils to the vessel, which leans away from them.
	var section := TokamakSection.new(spec)
	var height := maxf(absf(ports.hot_height), absf(ports.cold_height))
	var gap := TAU / spec.count("tf_count")
	ports.angles = [-gap * 2.0, -gap, gap, gap * 2.0]
	ports._start_at(section.outboard_radius(section.vessel_outer(), height + ports.collar_radius),
			section.outboard_radius(section.vessel_outer(), height))
	return ports


static func of_fission(spec: FissionSpec) -> CoolantPorts:
	var ports := CoolantPorts.new(spec)
	var shield := spec.num("shield_inner_radius") + spec.num("shield_wall")
	ports._start_at(shield, shield)
	var containment := spec.num("containment_radius")
	ports.outer_wall = Vector2(containment, containment + spec.num("containment_wall"))
	return ports


func _init(spec: MachineSpec) -> void:
	pipe_radius = spec.num("coolant_pipe_radius")
	hot_height = spec.num("coolant_hot_height")
	cold_height = spec.num("coolant_cold_height")


# Just deep enough into a round wall for the collar's flat end to be buried all the way round.
func _start_at(wall: float, outermost: float) -> void:
	from_radius = sqrt(wall * wall - collar_radius * collar_radius) - 0.005
	collar_to = outermost + pipe_radius * 0.5
