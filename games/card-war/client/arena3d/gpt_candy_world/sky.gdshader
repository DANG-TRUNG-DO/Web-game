shader_type sky;

void sky() {
	float t = smoothstep(-0.28, 0.115, EYEDIR.y);
	COLOR = mix(vec3(0.98,0.915,0.99), vec3(0.21,0.74,1.0), t);
}
