shader_type sky;

#include "res://arena3d/moon_base/noise.gdshaderinc"

// Project against an orthonormal basis to keep the disks round off axis.
vec2 disk(vec3 ray, vec3 center) {
	vec3 u = normalize(cross(center,vec3(0.,1.,0.)));
	return vec2(dot(ray,u),dot(ray,cross(u,center)));
}

vec3 stars(vec2 uv, float size, float probability) {
	vec2 cell = floor(uv);
	float h = hash(cell);
	vec2 p = abs(fract(uv) - .28 - .44*vec2(hash(cell+3.),hash(cell-7.)));
	float r = length(p)/size;
	float glint = max(.0,1.-r);
	if (h > .981) {
		glint += (.27*exp(-r*.45) + .79*exp(-min(p.x,p.y)*2.1/size-r*.18))*(1.-smoothstep(.08,.26,length(p)));
	}
	return step(probability,h)*glint*mix(vec3(.61,.82,1.),vec3(1.,.85,.59),hash(cell-3.));
}

float ellipse(vec2 p, vec2 center, vec2 radius) {
	return length((p-center)/radius);
}

vec3 earth(vec2 p) {
	float r = length(p);
	float z = sqrt(max(.0,1.-r*r));
	vec3 n = vec3(p,z);
	float key = max(0.,dot(n,vec3(.52,.53,.67)));
	vec2 q = p/(.75+.25*z);
	float hills = .46*noise(q*7.)+.32*noise(q*17.)+.16*noise(q*42.)+.06*noise(q*87.);
	float coast = (hills-.5)*1.5;
	// View across the Atlantic. Shape the two Americas and the west of Africa.
	float land = ellipse(q,vec2(-.68,.46),vec2(.56,.276));
	land = min(land,ellipse(q,vec2(-.74,.2),vec2(.24,.36)));
	land = min(land,ellipse(q,vec2(-.59,-.057),vec2(.27,.079)));
	land = min(land,ellipse(q,vec2(-.286,-.269),vec2(.34,.214)));
	land = min(land,ellipse(q,vec2(-.318,-.49),vec2(.177,.413)));
	land = min(land,ellipse(q,vec2(.968,-.21),vec2(.47,.487)));
	land = min(land,ellipse(q,vec2(.765,.024),vec2(.357,.215)));
	land = min(land,ellipse(q,vec2(.942,.43),vec2(.44,.234)));
	land = min(land,ellipse(q,vec2(.627,.57),vec2(.165,.15)));
	land = min(land,ellipse(q,vec2(.041,.83),vec2(.158,.26)));
	land += coast;
	vec3 sea = mix(vec3(.025,.23,.679),vec3(.07,.769,.995),.74*key+.2*hills);
	sea += vec3(.015,.143,.113)*(1.-smoothstep(.99,1.22,land));
	vec3 soil = mix(vec3(.12,.614,.32),vec3(.784,.953,.274),smoothstep(.39,.86,hills));
	soil = mix(soil,vec3(1.,.816,.38),smoothstep(.2,.67,q.x)*(1.-smoothstep(.05,.35,abs(q.y))));
	vec3 globe = mix(sea,soil,1.-smoothstep(.971,1.017,land));
	globe = mix(globe,vec3(.91,1.,1.),smoothstep(.86,.96,abs(q.y)+.23*coast));
	vec2 w = vec2(q.x+.52*q.y, q.y+.066*sin(q.x*6.+3.*q.y)+.06*coast)*vec2(4.4,12.);
	float clouds = .65*noise(w)+.24*noise(2.2*w)+.11*noise(4.5*w);
	globe = mix(globe,vec3(.985,1.,1.),smoothstep(.547,.75,clouds)*.945);
	globe *= vec3(.27,.39,.63)+vec3(.77,.68,.485)*key;
	globe += vec3(.214,.538,.76)*pow(r,5.);
	return mix(globe,vec3(.78,.984,1.),smoothstep(.95,1.,r));
}

void sky() {
	vec3 ray = EYEDIR;
	vec2 uv = vec2(atan(ray.x,-ray.z+.0001),asin(ray.y));
	vec3 space = mix(vec3(.035,.041,.152),vec3(.19,.179,.43),smoothstep(.05,.33,-ray.y));
	vec2 belt = vec2(uv.x,uv.y+.145-.065*sin(7.*uv.x));
	float gas = noise(belt*9.)*.51+noise(belt*24.)*.34+noise(belt*63.)*.15;
	space += mix(vec3(.083,.49,.694),vec3(.494,.139,.65),noise(belt*5.3))*
	         exp(-abs(belt.y)*12.)*smoothstep(.235,.935,gas);
	space += stars(uv*62.,.057,.51)+stars(uv*16.,.035,.73);
	vec3 center = normalize(vec3(-.181,-.211,-1.));
	if (dot(ray,center)>.93) {
		vec2 p = disk(ray,center)/.11;
		float r = length(p);
		space += vec3(.067,.449,.835)*exp(-abs(r-1.)*5.);
		if (r<1.01) space = mix(space,earth(p),1.-smoothstep(.996,1.01,r));
	}
	vec3 sun = normalize(vec3(.18,-.155,-1.));
	if (dot(ray,sun)>.92) {
		vec2 p = disk(ray,sun)/.032;
		float r = length(p);
		float spokes = pow(.5+.5*cos(12.*atan(p.x,p.y+.0001)),4.);
		space += vec3(1.,.586,.127)*(.47*exp(-.48*r)+.68*exp(-abs(r-1.)*2.2));
		space += vec3(1.,.689,.212)*spokes*.66*exp(-abs(r-1.)*2.8);
		space = mix(space,vec3(1.,.997,.891)-vec3(0.,.062,.468)*r*r,1.-smoothstep(.97,1.03,r));
	}
	COLOR = space;
}
