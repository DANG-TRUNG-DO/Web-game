shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Anime / Cartoon Toon Shader cho Quái Vật 3D (WebGL2 Compatibility-safe)
// Hỗ trợ chớp màu (Hit đỏ/trắng, Skill vàng, Heal xanh) và màu sắc nổi bật hơn nền ~15%

uniform vec4 albedo_color : source_color = vec4(1.0, 0.8, 0.85, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.64, 0.46, 0.66, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.28;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float emission_boost : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	vec3 col = mix(albedo_color.rgb, flash_color.rgb, flash_amount);
	ALBEDO = col;
	EMISSION = col * (flash_amount * 0.65 + emission_boost * 0.35);
	ROUGHNESS = 0.50;
	SPECULAR = 0.22;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(-0.08, 0.05, ndl);
	float band2 = smoothstep(0.45, 0.58, ndl);
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), band1 * 0.78 + band2 * 0.22);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * shade * 0.72;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += rim_color.rgb * fresnel * rim_strength * band1 * ATTENUATION;
}
