shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D visibility_map : filter_linear_mipmap, repeat_disable;
uniform int quality = 2;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 xy = floor(p);
	vec2 k = smoothstep(0.0,1.0,fract(p));
	return mix(mix(hash(xy), hash(xy+vec2(1.0,0.0)), k.x),
	           mix(hash(xy+vec2(0.0,1.0)), hash(xy+vec2(1.0)), k.x), k.y);
}

float line(float d, float w) {
	return 1.0-smoothstep(w-0.018, w+0.018, abs(d));
}

float box(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + radius;
	return min(max(q.x,q.y),0.0)+length(max(q,vec2(0.0)))-radius;
}

#include "res://scripts/arena3d/connected_court.gdshaderinc"

void fragment() {
	vec2 p = pos;
	float angle = atan(p.y,p.x+0.0001);
	float rim = 9.79 + box(p, extent + vec2(1.16), 1.85)
		+ 0.065*sin(angle*11.0) + 0.075*cos(angle*5.0);
	float grain = noise(p*0.64)*0.62 + noise(p*1.65)*0.29 + noise(p*7.2)*0.09;
	vec3 base = mix(vec3(1.0,0.91,0.708),vec3(0.92,0.76,0.48), smoothstep(1.0,10.1,rim));
	vec3 grass = mix(vec3(0.16,0.61,0.31),vec3(0.77,0.96,0.34),0.16+0.77*grain);
	base += vec3(0.01,0.075,0.108)*(grain-0.42);
	// A double border, with a path winding out to the landmark.
	float shade = noise(p*.32 - vec2(TIME*.08,0.0));
	grass *= .86 + .14*smoothstep(.18,.67,shade);
	float path = abs(p.x-.76);
	base = mix(base, grass, smoothstep(9.72,10.24,rim));
	base = mix(base,vec3(1.0,0.92,0.78),line(rim-9.79,0.135)*0.83);
	base = mix(base, vec3(1.0,0.914,0.692), (1.0-smoothstep(0.83,1.03,path))*smoothstep(9.85,10.65,-p.y));
	base += vec3(0.04,0.09,0.075)*line(path-1.11,0.045)*smoothstep(9.95,10.65,-p.y);
	base += vec3(0.045,0.105,0.09)*line(rim-9.38,0.044);
	vec3 trim = p.y > 0.0 ? vec3(0.0,0.59,0.53) : vec3(0.95,0.34,0.41);
	base = draw_lands(p, base, vec3(1.0,0.974,0.82), vec3(0.558,0.391,0.194), trim);
	// Fine stone flecks, fading away with distance.
	float flecks = hash(floor(p*2.65));
	float bead = length(fract(p*2.65)-0.5);
	base += vec3(0.055,0.092,0.09)*(1.0-smoothstep(0.048,0.107,bead))*step(0.71,flecks);
	base += 0.03*(hash(floor(p*96.0))-0.5);
	vec2 landscape = p / scenery_scale;
	float visibility = texture(visibility_map, landscape/42.0 + 0.5)[quality];
	vec2 mask = smoothstep(vec2(19.0),vec2(20.8),abs(landscape));
	visibility = mix(visibility,1.0,max(mask.x,mask.y));
	base *= 1.0 - vec3(0.82,1.28,0.81)*(1.0-visibility);
	ALBEDO = mix(base,vec3(0.71,0.906,1.0),smoothstep(14.0,32.0,rim));
}
