// Soft puffs of steam carried along +Y from y = 0 to length_m, filling a ring whose radii go from those of the
// near end to those of the far end. INSTANCE_CUSTOM: place along the way, place across the ring, angle
// (turns), size. Each puff faces the camera.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

global uniform float machine_time;

uniform float length_m = 1.0;
uniform vec2 ring_from = vec2(0.0, 1.0);
uniform vec2 ring_to = vec2(0.0, 1.0);
uniform vec2 puff_m = vec2(0.3, 0.6);
uniform float turns = 0.0;
uniform float trips_per_second = 0.25;
uniform vec3 colour : source_color = vec3(0.9, 0.93, 0.97);
uniform float opacity = 0.3;

varying float seen;

void vertex() {
	float along = fract(INSTANCE_CUSTOM.x + machine_time * trips_per_second);
	vec2 ring = mix(ring_from, ring_to, along);
	// Even over the ring's area.
	float away = sqrt(mix(ring.x * ring.x, ring.y * ring.y, INSTANCE_CUSTOM.y));
	float angle = TAU * (INSTANCE_CUSTOM.z + turns * along);
	vec3 centre = vec3(cos(angle) * away, along * length_m, sin(angle) * away);
	float half_size = mix(puff_m.x, puff_m.y, along) * (0.6 + 0.8 * INSTANCE_CUSTOM.w);
	seen = smoothstep(0.0, 0.12, along) * (1.0 - smoothstep(0.8, 1.0, along));
	vec4 at = MODELVIEW_MATRIX * vec4(centre, 1.0);
	at.xy += VERTEX.xy * half_size;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	float away = length(UV * 2.0 - 1.0);
	ALBEDO = colour;
	ALPHA = (1.0 - smoothstep(0.15, 1.0, away)) * opacity * seen;
}
