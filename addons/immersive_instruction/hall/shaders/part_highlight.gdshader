// An overlay marking the selected part: a soft rim in one colour.
// Uniforms: tint; strength.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.35, 0.65, 1.0);
uniform float strength : hint_range(0.0, 3.0) = 0.6;

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = tint * (0.12 + rim) * strength;
}
