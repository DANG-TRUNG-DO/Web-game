shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D visibility_map : filter_linear_mipmap, repeat_disable;
uniform vec2 spacing;
uniform int quality = 2;
uniform vec2 half_pad;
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

void fragment() {
	vec2 p = pos;
	float angle = atan(p.y,p.x+0.0001);
	vec2 edge = abs(p*vec2(0.989,1.18));
	float rim = pow(dot(edge*edge,edge*edge),0.25) + 0.095*sin(angle*11.0)+0.14*cos(angle*5.0);
	float dough = noise(p*0.64)*0.62 + noise(p*1.65)*0.29 + noise(p*7.2)*0.09;
	vec3 base = mix(vec3(1.0,0.875,0.636),vec3(1.0,0.716,0.48), smoothstep(1.0,10.1,rim));
	vec3 fondant = mix(vec3(1.0,0.44,0.625),vec3(1.0,0.742,0.825),0.35+0.48*dough);
	base += vec3(0.01,0.075,0.108)*(dough-0.42);
	// A double piped border, with a path winding out to the palace.
	float path = abs(p.x-0.9-1.18*sin(-p.y*0.83+0.3));
	base = mix(base, fondant, smoothstep(9.72,10.24,rim));
	base = mix(base,vec3(1.0,0.92,0.78),line(rim-9.79,0.135)*0.83);
	base = mix(base, vec3(1.0,0.914,0.692), (1.0-smoothstep(0.83,1.03,path))*smoothstep(8.6,10.6,-p.y));
	base += vec3(0.04,0.09,0.075)*line(path-1.11,0.045)*smoothstep(9.6,10.6,-p.y);
	base += vec3(0.045,0.105,0.09)*line(rim-9.38,0.044);
	// Embossed vanilla tiles. The slightly darker edges still leave room
	// for the animated land states and bright hover rings above the plane.
	vec2 local = p - vec2(clamp(round(p.x/spacing.x),-2.0,2.0)*spacing.x, sign(p.y)*spacing.y);
	float d = box(local,half_pad,0.37);
	vec3 trim = p.y > 0.0 ? vec3(0.15,0.72,0.77) : vec3(0.95,0.34,0.41);
	base = mix(base, vec3(1.0,0.932,0.784),0.56*(1.0-smoothstep(-0.15,0.0,d)));
	base = mix(base, vec3(0.76,0.381,0.247),0.32*line(d,0.047));
	base = mix(base, vec3(1.0,0.994,0.88),0.81*line(d+0.083,0.041));
	base = mix(base, trim,0.53*line(d+0.17,0.025));
	vec2 q = abs(local) - half_pad + 0.36;
	base = mix(base, trim,0.63*(1.0-smoothstep(0.07,0.105,abs(q.x)+abs(q.y))));
	// A row of sugar pearls with an inlaid star at the crossover.
	float dots = length(vec2(mod(p.x+0.161,0.322)-0.161,p.y));
	float mid = length(p);
	base = mix(base,vec3(1.0,0.97,0.849), (1.0-smoothstep(0.047,0.083,dots))*(1.0-smoothstep(7.6,8.0,abs(p.x))));
	base = mix(base,vec3(0.92,0.58,0.27),line(mid-0.669,0.039));
	base = mix(base,vec3(1.0,0.972,0.842),1.0-smoothstep(0.59,0.63,mid));
	float star = mid*(1.0+0.305*sin(5.0*angle)) - 0.331;
	base = mix(base, vec3(1.0,0.682,0.174),1.0-smoothstep(-0.02,0.02,star));
	// Fine sugar flecks, fading away with distance.
	float flecks = hash(floor(p*2.65));
	float bead = length(fract(p*2.65)-0.5);
	base += vec3(0.055,0.092,0.09)*(1.0-smoothstep(0.048,0.107,bead))*step(0.71,flecks);
	base += 0.03*(hash(floor(p*96.0))-0.5);
	float visibility = texture(visibility_map, p/42.0 + 0.5)[quality];
	vec2 mask = smoothstep(vec2(19.0),vec2(20.8),abs(p));
	visibility = mix(visibility,1.0,max(mask.x,mask.y));
	base *= 1.0 - vec3(0.82,1.28,0.81)*(1.0-visibility);
	ALBEDO = mix(base,vec3(0.71,0.906,1.0),smoothstep(14.0,32.0,rim));
}
