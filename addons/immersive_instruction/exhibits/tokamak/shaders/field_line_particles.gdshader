// Charged particles corkscrewing round field lines. Per instance: INSTANCE_CUSTOM = (share of the minor
// radius, poloidal angle at the start, place along the closed line 0..1, lines a second, signed),
// COLOR = (toroidal turns per poloidal turn, corkscrew turns in the closed line, 0 ion or 1 electron).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

#include "res://addons/immersive_instruction/workings/shaders/bead.gdshaderinc"

uniform float major_m = 6.2;
uniform float minor_m = 2.0;
uniform float elongation = 1.75;
uniform float shape = 0.35;
uniform vec3 ion_colour : source_color = vec3(1.0, 0.72, 0.15);
uniform vec3 electron_colour : source_color = vec3(0.2, 0.85, 1.0);
uniform float size_m = 0.08;
uniform float bead_gap_m = 0.14;
uniform float gyro_m = 0.18;

// The same curve as TokamakSection.plasma_point, shrunk towards its centre.
vec3 on_line(float s, float share, float start, float turns) {
	float theta = start + TAU * s;
	float phi = TAU * turns * s;
	float r = major_m + share * minor_m * cos(theta + shape * sin(theta));
	return vec3(r * sin(phi), share * elongation * minor_m * sin(theta), r * cos(phi));
}

void vertex() {
	float share = INSTANCE_CUSTOM.x;
	float turns = COLOR.r;
	float electron = COLOR.b;
	int bead = INSTANCE_ID % per_leader;
	float back = float(bead) / float(per_leader);
	float line_m = TAU * major_m * turns;
	float rate = INSTANCE_CUSTOM.w;
	float s = fract(INSTANCE_CUSTOM.z + machine_time * rate) - sign(rate) * float(bead) * bead_gap_m / line_m;
	vec3 at = on_line(s, share, INSTANCE_CUSTOM.y, turns);
	vec3 along = normalize(on_line(s + 0.001, share, INSTANCE_CUSTOM.y, turns) - at);
	float phi = TAU * turns * s;
	vec3 centre = vec3(major_m * sin(phi), 0.0, major_m * cos(phi));
	vec3 side = at - centre;
	side = normalize(side - along * dot(side, along));
	vec3 other = cross(along, side);
	float wind = TAU * COLOR.g * s * (electron > 0.5 ? -1.0 : 1.0);
	float wide = gyro_m * (electron > 0.5 ? 0.65 : 1.0);
	at += (side * cos(wind) + other * sin(wind)) * wide;
	COLOR = vec4(electron > 0.5 ? electron_colour : ion_colour, (1.0 - back) * (1.0 - 0.3 * back));
	place_bead(at, size_m * (1.0 - 0.55 * back) * (electron > 0.5 ? 0.8 : 1.0));
}
