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
	if (box(p, vec2(11.8,11.42), 3.) > 0.) discard;
	float grain = noise(p*.76)*.58 + noise(p*2.)*.31 + noise(p*8.3)*.11;
	vec3 grass = mix(vec3(.145,.561,.111),vec3(.765,.938,.207),grain);
	float path = min(abs(p.x-.87),abs(p.y+2.6));
	if (p.x > 8.) path = min(abs(p.y-5.47),abs(p.y+8.84));
	grass = mix(grass,vec3(1.,.819,.48)+.26*(grain-.51),
		1.-smoothstep(.75,1.04,path+.417*(grain-.52)));
	float rim = box(p, extent + vec2(.68), 1.093) + .066*sin(p.x*1.9+p.y*.87);
	vec3 sand = mix(vec3(1.,.901,.674),vec3(.933,.728,.426),smoothstep(-7.,.31,rim));
	sand += vec3(.079,.108,.152)*(grain-.5);
	vec3 base = mix(sand,grass,smoothstep(.064,.38,rim));
	base = mix(base,vec3(1.,.944,.723),.944*stroke(rim,.086));
	base *= 1. - .095*stroke(rim+.182,.068);
	vec3 trim = p.y > 0. ? vec3(.028,.615,.528) : vec3(.963,.322,.283);
	base = draw_lands(p, base, vec3(1.,.94,.768), vec3(.537,.341,.164), trim);
	float seed = hash(floor(p*2.06));
	float fleck = length(fract(p*2.06)-.5);
	base += .088*(1.-smoothstep(.036,.109,fleck))*step(.753,seed);
	base += .024*(hash(floor(p*75.))-.5);
	float shadow = texture(visibility_map,p/(54.*scenery_scale)+.5)[quality];
	// The model is stored outside the procedural landscape.
	float contact = length((p-vec2(9.646,8.504))*vec2(.867,1.374));
	shadow *= .731+.269*smoothstep(.266,.99,contact);
	ALBEDO = base*(1.-vec3(1.29,1.13,.834)*(1.-shadow));
}
