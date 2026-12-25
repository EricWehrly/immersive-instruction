class_name TokamakMaterials
extends RefCounted
## The materials of one tokamak, one instance each so repeated pieces batch. `scale` is the machine's
## size against ITER's, which sizes the surface grain.

const SURFACE := preload("res://addons/immersive_instruction/exhibits/tokamak/shaders/machine_surface.gdshader")
const PLASMA := preload("res://addons/immersive_instruction/exhibits/tokamak/shaders/plasma.gdshader")

var cryostat: ShaderMaterial
var cryostat_trim: ShaderMaterial
var coil_case: ShaderMaterial
var ring_case: ShaderMaterial
var copper: ShaderMaterial
var winding: ShaderMaterial
var clamp_steel: ShaderMaterial
var vessel: ShaderMaterial
var blanket: ShaderMaterial
var divertor: ShaderMaterial


func _init(scale: float, half_height: float) -> void:
	var grain := maxf(0.9 * scale, 0.08)
	cryostat = _surface(Color(0.62, 0.66, 0.7), 0.55, 0.48, grain * 2.0, 0.07)
	cryostat_trim = _surface(Color(0.45, 0.49, 0.54), 0.7, 0.38, grain, 0.12)
	coil_case = _surface(Color(0.1, 0.17, 0.27), 0.55, 0.34, grain, 0.12)
	ring_case = _surface(Color(0.2, 0.25, 0.3), 0.7, 0.32, grain, 0.18)
	copper = _surface(Color(0.86, 0.47, 0.24), 0.95, 0.32, grain * 0.5, 0.1)
	winding = _surface(Color(0.9, 0.45, 0.18), 0.9, 0.36, grain * 0.6, 0.1)
	winding.set_shader_parameter(&"winding_m", maxf(0.2 * scale, 0.03))
	clamp_steel = _surface(Color(0.35, 0.37, 0.4), 0.9, 0.3, grain * 0.5, 0.1)
	vessel = _surface(Color(0.74, 0.75, 0.77), 0.95, 0.27, grain, 0.2)
	blanket = _surface(Color(0.36, 0.37, 0.36), 0.75, 0.46, grain * 0.4, 0.35)
	divertor = _surface(Color(0.17, 0.16, 0.17), 0.85, 0.4, grain * 0.3, 0.3)
	_half_height = half_height


var _half_height: float


func plasma(strength: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PLASMA
	material.set_shader_parameter(&"strength", strength)
	material.set_shader_parameter(&"half_height_m", _half_height)
	return material


static func _surface(tint: Color, metal: float, rough: float, grain: float, variation: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter(&"tint", tint)
	material.set_shader_parameter(&"metal", metal)
	material.set_shader_parameter(&"rough", rough)
	material.set_shader_parameter(&"grain_m", grain)
	material.set_shader_parameter(&"variation", variation)
	return material
