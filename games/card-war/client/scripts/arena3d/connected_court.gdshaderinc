uniform float scenery_scale = 1.0;
uniform vec2 extent;
uniform vec4 seams[49];

float stroke(float d, float width) {
	float aa = max(0.012, 0.55 * fwidth(d));
	return 1.0 - smoothstep(width - aa, width + aa, abs(d));
}

float lane_distance(vec2 p) {
	float sample_z = clamp(p.y / extent.y + 1.0, 0.0, 2.0) * 24.0;
	int i = min(int(sample_z), 47);
	vec4 edges = mix(seams[i], seams[i+1], sample_z - float(i));
	vec4 distances = abs(p.x - edges);
	return min(min(distances.x, distances.y), min(distances.z, distances.w));
}

vec3 draw_lands(vec2 p, vec3 base, vec3 tile, vec3 ink, vec3 trim) {
	float lane = lane_distance(p);
	float outer = box(p, extent, 0.12);
	float inside = 1.0 - smoothstep(-0.03, 0.03, outer);
	base = mix(base, tile, inside * 0.62);
	base = mix(base, trim, inside * 0.055);
	float seam = min(lane, abs(p.y));
	base = mix(base, ink, inside * 0.54 * stroke(seam, 0.044));
	base = mix(base, ink, 0.65 * stroke(outer, 0.055));
	base = mix(base, trim, 0.78 * stroke(outer - 0.13, 0.048));
	return base;
}
