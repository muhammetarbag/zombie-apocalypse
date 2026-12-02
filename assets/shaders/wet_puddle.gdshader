shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Rain-soaked night puddle. Fully procedural (value noise + FBM + droplet
// cells): no screen textures, no Vulkan-only built-ins, so it compiles on
// Godot 4 GL Compatibility (WebGL2 / GLES3).
// Mesh is expected to be a horizontal plane. The organic mask dies out well
// before the quad border, so no rectangular edge can ever show up.

uniform vec4 puddle_tint : source_color = vec4(0.026, 0.033, 0.045, 1.0);
uniform vec4 sheen_tint : source_color = vec4(0.44, 0.55, 0.72, 1.0);
uniform vec4 sky_glint : source_color = vec4(0.58, 0.70, 0.92, 1.0);
uniform float puddle_opacity : hint_range(0.0, 1.0) = 0.93;
uniform float puddle_radius : hint_range(0.2, 0.9) = 0.56;
uniform float edge_softness : hint_range(0.02, 0.6) = 0.24;
uniform float edge_warp : hint_range(0.0, 0.5) = 0.20;
uniform float ripple_density : hint_range(0.5, 8.0) = 3.2;
uniform float ripple_speed : hint_range(0.0, 3.0) = 1.15;
uniform float ripple_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ripple_scale : hint_range(0.002, 0.06) = 0.010;
uniform float fresnel_power : hint_range(1.0, 8.0) = 4.0;
uniform float sheen_strength : hint_range(0.0, 2.0) = 0.55;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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

float fbm(vec2 p) {
	mat2 warp = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86));
	float total = 0.0;
	float amplitude = 0.5;
	for (int octave = 0; octave < 4; octave++) {
		total += value_noise(p) * amplitude;
		p = warp * p * 2.07 + vec2(3.71, 9.13);
		amplitude *= 0.5;
	}
	return total;
}

// xy = slope of the expanding rings, z = ring glint. Multi-cell: each grid cell
// owns one droplet with two concentric rings restarting on its own phase.
vec3 ripple_field(vec2 p, float t, float density, float speed, vec2 seed) {
	vec2 scaled = p * density + seed;
	vec2 base = floor(scaled);
	vec2 local = scaled - base;
	vec2 gradient = vec2(0.0);
	float glint = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = vec2(float(x), float(y));
			vec2 id = base + cell + seed;
			float rnd = hash21(id * 1.37 + vec2(2.3, 6.1));
			vec2 center = cell + vec2(0.2, 0.2)
				+ vec2(hash21(id + vec2(4.1, 1.7)), hash21(id + vec2(8.3, 2.9))) * 0.6;
			vec2 delta = local - center;
			float dist = length(delta) + 0.0001;
			float phase = fract(t * speed * (0.8 + 0.45 * rnd) + rnd * 3.7);
			float decay = (1.0 - phase) * (1.0 - phase);
			for (int ring = 0; ring < 2; ring++) {
				float ring_scale = (ring == 0) ? 1.0 : 0.55;
				float width = (ring == 0) ? 0.085 : 0.05;
				float weight = (ring == 0) ? 1.0 : 0.6;
				float radius = phase * 0.66 * ring_scale;
				float edge = abs(dist - radius);
				float fall = 1.0 - edge / width;
				if (fall <= 0.0) {
					continue;
				}
				float ring_value = fall * fall * (3.0 - 2.0 * fall);
				float slope = 6.0 * fall * (1.0 - fall) / width * sign(dist - radius);
				gradient += (delta / dist) * (-slope) * decay * weight;
				glint += ring_value * decay * weight;
			}
		}
	}
	return vec3(gradient * density, glint);
}

void fragment() {
	vec2 world_xz = world_pos.xz;

	// Organic silhouette: radial falloff warped by FBM, plus a guard that kills
	// the mask before the quad border so no straight edge is ever visible.
	vec2 centered = UV * 2.0 - 1.0;
	float radius = length(centered);
	float macro = fbm(world_xz * 0.85 + vec2(13.4, 7.9));
	float lobes = value_noise(world_xz * 1.55 + vec2(3.2, 19.7));
	float edge_value = radius + (macro - 0.5) * edge_warp + (lobes - 0.5) * edge_warp * 0.55;
	float mask = 1.0 - smoothstep(puddle_radius, puddle_radius + edge_softness, edge_value);
	mask *= 1.0 - smoothstep(0.80, 0.97, radius);

	// Fine wet-asphalt grain feeding the normal.
	float grain = value_noise(world_xz * 26.0);
	float grain_x = value_noise(world_xz * 26.0 + vec2(0.06, 0.0));
	float grain_z = value_noise(world_xz * 26.0 + vec2(0.0, 0.06));
	vec2 micro_slope = vec2(grain_x - grain, grain_z - grain) * 0.05;

	vec3 ripple_a = ripple_field(world_xz, TIME, ripple_density, ripple_speed, vec2(0.0, 0.0));
	vec3 ripple_b = ripple_field(world_xz, TIME, ripple_density * 1.9, ripple_speed * 0.78, vec2(37.2, 11.6));
	vec2 ripple_slope = ripple_a.xy + ripple_b.xy * 0.5;
	float glint = ripple_a.z + ripple_b.z * 0.45;

	vec2 slope = (ripple_slope * ripple_scale * ripple_strength + micro_slope) * mask;
	vec3 world_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
	float depth_mix = 0.62 + 0.38 * macro;

	ALBEDO = puddle_tint.rgb * depth_mix;
	ROUGHNESS = 0.05;
	METALLIC = 0.35;
	EMISSION = (sky_glint.rgb * fresnel * sheen_strength
		+ sheen_tint.rgb * clamp(glint, 0.0, 1.0) * 0.18) * mask;
	ALPHA = mask * puddle_opacity;
}
