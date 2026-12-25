// The outermost plasma running down both sides of the plasma to the divertor plates. Per instance:
// INSTANCE_CUSTOM = (toroidal angle at the start, place along the way 0..1, ways a second, sideways shift
// in metres), COLOR.r = 0 for the outboard way, 1 for the inboard one.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

#include "res://addons/immersive_instruction/workings/shaders/bead.gdshaderinc"

const int POINTS = 32;

uniform vec2 outboard[POINTS];
uniform vec2 inboard[POINTS];
uniform float twist = 1.6;
uniform vec3 colour : source_color = vec3(1.0, 0.45, 0.08);
uniform vec3 hot_colour : source_color = vec3(1.0, 0.85, 0.35);
uniform float size_m = 0.07;
uniform float bead_share = 0.006;

void vertex() {
	int bead = INSTANCE_ID % per_leader;
	float back = float(bead) / float(per_leader);
	float even = fract(INSTANCE_CUSTOM.y + machine_time * INSTANCE_CUSTOM.z) - float(bead) * bead_share;
	// Slowing towards the plates, so the streams crowd there.
	float done = clamp(even, 0.0, 1.0);
	float s = even < 0.0 ? even : mix(done, 1.0 - (1.0 - done) * (1.0 - done), 0.5);
	float along = clamp(s, 0.0, 1.0) * float(POINTS - 1);
	int i = min(int(along), POINTS - 2);
	bool inner = COLOR.r > 0.5;
	vec2 from = inner ? inboard[i] : outboard[i];
	vec2 to = inner ? inboard[i + 1] : outboard[i + 1];
	vec2 point = mix(from, to, along - float(i));
	// The shift closes up towards the plates, where the stream lands on a thin line.
	vec2 way = normalize(to - from);
	point += vec2(way.y, -way.x) * INSTANCE_CUSTOM.w * (1.0 - smoothstep(0.6, 1.0, s));
	float phi = INSTANCE_CUSTOM.x + twist * s;
	vec3 at = vec3(point.x * sin(phi), point.y, point.x * cos(phi));
	float shown = s < 0.0 ? 0.0 : smoothstep(0.0, 0.12, s);
	COLOR = vec4(mix(colour, hot_colour, smoothstep(0.7, 1.0, s)), shown * (1.0 - back));
	place_bead(at, size_m * (1.0 - 0.5 * back) * mix(0.8, 1.5, smoothstep(0.4, 1.0, s)));
}
