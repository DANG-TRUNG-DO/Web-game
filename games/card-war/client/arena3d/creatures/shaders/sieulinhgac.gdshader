shader_type spatial;
render_mode unshaded, fog_disabled;

// Keep the biscuit and icing readable under all arena light rigs.
uniform vec3 material_rgb = vec3(1.0);
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 pigment = pow(max(COLOR.rgb * material_rgb, vec3(0.0)), vec3(1.0 / 2.2));
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(vec3(-0.47, 0.79, 0.62));
	float light = smoothstep(-0.65, 0.94, dot(n, key));
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float sheen = pow(max(0.0, dot(n, normalize(key + VIEW))), 24.0);
	vec3 tone = mix(vec3(0.69, 0.64, 0.75), vec3(1.01, 0.985, 0.95), light);
	vec3 paint = pigment * tone + vec3(0.032, 0.020, 0.031);
	paint += (1.0 - paint) * (0.065 * sheen + 0.035 * light * edge * edge);
	paint *= 1.0 - 0.12 * edge * edge;
	// Round the highlights off below pure white, including on the crown.
	vec3 peak = max(paint - 0.80, vec3(0.0));
	paint -= peak * peak / (peak + 0.23);
	if (!OUTPUT_IS_SRGB) {
		paint = pow(paint, vec3(2.2));
	}
	ALBEDO = mix(paint, flash_color.rgb, flash_amount);
}
