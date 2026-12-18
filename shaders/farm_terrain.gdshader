shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float n1 = vnoise(wp * 0.22);
	float n2 = vnoise(wp * 0.85);
	float cobble = vnoise(wp * 2.2);

	// Rich, desaturated stylized valley grass (never overexposed)
	vec3 grass_a = vec3(0.16, 0.34, 0.15);
	vec3 grass_b = vec3(0.24, 0.42, 0.18);
	vec3 col = mix(grass_a, grass_b, smoothstep(0.2, 0.8, n1));
	col = mix(col, vec3(0.20, 0.30, 0.13), n2 * 0.22);

	// Stone/dirt paths connecting farm plaza to east invasion bridge & north buildings
	float road_ew = 1.0 - smoothstep(1.8, 3.2, abs(wp.y));
	float road_ns = 1.0 - smoothstep(1.8, 3.2, abs(wp.x + 8.0));
	float road = clamp(max(road_ew, road_ns), 0.0, 1.0);
	vec3 dirt = mix(vec3(0.34, 0.27, 0.18), vec3(0.28, 0.22, 0.14), n2);
	vec3 stone = mix(vec3(0.32, 0.32, 0.31), vec3(0.40, 0.39, 0.37), cobble);

	// Riverbank sand along x ≈ 18
	float sand_mask = 1.0 - smoothstep(3.2, 7.5, abs(wp.x - 18.0));
	vec3 sand = mix(vec3(0.50, 0.44, 0.30), vec3(0.42, 0.36, 0.24), n2);

	col = mix(col, sand, sand_mask);
	col = mix(col, mix(dirt, stone, step(0.58, cobble) * 0.45), road * 0.85);

	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
