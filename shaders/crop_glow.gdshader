shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert;

uniform vec4 tint_color : source_color = vec4(0.95, 0.82, 0.25, 1.0);
uniform float glow_strength : hint_range(0.0, 3.0) = 0.0;
uniform float wind_amount = 0.08;

void vertex() {
	float h = clamp(VERTEX.y, 0.0, 1.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 2.4 + w.x * 0.7 + w.z * 0.5) * wind_amount * h;
}

void fragment() {
	ALBEDO = tint_color.rgb;
	ROUGHNESS = 0.78;
	if (glow_strength > 0.05) {
		float pulse = 0.75 + 0.25 * sin(TIME * 3.8);
		EMISSION = tint_color.rgb * glow_strength * pulse;
	}
}
