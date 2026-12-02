shader_type canvas_item;

// WebGL2-safe drifting atmospheric mist around the edges of the 1280x720
// cutaway diorama slab while keeping the center combat field crisp and clear.

uniform vec4 fog_color : source_color = vec4(0.68, 0.72, 0.74, 1.0);
uniform float fog_opacity : hint_range(0.0, 1.0) = 0.42;
uniform float drift_speed : hint_range(0.0, 0.2) = 0.022;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2d(p);
		p = p * 2.02 + vec2(11.3, 7.1);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	// Center of the diorama slab sits around (0.50, 0.47).
	vec2 centered = (uv - vec2(0.50, 0.47)) * vec2(1.15, 1.38);
	float radial = length(centered);
	// Clear center up to 0.44, soft mist builds toward the corners/edges.
	float edge_mask = smoothstep(0.42, 0.86, radial);

	float t = TIME * drift_speed;
	float n1 = fbm(uv * vec2(4.2, 2.8) + vec2(t, -t * 0.45));
	float n2 = fbm(uv * vec2(7.5, 5.2) + vec2(-t * 0.7, t * 0.35));
	float cloud = smoothstep(0.28, 0.82, n1 * 0.65 + n2 * 0.35);

	float alpha = edge_mask * cloud * fog_opacity;
	COLOR = vec4(fog_color.rgb, clamp(alpha, 0.0, 0.58));
}
