shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

// The GLB stores linear vertex colors with soft baked contact shadows.
// Paint with a stable camera-space key on every arena, including WebGL.
void fragment() {
	vec3 base = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	vec3 n = normalize(NORMAL);
	vec3 sun = normalize(vec3(-0.42, 0.76, 0.63));
	vec3 half_dir = normalize(sun + VIEW);
	float ndl = dot(n, sun);
	float light = smoothstep(-0.52, 0.78, ndl);
	float rim = pow(1.0 - max(0.0, dot(n, VIEW)), 3.0);
	float spec = pow(max(0.0, dot(n, half_dir)), 53.0);
	vec3 result = base * mix(vec3(0.81, 0.70, 0.77), vec3(1.075, 1.045, 1.01), light);
	result += vec3(1.0, 0.87, 0.82) * (0.25 * spec + 0.11 * rim * light);
	result += vec3(0.06, 0.02, 0.042) * max(0.0, -n.y);
	if (!OUTPUT_IS_SRGB) {
		result = pow(result, vec3(2.2));
	}
	ALBEDO = mix(result, flash_color.rgb, flash_amount);
}
