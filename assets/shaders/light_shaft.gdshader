shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Volumetric-style light cone for watchtower / gate / street lamps.
// Additive, no depth writes, both cone sides drawn so the hull accumulates.
// GL Compatibility (WebGL2) safe: no screen textures, no Vulkan-only built-ins.
// Use on a CylinderMesh (top radius = lamp, bottom = ground) rotated so its
// local Y axis points from the lamp down the beam; set cone_height to the
// cylinder height so the falloff matches the mesh.

uniform vec3 beam_color : source_color = vec3(1.0, 0.90, 0.70);
uniform float beam_intensity : hint_range(0.0, 8.0) = 1.25;
uniform float cone_height = 6.0;
uniform float falloff_power : hint_range(0.4, 4.0) = 1.7;
uniform float edge_power : hint_range(0.5, 4.0) = 1.6;
uniform float opacity : hint_range(0.0, 1.0) = 0.32;
uniform float top_softness : hint_range(0.0, 0.6) = 0.12;
uniform float ground_softness : hint_range(0.0, 0.6) = 0.22;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.30;
uniform float mist_scale = 2.4;
uniform float mist_speed = 0.7;
uniform float rain_shimmer : hint_range(0.0, 1.0) = 0.22;
uniform vec3 haze_color : source_color = vec3(0.80, 0.86, 1.0);

varying vec3 shaft_local;
varying vec3 shaft_world;

void vertex() {
	shaft_local = VERTEX;
	shaft_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}

void fragment() {
	// 1.0 at the lamp tip, 0.0 at the ground contact.
	float h = clamp(shaft_local.y / max(cone_height, 0.001) + 0.5, 0.0, 1.0);
	float vertical = pow(h, falloff_power);
	float top_fade = 1.0 - smoothstep(1.0 - top_softness, 1.0, h);
	float ground_fade = smoothstep(0.0, ground_softness, h);
	float along = vertical * top_fade * ground_fade;

	// Soft silhouette: fresnel term thins the cone edges instead of a hard rim.
	float edge = pow(abs(dot(NORMAL, VIEW)), edge_power);
	float edge_soft = mix(0.22, 1.0, clamp(edge, 0.0, 1.0));

	// Falling mist and rain streaks drifting through the beam.
	float mist_uv_y = shaft_world.y * mist_scale * 1.4 + TIME * mist_speed;
	float mist = value_noise(vec2(shaft_world.x * mist_scale + shaft_world.z * mist_scale * 0.6, mist_uv_y));
	mist = mix(1.0 - mist_strength, 1.0 + mist_strength * 0.5, mist);

	float streak_uv = shaft_world.y * 0.9 + TIME * 2.4;
	float streaks = value_noise(vec2(shaft_world.x * 7.0 + shaft_world.z * 5.0, streak_uv));
	streaks = mix(1.0 - rain_shimmer, 1.0 + rain_shimmer, streaks);

	float light_amount = along * edge_soft * mist * streaks;
	vec3 color = beam_color * beam_intensity * mix(0.55, 1.0, vertical);
	color += haze_color * beam_intensity * 0.06 * along;

	ALBEDO = color;
	ALPHA = clamp(light_amount * opacity, 0.0, 1.0);
}
