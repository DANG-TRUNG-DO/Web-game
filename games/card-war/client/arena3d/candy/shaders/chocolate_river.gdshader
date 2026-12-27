shader_type spatial;

// Dòng sông socola / siro dâu chảy mượt
uniform vec4 base_color : source_color = vec4(0.42, 0.22, 0.14, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.66, 0.42, 0.30, 1.0);
uniform float flow_speed : hint_range(0.05, 1.5) = 0.28;

void fragment() {
	float t = TIME * flow_speed;
	float wave = sin(UV.y * 18.0 - t * 6.0 + sin(UV.x * 8.0) * 1.2) * 0.5 + 0.5;
	float foam = smoothstep(0.36, 0.48, abs(UV.x - 0.5));
	vec3 col = mix(base_color.rgb, highlight_color.rgb, smoothstep(0.62, 0.85, wave) * 0.55);
	col = mix(col, vec3(0.98, 0.90, 0.86), foam * 0.45);
	ALBEDO = col;
	ROUGHNESS = 0.22;
	SPECULAR = 0.65;
}
