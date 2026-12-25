// A square bundle of fuel rods drawn on a solid block: stripes on the sides, round rod ends on top, and the
// grids that hold the rods apart. pitch_m = bundle spacing, rod_m = rod spacing, length_m = rod length.
// The blue in the gaps is the glow of the water, faint on purpose.
shader_type spatial;
render_mode cull_back;

uniform float pitch_m = 0.215;
uniform float rod_m = 0.0126;
uniform float length_m = 4.267;
uniform vec3 metal_tint : source_color = vec3(0.6, 0.6, 0.62);
uniform vec3 glow : source_color = vec3(0.1, 0.4, 1.0);

varying vec3 model_position;
varying vec3 model_normal;

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
}

// 1 on a rod's middle line, 0 in the gap; flat grey once a rod is near a pixel wide.
float rod(float offset) {
	float at = offset / rod_m;
	float across = abs(fract(at + 0.5) - 0.5) * 2.0;
	float detail = 1.0 - smoothstep(0.25, 0.7, fwidth(at));
	return mix(0.65, sqrt(max(1.0 - across * across * 0.9, 0.0)), detail);
}

void fragment() {
	vec2 local = model_position.xz - round(model_position.xz / pitch_m) * pitch_m;
	float top = step(0.7, abs(model_normal.y));
	float side_offset = abs(model_normal.x) > abs(model_normal.z) ? local.y : local.x;
	float shape = mix(rod(side_offset), rod(local.x) * rod(local.y), top);
	// Each bundle's edge stays visible from across the room.
	float edge = smoothstep(pitch_m * 0.42, pitch_m * 0.5, max(abs(local.x), abs(local.y)));
	float grid = abs(fract(model_position.y / length_m * 7.0 + 0.5) - 0.5);
	float band = (1.0 - smoothstep(0.03, 0.05, grid)) * (1.0 - top);
	ALBEDO = metal_tint * (0.25 + 0.75 * shape) * (1.0 - 0.45 * edge * top);
	ALBEDO = mix(ALBEDO, metal_tint * 0.35, band);
	METALLIC = 0.7;
	ROUGHNESS = 0.4;
	EMISSION = glow * (1.0 - shape) * (1.0 - band) * 0.35;
}
