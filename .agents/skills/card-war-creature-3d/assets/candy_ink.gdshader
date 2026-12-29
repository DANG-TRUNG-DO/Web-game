shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

// A separate next_pass material. Width is in local mesh units.
uniform vec3 material_rgb = vec3(1.0);
uniform bool use_colors = true;
uniform float outline_width : hint_range(0.0, 0.03) = 0.0036;
uniform float min_pixels : hint_range(0.0, 2.0) = 0.8;
uniform float edge_lift : hint_range(0.0, 1.0) = 0.32;

void vertex() {
    vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    float scale_y = max(0.0001, length(MODELVIEW_MATRIX[1].xyz));
    float pixels_per_unit = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * scale_y / (2.0 * max(abs(clip.w), 0.001));
    float thickness = min(2.1 * outline_width, max(outline_width, min_pixels / max(0.001, pixels_per_unit)));
    VERTEX += NORMAL * thickness;
}
void fragment() {
    vec3 pigment = material_rgb * (use_colors ? COLOR.rgb : vec3(1.0));
    vec3 base = pow(clamp(pigment, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2));
    vec3 ink = base * vec3(0.345, 0.296, 0.374) + vec3(0.096, 0.072, 0.123);
    float top = smoothstep(0.0, 0.85, dot(normalize(NORMAL).xy, vec2(-0.4, 0.88)));
    ink = mix(ink, base, edge_lift * top);
    if (!OUTPUT_IS_SRGB) {
        ink = pow(ink, vec3(2.2));
    }
    ALBEDO = ink;
}
