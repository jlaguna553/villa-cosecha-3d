shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool use_albedo_tex = false;
uniform vec4 aura_color : source_color = vec4(0.95, 0.22, 0.18, 1.0);
uniform float aura_intensity : hint_range(0.0, 4.0) = 1.6;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 base = use_albedo_tex ? texture(albedo_tex, UV).rgb : vec3(0.8);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0);
	ALBEDO = mix(base, vec3(1.0, 0.95, 0.90), hit_flash);
	ROUGHNESS = 0.42;
	EMISSION = aura_color.rgb * fresnel * aura_intensity * pulse + vec3(1.5) * hit_flash;
}
