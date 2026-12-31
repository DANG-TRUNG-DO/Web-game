shader_type sky;

void sky() {
	float t = smoothstep(-0.258, -0.051, EYEDIR.y);
	vec3 blue = mix(vec3(.925,1.,.972),vec3(.165,.674,.992),t);
	float sun = max(0.,dot(EYEDIR,normalize(vec3(-.52,.15,-1.))));
	COLOR = mix(blue, vec3(1.,.996,.857), .48*pow(sun, 24.0));
}
