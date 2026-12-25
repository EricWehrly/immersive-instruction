// A thin tube with comets running towards rising UV.x, one per unit of UV.x.
// Uniforms: colour; radius_m (the mesh's own, so it can be kept at least a pixel or so wide);
// dashes_per_second (0 draws a steady line); base_alpha (how much of the tube shows between comets).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

global uniform float machine_time;

uniform vec3 colour : source_color = vec3(1.0, 0.75, 0.2);
uniform float radius_m = 0.05;
uniform float dashes_per_second = 0.0;
uniform float base_alpha = 0.12;
uniform float min_angle = 0.0014;
instance uniform float fade = 1.0;

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * max(away * min_angle - radius_m, 0.0);
}

void fragment() {
	float comet = 0.0;
	if (dashes_per_second != 0.0) {
		float u = fract(UV.x - machine_time * dashes_per_second);
		comet = smoothstep(0.3, 0.92, u) * (1.0 - smoothstep(0.93, 1.0, u));
	}
	ALBEDO = mix(colour, vec3(1.0), comet * comet * 0.15) * (1.0 + comet * 0.45);
	ALPHA = clamp(base_alpha + comet, 0.0, 1.0) * fade;
}
