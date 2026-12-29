// Screen-independent cloud silhouettes on a cylindrical horizon, periodic at ±PI.
float cloud_bank(vec2 sky_uv, float period, float width) {
	float cell=floor(sky_uv.x);
	float seed=cos(cell*(6.2831853/period)*5.);
	vec2 p=vec2(fract(sky_uv.x)-.5,sky_uv.y-.041*seed);
	p.x*=width*(1.23+.18*seed);
	float shape=length(p*vec2(.75,1.))-.049;
	shape=min(shape,length((p-vec2(.058,-.019))*vec2(.84,1.))-.039);
	shape=min(shape,length((p-vec2(-.07,-.024))*vec2(.83,1.))-.034);
	shape=min(shape,length((p-vec2(-.109,-.038))*vec2(.94,1.))-.023);
	shape=min(shape,length((p-vec2(.108,-.036))*vec2(.88,1.))-.023);
	shape=max(shape,-p.y-.055+.006*cos(p.x*41.));
	return 1.-smoothstep(-.002,.003,shape);
}

vec3 valley_sky(vec3 ray, float clock_time){
	float h=smoothstep(-.231,.036,ray.y);
	vec3 sky=mix(vec3(.99,.965,.834),vec3(.262,.694,.992),h);
	float glow=max(dot(ray,normalize(vec3(-.66,.051,-1.))),0.);
	sky=mix(sky,vec3(1.,.934,.63),.56*pow(glow,22.));
	float azimuth=atan(ray.x,-ray.z)/6.2831853;
	float a=cloud_bank(vec2(azimuth*14.+.38+clock_time*.009,ray.y+.092),14.,.445);
	float b=cloud_bank(vec2(azimuth*11.+.12+clock_time*.013,ray.y-.007),11.,.47);
	vec3 white=mix(vec3(.867,.931,.996),vec3(1.,.997,.966),smoothstep(-.01,.033,ray.y+.065));
	return mix(sky,white,max(.79*a,.85*b));
}
