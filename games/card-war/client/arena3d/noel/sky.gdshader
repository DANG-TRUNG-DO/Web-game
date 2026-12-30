shader_type sky;

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(0.1031,0.103,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void sky() {
	vec3 d = EYEDIR;
	vec2 p = vec2(atan(d.x,-d.z),d.y);
	vec3 sky_color = mix(vec3(0.435,0.553,0.931),vec3(0.039,0.045,0.24),smoothstep(-0.241,-0.045,p.y));
	float arc = p.y+0.12 + 0.027*sin(p.x*8.0+TIME*0.113)+0.014*sin(p.x*14.0);
	float aurora = exp(-abs(arc)*25.0)*(0.7+0.18*sin(89.0*p.x+TIME*0.2));
	sky_color += vec3(0.04,0.55,0.393)*aurora;
	vec2 cell = p*82.0;
	float h = hash(floor(cell));
	float star = length(fract(cell)-vec2(0.22+0.56*h,0.49));
	sky_color += step(0.85,h)*(1.0-smoothstep(0.008,0.122,star))*(0.72+0.26*sin(TIME*2.1+311.0*h));
	vec2 moon = p-vec2(0.167,-0.097);
	float crescent = (1.0-smoothstep(0.023,0.024,length(moon))) * smoothstep(0.020,0.021,length(moon-vec2(0.009,0.008)));
	sky_color += vec3(1.0,0.88,0.56)*(0.48*exp(-length(moon)*33.0)+crescent);
	COLOR = sky_color;
}
