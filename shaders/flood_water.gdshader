shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.11, 0.14, 0.13);
uniform vec3 deep_color : source_color = vec3(0.04, 0.06, 0.07);
uniform float water_alpha : hint_range(0.2, 0.98) = 0.82;
uniform float wave_scale = 2.6;
uniform float wave_speed = 0.55;
uniform float wave_strength : hint_range(0.0, 0.5) = 0.14;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bob = sin(world_pos.x * 1.8 + TIME * 1.4) * cos(world_pos.z * 1.5 - TIME * 1.1) * 0.012;
	VERTEX.y += bob;
}

void fragment() {
	vec2 p1 = world_pos.xz * wave_scale + vec2(TIME * wave_speed * 0.4, TIME * wave_speed * 0.25);
	vec2 p2 = world_pos.xz * (wave_scale * 1.7) - vec2(TIME * wave_speed * 0.3, -TIME * wave_speed * 0.45);
	float h0 = noise(p1) * 0.6 + noise(p2) * 0.4;
	float hx = noise(p1 + vec2(0.08, 0.0)) * 0.6 + noise(p2 + vec2(0.08, 0.0)) * 0.4;
	float hz = noise(p1 + vec2(0.0, 0.08)) * 0.6 + noise(p2 + vec2(0.0, 0.08)) * 0.4;

	vec3 n = normalize(vec3((h0 - hx) * wave_strength * 6.0, 1.0, (h0 - hz) * wave_strength * 6.0));
	// Convert world-like perturbation into tangent-space normal map (Z up)
	NORMAL_MAP = vec3(n.x * 0.5 + 0.5, n.z * 0.5 + 0.5, n.y * 0.5 + 0.5);
	NORMAL_MAP_DEPTH = 1.0;

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.5);
	vec3 col = mix(shallow_color, deep_color, clamp(h0 * 0.8, 0.0, 1.0));
	// Morning mist sky Fresnel bounce reflection
	col = mix(col, vec3(0.56, 0.62, 0.66), fresnel * 0.58);

	ALBEDO = col;
	ROUGHNESS = mix(0.04, 0.14, h0 * 0.5);
	METALLIC = 0.12;
	SPECULAR = 0.85;
	ALPHA = clamp(water_alpha + fresnel * 0.15, 0.0, 0.96);
}
