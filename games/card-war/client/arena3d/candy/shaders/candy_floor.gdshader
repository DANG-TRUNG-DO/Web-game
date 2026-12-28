shader_type spatial;

// Sàn đấu kem dâu xoáy pastel bão hòa cân bằng (không cháy trắng dưới GL Compatibility)
uniform vec4 center_cream : source_color = vec4(0.95, 0.78, 0.76, 1.0);
uniform vec4 mid_pink : source_color = vec4(0.90, 0.62, 0.70, 1.0);
uniform vec4 edge_strawberry : source_color = vec4(0.82, 0.45, 0.60, 1.0);
uniform vec4 swirl_tint : source_color = vec4(0.98, 0.86, 0.84, 1.0);

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);

	float swirl = sin(angle * 3.0 + r * 5.2) * 0.5 + 0.5;
	float swirl2 = cos(angle * 5.0 - r * 3.6) * 0.5 + 0.5;
	vec3 base = mix(center_cream.rgb, mid_pink.rgb, smoothstep(0.15, 0.72, r));
	base = mix(base, edge_strawberry.rgb, smoothstep(0.65, 0.98, r));
	base = mix(base, swirl_tint.rgb, swirl * swirl2 * 0.24 * (1.0 - smoothstep(0.7, 1.0, r)));

	ALBEDO = base;
	ROUGHNESS = 0.85;
	SPECULAR = 0.08;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float band = smoothstep(0.08, 0.40, ndl);
	vec3 shade = mix(vec3(0.78, 0.66, 0.74), vec3(1.0), band);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * shade * 0.56;
}
