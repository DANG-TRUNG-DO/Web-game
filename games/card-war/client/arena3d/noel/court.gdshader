shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D visibility_map : filter_linear_mipmap, repeat_disable;
uniform int quality = 2;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(0.1031,0.103,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0,1.0,fract(p));
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x),
	           mix(hash(i+vec2(0,1)),hash(i+1.0),f.x), f.y);
}

float box(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p)-half_size+radius;
	return min(max(q.x,q.y),0.0)+length(max(q,vec2(0.0)))-radius;
}

#include "res://scripts/arena3d/connected_court.gdshaderinc"

float flake(vec2 p) {
	// Fold into a 30 degree sector to incise six branches with two barbs each.
	float a = mod(atan(p.y,p.x+0.00001), PI/3.0)-PI/6.0;
	vec2 q = length(p)*vec2(cos(a),abs(sin(a)));
	float d = max(q.y,q.x-0.93);
	d = min(d,max(abs(q.x-q.y-0.53)*0.707,q.y-0.196));
	d = min(d,max(abs(q.x-q.y-0.27)*0.707,q.y-0.149));
	return stroke(d,0.045);
}

void fragment() {
	vec2 p = pos;
	if (length(p)>39.0) {
		discard;
	}
	vec2 q = abs(p);
	float outer = box(p,extent,0.12);
	float grain = noise(p*1.7)*0.5+noise(p*0.49)*0.5;
	vec3 snow = mix(vec3(0.51,0.662,0.957),vec3(0.843,0.93,1.0),grain);
	vec3 gold = vec3(1.0,0.782,0.338);
	vec3 ivory = vec3(1.0,0.983,0.859);
	vec3 deep = vec3(0.134,0.286,0.497);
	vec3 trim = p.y>0.0 ? vec3(0.007,0.397,0.35) : vec3(0.765,0.058,0.19);
	float pool = length(vec2(q.x-9.95,p.y+7.96));
	// Fade pooled light and baked shadows with the silhouette on the near side.
	float near_side = dot(p/max(length(p),0.001),normalize(CAMERA_POSITION_WORLD.xz));
	float props = 1.0-smoothstep(0.48,0.72,near_side)*smoothstep(8.6,9.63,max(q.x,q.y));
	snow = mix(snow,vec3(1.0,0.725,0.398),0.79*exp(-pool*pool*0.46)*props);
	float market = length(vec2(q.x-8.94,p.y+12.14));
	float tree = length(p-vec2(0.25,-13.08));
	snow = mix(snow,vec3(1.0,0.692,0.435),(0.83*exp(-0.156*market*market)+0.71*exp(-0.23*abs(tree-2.1)))*props);
	vec3 ice = mix(vec3(0.481,0.749,0.926),vec3(0.82,0.944,1.0),grain);
	ice += 0.047*cos(0.86*p.y-p.x*0.29);
	ice += 0.049*pow(0.5+0.5*cos(3.7*p.x+1.9*p.y+grain),8.0);
	ice = mix(ice,vec3(0.991,0.698,0.737),0.21*smoothstep(5.3,8.6,-p.y));
	ice = mix(ice,vec3(0.64,1.0,0.97),0.31*smoothstep(4.9,8.52,p.y));
	vec3 base = mix(ice,snow,smoothstep(-0.05,0.04,outer));
	base = draw_lands(p,base,ice,deep,trim);
	float edge = min(lane_distance(p),abs(p.y));
	base += (1.0-smoothstep(-0.1,0.0,outer))*vec3(0.105,0.092,0.082)*stroke(edge-0.105,0.027);
	// Snow crystal embossing on the ten lanes.
	vec2 tile = vec2(mod(p.x+1.75,3.5)-1.75,q.y-4.25);
	base = mix(base,vec3(0.99,1.0,1.0),0.38*flake(tile/1.09)*(1.0-smoothstep(-0.2,0.0,outer)));
	// Satin ribbon with twin gold piping and repeating ivory diamonds.
	float d = outer-0.465;
	float along = q.x-extent.x > q.y-extent.y ? p.y : p.x;
	float diamond = abs(fract(along*1.04+0.5)-0.5)+abs(d);
	base = mix(base,deep,stroke(d,0.477));
	base = mix(base,gold,stroke(d,0.407));
	base = mix(base,trim*(0.91+0.09*cos(16.0*d)),stroke(d,0.338));
	base = mix(base,ivory,0.83*stroke(diamond-0.196,0.032));
	base = mix(base,gold,stroke(diamond,0.079));
	base = mix(base,ivory,0.88*stroke(abs(d)-0.256,0.016));
	// Gold snowflake seal at the centre of the shared edge.
	float r = length(p);
	base = mix(base,deep,stroke(r,0.967));
	base = mix(base,gold,stroke(r,0.927));
	base = mix(base,vec3(0.035,0.415,0.49),stroke(r,0.848));
	base = mix(base,ivory,flake(p/0.805));
	base = mix(base,gold,stroke(r,0.119));
	float rnd = hash(floor(p*2.18));
	float spark = length(fract(p*2.18)-0.5);
	base += (1.0-smoothstep(0.03,0.101,spark))*step(0.77,rnd)*(0.14+0.095*sin(TIME*1.7+39.0*rnd));
	base += 0.022*(hash(floor(p*88.0))-0.5);
	vec2 landscape = p / scenery_scale;
	float visibility = texture(visibility_map,landscape/42.0+0.5)[quality];
	vec2 mask = smoothstep(vec2(19.0),vec2(20.8),abs(landscape));
	base *= 1.0-vec3(1.09,1.02,0.69)*(1.0-visibility)*(1.0-max(mask.x,mask.y))*props;
	ALBEDO = mix(base,vec3(0.273,0.393,0.735),smoothstep(14.0,31.0,length(p)));
}
