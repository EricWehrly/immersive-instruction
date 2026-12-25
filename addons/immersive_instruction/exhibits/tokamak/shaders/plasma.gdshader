// The visible light of a plasma: only the cool edge shines, so it is bright where the line of sight
// grazes the surface and nearly clear where it looks through. Brighter towards the divertor (bottom).
// Uniforms: glow (colour), strength (above 1 blooms), half_height_m (top of the torus), drift (radians a second).
// Unshaded ignores EMISSION, so the light goes in ALBEDO. Everything driven by machine_time repeats in
// LOOP_SECONDS (MachineClock's), where the time wraps.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 glow : source_color = vec3(1.0, 0.25, 0.75);
uniform float strength : hint_range(0.0, 8.0) = 1.6;
uniform float half_height_m = 3.5;
uniform float drift = 0.12;

global uniform float machine_time;
const float LOOP_SECONDS = 600.0;

varying vec3 model_position;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
			f.z);
}

void vertex() {
	model_position = VERTEX;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(1.0 - facing, 2.5);
	float turn = machine_time * TAU * round(drift * LOOP_SECONDS / TAU) / LOOP_SECONDS;
	// The fine noise circles rather than drifting straight, so that it comes back.
	float roll = machine_time * TAU * 29.0 / LOOP_SECONDS;
	vec3 p = model_position / half_height_m;
	p.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p.xz;
	float wisps = noise(p * vec3(4.0, 9.0, 4.0)) * 0.65 + noise(p * 11.0 + 3.0 * vec3(0.0, sin(roll), cos(roll))) * 0.35;
	float low = 1.0 - smoothstep(-0.95, -0.55, model_position.y / half_height_m);
	float light = (edge + 0.015) * (0.55 + 0.9 * wisps) * (1.0 + 0.9 * low);
	ALBEDO = mix(glow, vec3(1.0, 0.75, 0.95), clamp(light - 0.7, 0.0, 1.0)) * light * strength;
}
