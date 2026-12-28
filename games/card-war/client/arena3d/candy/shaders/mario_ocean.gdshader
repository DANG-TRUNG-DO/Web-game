shader_type spatial;

// Mặt biển xanh ngọc lấp lánh kiểu Super Mario 3D World / Captain Toad (WebGL2 Compatibility-safe)
uniform vec4 shallow_color : source_color = vec4(0.14, 0.78, 0.94, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.46, 0.86, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);

void fragment() {
	vec2 uv = UV * 26.0;
	float t = TIME * 0.45;
	// Gợn sóng caustics lấp lánh
	float w1 = sin(uv.x * 1.4 + t * 2.1 + sin(uv.y * 1.2 - t)) * 0.5 + 0.5;
	float w2 = cos(uv.y * 1.7 - t * 1.8 + cos(uv.x * 1.3 + t)) * 0.5 + 0.5;
	float caustic = smoothstep(0.68, 0.94, w1 * w2);

	vec2 center_d = (UV - vec2(0.5)) * 2.0;
	float dist = length(center_d);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.18, 0.78, dist));
	col = mix(col, foam_color.rgb, caustic * 0.48);

	// Viền bọt sóng nhẹ quanh đảo tròn trung tâm
	float shore = 1.0 - abs(dist - 0.255) * 28.0;
	shore = clamp(shore, 0.0, 1.0) * (0.65 + 0.35 * sin(TIME * 2.4 + atan(center_d.y, center_d.x) * 8.0));
	col = mix(col, foam_color.rgb, shore * 0.72);

	ALBEDO = col;
	ROUGHNESS = 0.16;
	SPECULAR = 0.78;
}
