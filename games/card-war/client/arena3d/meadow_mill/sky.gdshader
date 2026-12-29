shader_type sky;

void sky() {
	float t = smoothstep(-0.26, 0.14, EYEDIR.y);
	vec3 blue = mix(vec3(.83,.97,1.),vec3(.135,.66,.99),t);
	float sun = max(0.,dot(EYEDIR,normalize(vec3(-.54,.12,-1.))));
	COLOR = mix(blue,vec3(1.,.96,.74),.74*pow(sun,22.));
}
