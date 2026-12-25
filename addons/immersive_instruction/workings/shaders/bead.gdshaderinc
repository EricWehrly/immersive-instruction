// A round glowing bead that faces the camera and never shrinks below a few pixels. The includer's
// vertex() calls place_bead; COLOR.rgb is the bead's colour and COLOR.a its opacity.

global uniform float machine_time;

uniform int per_leader = 1;
uniform float min_angle = 0.0017;
instance uniform float fade = 1.0;

#define place_bead(at, size_m) \
	{ \
		vec4 seen = MODELVIEW_MATRIX * vec4(at, 1.0); \
		float half_size = max(size_m, -seen.z * min_angle); \
		seen.xy += VERTEX.xy * half_size; \
		POSITION = PROJECTION_MATRIX * seen; \
	}

void fragment() {
	float away = length(UV * 2.0 - 1.0);
	float body = 1.0 - smoothstep(0.45, 1.0, away);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), (1.0 - smoothstep(0.0, 0.45, away)) * 0.5) * 1.5;
	ALPHA = body * COLOR.a * fade;
}
