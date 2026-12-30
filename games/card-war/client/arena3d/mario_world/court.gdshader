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


vec3 medallion(vec2 p) {
	float d = length(p);
	float angle = atan(p.x, -p.y+.0001);
	vec3 color = mix(vec3(.85,.54,.31),vec3(1.,.839,.56),step(0.,sin(angle*16.))*.45);
	color *= 1.-.24*stroke(d-1.194,.032);
	color = mix(color,vec3(1.,.854,.56),smoothstep(-1.05,-1.01,-d));
	color += .148*stroke(d-1.067,.022);
	// Fold the five points onto one edge to shade a bevel around the star.
	float a = abs(mod(angle+.628319,1.256637)-.628319);
	float star = d*(cos(a)+1.40*sin(a));
	color = mix(color,vec3(.72,.339,.055),1.-smoothstep(.955,1.05,star));
	color = mix(color,vec3(1.,.988,.694),1.-smoothstep(.864,.942,star));
	color = mix(color,mix(vec3(1.,.644,.01),vec3(1.,.946,.112),smoothstep(.27,1.64,1.0-p.y)),
	            1.-smoothstep(.76,.885,star));
	vec2 eyes = vec2(abs(p.x)-.124,p.y+.074);
	color = mix(color,vec3(.28,.123,.054),1.-smoothstep(.046,.069,length(eyes*vec2(1.,.42))));
	color += .46*(1.-smoothstep(.008,.034,length(eyes+vec2(.0,.06))));
	return color;
}

void fragment() {
	vec2 p = pos;
	float edge = box(p, vec2(11.8,11.42), 3.);
	if (edge > 0.) discard;
	float grain = .53*noise(p*.847)+.34*noise(p*2.467)+.13*noise(p*11.);
	vec3 grass = mix(vec3(.275,.635,.124),vec3(.752,.939,.217),grain);
	float path = min(abs(p.x+5.25*smoothstep(9.,11.6,-p.y)),abs(p.y));
	if (p.y < -8.9) path = min(path,abs(p.x+.145));
	float stones = hash(floor(p*3.2));
	float speck = length(fract(p*3.2)-.5);
	float grit = (1.-smoothstep(.066,.163,speck))*step(.81,stones);
	grass += .092*grit + .043*sin(1.4*p.x+.494*p.y)*cos(p.y*.976);
	grass = mix(grass, vec3(.964,.795,.449)+.15*(grain-.5)-.14*grit,
	            1.-smoothstep(.82,1.06,path+.391*(grain-.5)));
	float border = box(p,extent+vec2(.39),.636);
	vec3 terra = vec3(.81,.427,.239);
	vec3 base = vec3(.966,.801,.599) + vec3(.097,.137,.188)*(grain-.515);
	base += .029*hash(floor(p*7.44));
	base += .029*step(.52,noise(p*1.7));
	float lane = lane_distance(p);
	float outer = box(p,extent,.18);
	float width = min(lane,-outer);
	float end = min(abs(p.y)-.61,extent.y-abs(p.y));
	vec2 q = vec2(width,end)-.52;
	float edge_in = length(min(q,vec2(.0))) - max(0.,min(q.x,q.y));
	float inset = .52-edge_in;
	float sx = width<end ? p.y : p.x;
	float dash = 1.-smoothstep(.308,.41,abs(fract(sx*1.82)-.5));
	float ink = stroke(inset-.21,.058) * (.18+.82*dash);
	base += vec3(.045,.054,.051) * smoothstep(.09,.34,inset);
	vec3 trim = p.y > 0. ? vec3(.034,.559,.496) : vec3(.871,.26,.139);
	base = mix(base,mix(vec3(.569,.294,.159),trim,.215),ink*.66);
	base = mix(base,vec3(.734,.464,.281), .22*stroke(lane,.029));
	base += .076*stroke(lane-.042,.023);
	// Terracotta brick courses frame the court and mark the river crossing.
	if (outer > .012 || abs(p.y)<.605) {
		vec2 brick = abs(p.y)<.605 ? vec2(p.x*1.68,p.y*2.48+.5)
		                           : vec2((abs(p.x)>extent.x ? p.y : p.x)*1.932, outer*2.68);
		vec2 bevel = min(fract(brick),1.-fract(brick));
		float bevel_d = min(bevel.x,bevel.y);
		base = mix(terra,vec3(1.,.735,.439),hash(floor(brick))*.936);
		base *= .715+.285*smoothstep(.009,.062,bevel_d);
		base += .084*line(bevel_d-.078,.018);
	}
	if (length(p)<1.244) base = medallion(p);
	base = mix(base,grass,smoothstep(-.021,.02,border));
	base *= 1.-.137*stroke(border-.035,.035);
	base += .026*(hash(floor(p*82.))-.5);
	float visibility = texture(visibility_map, p/(54.*scenery_scale)+.5)[quality];
	ALBEDO = base*(1.-vec3(1.24,1.04,.79)*(1.-visibility));
}
