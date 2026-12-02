shader_type canvas_item;
render_mode blend_mix;

// Fullscreen atmospheric overlay drawn beneath the HUD on a CanvasLayer.
// Deliberately avoids hint_screen_texture / SCREEN_TEXTURE: it only paints
// dark cinematic edges, a cold night wash, micro film grain and a pulsing
// red danger border, so it is 100% WebGL2 (GLES3) safe and very cheap.

uniform float vignette_strength : hint_range(0.0, 1.5) = 0.60;
uniform float vignette_inner : hint_range(0.0, 1.2) = 0.45;
uniform float vignette_outer : hint_range(0.4, 1.6) = 1.15;
uniform vec4 night_wash : source_color = vec4(0.12, 0.20, 0.34, 1.0);
uniform float night_wash_strength : hint_range(0.0, 0.4) = 0.085;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.05;
uniform float grain_scale : hint_range(0.4, 4.0) = 1.0;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 danger_color : source_color = vec4(0.90, 0.09, 0.06, 1.0);
uniform float danger_width : hint_range(0.02, 0.8) = 0.34;
uniform float danger_speed : hint_range(1.0, 12.0) = 5.2;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float dist = length(p);

	// Soft cinematic corner darkening.
	float vignette = smoothstep(vignette_inner, vignette_outer, dist) * vignette_strength;

	// Cold night haze, a touch heavier towards the top of the frame.
	float top_haze = 1.0 - smoothstep(0.0, 0.65, UV.y);
	float haze = night_wash_strength * (0.55 + 0.45 * top_haze)
		* (1.0 - clamp(vignette * 0.5, 0.0, 0.5));

	// Micro animated film grain (per pixel, no texture fetch).
	vec2 grain_uv = FRAGCOORD.xy * grain_scale + vec2(TIME * 137.0, TIME * 71.0);
	float grain = (hash21(floor(grain_uv)) - 0.5) * 2.0;

	vec3 edge_dark = vec3(0.008, 0.012, 0.022);
	vec3 color = mix(night_wash.rgb, edge_dark, clamp(vignette * 1.35, 0.0, 1.0));
	color += vec3(grain * grain_strength * 0.8);
	float alpha = max(haze, clamp(vignette, 0.0, 0.96));

	// Barricade-critical heartbeat border.
	if (danger_pulse > 0.001) {
		float beat = 0.5 + 0.5 * sin(TIME * danger_speed);
		beat = beat * beat * beat;
		float band = smoothstep(1.0 - danger_width, 1.12, dist);
		float sweep = 0.5 + 0.5 * sin((UV.x + UV.y) * 18.0 - TIME * 2.6);
		float danger = danger_pulse * band * (0.35 + 0.65 * beat) * (0.7 + 0.3 * sweep);
		color = mix(color, danger_color.rgb, clamp(danger, 0.0, 1.0));
		alpha = max(alpha, clamp(danger * 0.9, 0.0, 0.9));
	}

	COLOR = vec4(clamp(color, 0.0, 1.0), clamp(alpha, 0.0, 0.95));
}
