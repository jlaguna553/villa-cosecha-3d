shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.48, 0.64, 0.90);
uniform vec4 deep_color : source_color = vec4(0.06, 0.24, 0.40, 0.94);

void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.8 + TIME * 1.6) * 0.05 + cos(VERTEX.z * 0.9 - TIME * 1.4) * 0.04;
}

void fragment() {
	float r = sin(UV.x * 22.0 + TIME * 1.8) * cos(UV.y * 22.0 - TIME * 1.4);
	float foam = smoothstep(0.72, 0.95, r * 0.5 + 0.5);
	ALBEDO = mix(mix(deep_color.rgb, shallow_color.rgb, r * 0.5 + 0.5), vec3(0.84, 0.94, 1.0), foam * 0.32);
	ROUGHNESS = 0.16;
	ALPHA = 0.90;
}
