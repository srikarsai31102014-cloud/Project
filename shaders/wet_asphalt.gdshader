shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform vec2 uv_scale = vec2(3.0, 48.0);
uniform float puddle_coverage : hint_range(0.0, 1.0) = 0.56;
uniform float wetness_darken : hint_range(0.2, 1.0) = 0.44;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.15;
uniform float ripple_strength : hint_range(0.0, 0.3) = 0.045;
uniform float specular_wet : hint_range(0.0, 1.0) = 0.78;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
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
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 base_col = texture(albedo_tex, uv).rgb;
	vec3 road_nrm = texture(normal_tex, uv).rgb;
	float base_rough = texture(rough_tex, uv).r;

	// Broad world-space puddle basins concentrated more heavily near road edges/curbs
	float edge_wet = smoothstep(2.2, 6.2, abs(world_pos.x));
	float n = fbm(world_pos.xz * 0.14) * 0.75 + fbm(world_pos.xz * 0.42) * 0.25;
	float puddle_raw = n + edge_wet * 0.26;
	float puddle = smoothstep(1.0 - puddle_coverage, 1.0 - puddle_coverage + 0.16, puddle_raw);
	float damp = smoothstep(1.0 - puddle_coverage - 0.22, 1.0 - puddle_coverage + 0.04, puddle_raw);

	// Darken wet asphalt realistically (wet porous stone absorbs more diffuse light)
	vec3 wet_col = base_col * mix(1.0, wetness_darken, damp);
	// Slight murky morning sky reflection tint in deeper standing puddles
	wet_col = mix(wet_col, wet_col * vec3(0.76, 0.82, 0.85), puddle * 0.45);
	ALBEDO = wet_col;

	// Roughness drops sharply in puddles so HDRI sky & ReflectionProbes bounce crisply
	float damp_rough = mix(clamp(base_rough * 0.92, 0.35, 0.92), 0.28, damp);
	ROUGHNESS = mix(damp_rough, 0.045, puddle);
	METALLIC = mix(0.0, 0.08, puddle);
	SPECULAR = mix(0.45, specular_wet, damp);

	// Blend road cracks normal with flat animated ripple normal in puddles
	float t = TIME * 0.9;
	float r1 = sin(world_pos.x * 5.2 + world_pos.z * 3.8 + t * 2.1) * 0.5;
	float r2 = cos(world_pos.x * 3.1 - world_pos.z * 6.4 - t * 1.6) * 0.5;
	vec3 flat_ripple = normalize(vec3((r1 + r2) * ripple_strength, (r1 - r2) * ripple_strength, 1.0));
	vec3 puddle_nrm = flat_ripple * 0.5 + 0.5;

	NORMAL_MAP = mix(road_nrm, puddle_nrm, puddle * 0.92);
	NORMAL_MAP_DEPTH = mix(normal_strength, 0.65, puddle);
}
