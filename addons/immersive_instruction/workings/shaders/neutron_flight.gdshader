// Things flying in straight lines: each a streak with a bright head, and a glow where it stops.
// Per instance: COLOR = start point and phase, INSTANCE_CUSTOM = end point and cycles a second.
// Each leader is two instances: its streak, then its glow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

global uniform float machine_time;

uniform vec3 colour : source_color = vec3(0.55, 1.0, 0.25);
uniform float speed_m = 8.0;
uniform float size_m = 0.08;
uniform float tail_m = 1.0;
uniform float flash_s = 0.35;
uniform float min_angle = 0.0022;
instance uniform float fade = 1.0;

varying flat float half_length;
varying flat float glow;
varying flat float shown;

void vertex() {
	vec3 from = COLOR.rgb;
	vec3 way = INSTANCE_CUSTOM.xyz - from;
	float span = length(way);
	way /= max(span, 0.001);
	float age = fract(machine_time * INSTANCE_CUSTOM.w + COLOR.a) / INSTANCE_CUSTOM.w;
	float flight = span / speed_m;
	vec3 head;
	vec3 tail;
	glow = float(INSTANCE_ID % 2);
	if (glow > 0.5) {
		float since = (age - flight) / flash_s;
		shown = since >= 0.0 && since <= 1.0 ? (1.0 - since) * (1.0 - since) : 0.0;
		head = from + way * max(span - size_m * 2.0, 0.0);
		tail = head;
	} else {
		float gone = age * speed_m;
		shown = gone <= span + tail_m ? 1.0 : 0.0;
		head = from + way * min(gone, span);
		tail = from + way * clamp(gone - tail_m, 0.0, span);
	}
	vec3 a = (MODELVIEW_MATRIX * vec4(tail, 1.0)).xyz;
	vec3 b = (MODELVIEW_MATRIX * vec4(head, 1.0)).xyz;
	float wide = max(size_m, -b.z * min_angle) * (glow > 0.5 ? 4.5 : 1.0);
	// A capsule seen on screen: as long as the streak looks, round at both ends.
	vec2 along = b.xy - a.xy;
	float seen = length(along);
	along = seen > 0.0001 ? along / seen : vec2(1.0, 0.0);
	vec2 across = vec2(-along.y, along.x);
	half_length = seen * 0.5 / wide;
	vec3 centre = (a + b) * 0.5;
	centre.xy += along * VERTEX.x * (seen * 0.5 + wide) + across * VERTEX.y * wide;
	centre.z += VERTEX.x * (b.z - a.z) * 0.5;
	UV = vec2(VERTEX.x * (half_length + 1.0), VERTEX.y);
	POSITION = shown > 0.0 ? PROJECTION_MATRIX * vec4(centre, 1.0) : vec4(0.0, 0.0, 2.0, 1.0);
}

void fragment() {
	float away = length(vec2(max(abs(UV.x) - half_length, 0.0), UV.y));
	if (glow > 0.5) {
		float soft = max(1.0 - away, 0.0);
		ALBEDO = mix(colour, vec3(1.0, 0.95, 0.7), soft) * 2.2;
		ALPHA = soft * sqrt(soft) * shown * fade;
	} else {
		// 0 at the tail, 1 at the head.
		float front = clamp((UV.x + half_length) / max(half_length * 2.0, 0.001), 0.0, 1.0);
		float head = 1.0 - smoothstep(0.3, 1.0, length(vec2(UV.x - half_length, UV.y)));
		float core = 1.0 - smoothstep(0.2, 0.6, away);
		// A dark green rim keeps the streak apart from the glow of the plasma behind it.
		ALBEDO = mix(colour * 0.35, mix(colour * 1.8, vec3(2.6), max(head, core * front * 0.4)), max(head, core));
		ALPHA = (1.0 - smoothstep(0.7, 1.0, away)) * mix(0.15, 1.0, max(front, head)) * fade;
	}
}
