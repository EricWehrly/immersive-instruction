// Painted or bare metal with a little unevenness, so large flat faces do not look like plastic.
// Uniforms: tint, metal, rough; grain_m = size of one blotch in metres; variation = how strong it is;
// winding_m = pitch of horizontal winding grooves in metres, 0 for none.
// The noise is in model space, so it travels with a piece that moves.
shader_type spatial;
render_mode cull_back;

uniform vec3 tint : source_color = vec3(0.6);
uniform float metal : hint_range(0.0, 1.0) = 0.8;
uniform float rough : hint_range(0.0, 1.0) = 0.35;
uniform float grain_m : hint_range(0.01, 10.0) = 0.8;
uniform float variation : hint_range(0.0, 1.0) = 0.15;
uniform float winding_m : hint_range(0.0, 2.0) = 0.0;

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
	// Fades out where a blotch is near a pixel wide, which would otherwise shimmer.
	float detail = 1.0 - smoothstep(0.2, 0.7, length(fwidth(model_position)) / grain_m);
	float blotch = (noise(model_position / grain_m) - 0.5) * detail;
	float shade = 1.0 + blotch * variation;
	if (winding_m > 0.0) {
		float turn = model_position.y / winding_m;
		float fade = 1.0 - smoothstep(0.2, 0.5, fwidth(turn));
		shade *= 1.0 - 0.35 * fade * smoothstep(0.75, 1.0, abs(fract(turn) * 2.0 - 1.0));
	}
	ALBEDO = tint * shade;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + blotch * variation * 1.5, 0.05, 1.0);
}
