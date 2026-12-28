shader_type spatial;
render_mode unshaded, cull_front;

// Viền mực hoạt hình màu nâu cacao đậm (inverted hull outline) cho prop hero
uniform vec4 outline_color : source_color = vec4(0.26, 0.14, 0.18, 1.0);
uniform float outline_width : hint_range(0.002, 0.08) = 0.028;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
