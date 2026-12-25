// The hall round the exhibit: a dim gradient to look at, plus soft light panels that exist only in
// reflections, so metal has something to show. No uniforms need changing at run time.
shader_type sky;

uniform vec3 floor_tone : source_color = vec3(0.012, 0.014, 0.02);
uniform vec3 wall_tone : source_color = vec3(0.075, 0.09, 0.125);
uniform vec3 roof_tone : source_color = vec3(0.015, 0.018, 0.028);

float panel(vec3 dir, vec3 towards, float size) {
	return smoothstep(1.0 - size, 1.0 - size * 0.35, dot(dir, normalize(towards)));
}

void sky() {
	float up = EYEDIR.y;
	vec3 tone = mix(wall_tone, roof_tone, smoothstep(0.0, 0.65, up));
	tone = mix(tone, floor_tone, smoothstep(0.0, 0.35, -up));
	if (AT_CUBEMAP_PASS) {
		tone *= 2.0;
		tone += vec3(2.2, 2.0, 1.8) * panel(EYEDIR, vec3(-0.6, 0.6, 0.5), 0.12);
		tone += vec3(0.5, 0.8, 1.4) * panel(EYEDIR, vec3(0.8, 0.3, -0.5), 0.1);
		tone += vec3(0.9) * panel(EYEDIR, vec3(0.1, 1.0, -0.1), 0.18);
		float strip = smoothstep(0.06, 0.02, abs(up - 0.18));
		tone += vec3(0.45, 0.5, 0.6) * strip * smoothstep(0.2, 0.6, sin(atan(EYEDIR.x, EYEDIR.z) * 6.0));
	}
	COLOR = tone;
}
