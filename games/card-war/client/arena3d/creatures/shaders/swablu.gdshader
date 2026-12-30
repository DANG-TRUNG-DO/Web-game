shader_type spatial;
render_mode unshaded, fog_disabled;

// Hướng C soft cel shading for Swablu: linear vertex RGB with baked contact AO,
// soft violet-tinted shadow, subtle sheen, and directional warm-white rim light.
uniform vec3 material_rgb = vec3(1.0);
uniform bool use_colors = true;
uniform sampler2D pattern : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 key_dir = vec3(-0.38, 0.84, 0.54);
uniform vec3 light_tint = vec3(1.025, 1.01, 1.0);
uniform vec3 shadow_tint = vec3(0.763, 0.742, 0.872);
uniform vec3 rim_tint = vec3(1.0, 0.976, 0.925);
uniform float transition : hint_range(0.02, 0.45) = 0.155;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.74;
uniform float sheen : hint_range(0.0, 1.0) = 0.085;

void fragment() {
	vec3 pigment = material_rgb * (use_colors ? COLOR.rgb : vec3(1.0));
	vec3 base = pow(clamp(pigment, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2));
	vec3 detail = texture(pattern, UV).rgb;
	base *= OUTPUT_IS_SRGB ? detail : pow(detail, vec3(1.0 / 2.2));
	vec3 n = normalize(NORMAL);
	vec3 sun = normalize(key_dir);
	float d = dot(n, sun);
	float shade_width = max(transition, 0.75 * fwidth(d));
	float lit = smoothstep(-0.025 - shade_width, -0.025 + shade_width, d);
	float broad = smoothstep(-0.7, 0.8, d);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float edge = 1.0 - facing;
	float light_side = smoothstep(-0.23, 0.6, dot(n.xy, sun.xy));
	float rim = smoothstep(0.405, 0.94, edge) * light_side;
	float highlight = max(dot(n, normalize(sun + VIEW)), 0.0);
	float value = dot(base, vec3(0.27, 0.61, 0.12));
	vec3 paint = mix(vec3(value), base, 1.048);
	vec3 color = paint * mix(shadow_tint, light_tint, mix(lit, broad, 0.29));
	color += vec3(0.036, 0.023, 0.046) * smoothstep(0.38, 0.95, -n.y);
	color += sheen * pow(highlight, 30.0) * rim_tint * smoothstep(0.2, 0.74, value);
	color = mix(color, rim_tint, rim_strength * rim * mix(0.48, 1.0, smoothstep(0.25, 0.66, value)));
	color = clamp(color, vec3(0.0), vec3(1.0));
	if (!OUTPUT_IS_SRGB) {
		color = pow(color, vec3(2.2));
	}
	ALBEDO = mix(color, flash_color.rgb, flash_amount);
}
