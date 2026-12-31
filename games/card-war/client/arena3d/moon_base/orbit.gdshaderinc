// Each large prop and its shadow share one of 48 bearings around the board.
// Remain fully visible from above, clear the near side at grazing angles.
float coverage_for_sector(vec3 eye, float sector) {
	if (sector < .5) return 1.;
	vec3 dir = normalize(eye - vec3(0.,1.05,.2));
	float angle = (sector-1.)*.130899694;
	float side = dot(normalize(dir.xz),vec2(sin(angle),cos(angle)));
	return 1.-smoothstep(.725,.79,side)*(1.-smoothstep(.436,.48,dir.y));
}
