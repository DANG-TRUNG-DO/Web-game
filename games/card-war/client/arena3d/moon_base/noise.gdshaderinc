float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 xy = floor(p);
	vec2 k = smoothstep(0., 1., fract(p));
	return mix(mix(hash(xy), hash(xy+vec2(1.,0.)), k.x),
	           mix(hash(xy+vec2(0.,1.)), hash(xy+vec2(1.)), k.x), k.y);
}
