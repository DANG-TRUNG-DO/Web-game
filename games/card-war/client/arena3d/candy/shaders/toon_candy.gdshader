shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Anime / Cartoon Toon Shader cho thế giới Candy 3D (WebGL2 Compatibility-safe, màu pastel rõ khối)
uniform vec4 albedo_color : source_color = vec4(0.94, 0.62, 0.74, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.98, 0.95, 0.92, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.62, 0.42, 0.62, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float rim_power : hint_range(1.0, 8.0) = 3.5;
uniform int pattern_mode : hint_range(0, 3) = 0;
uniform float pattern_scale : hint_range(1.0, 24.0) = 6.0;
uniform float roughness_val : hint_range(0.1, 1.0) = 0.62;

void fragment() {
	vec3 col = albedo_color.rgb;
	if (pattern_mode == 1) {
		float s = sin((UV.x + UV.y) * pattern_scale * 6.28318);
		col = mix(albedo_color.rgb, secondary_color.rgb, step(0.0, s));
	} else if (pattern_mode == 2) {
		vec2 p = UV - vec2(0.5);
		float r = length(p);
		float a = atan(p.y, p.x);
		float spiral = sin(a * 2.0 + r * pattern_scale * 6.28318);
		col = mix(albedo_color.rgb, secondary_color.rgb, smoothstep(-0.08, 0.08, spiral));
	} else if (pattern_mode == 3) {
		vec2 g = abs(fract(UV * pattern_scale) - 0.5);
		float line = step(0.41, max(g.x, g.y));
		col = mix(albedo_color.rgb, secondary_color.rgb, line * 0.55);
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.18;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(-0.06, 0.04, ndl);
	float band2 = smoothstep(0.48, 0.58, ndl);
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), band1 * 0.76 + band2 * 0.24);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * shade * 0.64;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	DIFFUSE_LIGHT += rim_color.rgb * fresnel * rim_strength * band1 * ATTENUATION;
}
