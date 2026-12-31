shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

#include "res://arena3d/moon_base/orbit.gdshaderinc"

varying vec3 world;
varying vec3 normal_ws;
varying float coverage;

void vertex() {
	// UV2.x holds a five-bit surface id plus a common bearing for tall assemblies.
	int code = int(UV2.x+.5);
	int kind = code % 32;
	coverage = coverage_for_sector(CAMERA_POSITION_WORLD,float(code / 32));
	if (kind == 10 || kind == 11) {
		VERTEX.y += .104*sin(TIME*1.68);
	} else if (kind == 12) {
		VERTEX.y += .139*sin(TIME*2.26);
	} else if (kind == 15) {
		VERTEX.z += UV.x*.153*sin(TIME*3.45-UV.x*5.);
	}
	world = VERTEX;
	normal_ws = NORMAL;
}

void fragment() {
	if (coverage < 1.) {
		float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
		if (grain >= coverage) discard;
	}
	int kind = int(UV2.x+.5) % 32;
	vec3 n = normalize(normal_ws);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	vec3 sun = normalize(vec3(-.48,.83,.31));
	vec3 base = COLOR.rgb;
	float ao = COLOR.a;
	float light = UV2.y;
	float gloss = .075;
	if (kind==1 || kind==2 || kind==4 || kind==13 || kind==17) gloss = .86;
	if (kind==5) {
		vec2 grid = abs(fract((UV+.99)*vec2(3.,2.))-.5);
		base = mix(base, vec3(.58,.84,1.), smoothstep(.439,.49,max(grid.x,grid.y)));
	} else if (kind==6) {
		float squares = mod(floor(world.y*1.49)+floor((world.x+world.z)*1.42),2.);
		base = mix(vec3(.851,.325,.205),vec3(1.,.667,.304),squares);
	} else if (kind==7 || kind==16) {
		float mottling = sin(5.*world.x+2.7*world.y)*cos(world.z*6.11+world.y);
		base += .032*mottling;
	} else if (kind==9) {
		base = mix(base,vec3(.195,.171,.252),step(.52,fract(UV.x*22.+UV.y*.55)));
	} else if (kind==15) {
		vec2 p = (UV-.5)*vec2(1.66,1.);
		float crescent = max(length(p)-.357,.318-length(p-vec2(.14,.108)));
		base = mix(base,vec3(1.,.921,.37),1.-smoothstep(-.02,.02,crescent));
	} else if (kind==17) {
		base *= .83+.17*smoothstep(.0,.036,abs(fract(UV.x*12.+.5)-.5));
	}
	float ndl = dot(n,sun);
	float rim = pow(1.-clamp(dot(n,v),0.,1.),3.);
	float key = (.5+.5*ndl)*(.31+.69*light);
	vec3 color = base*mix(vec3(.53,.532,.742),vec3(1.149,1.106,1.026),key);
	color += vec3(.119,.176,.252)*rim;
	color += vec3(.218,.13,.064)*max(0.,-n.y);
	color *= mix(vec3(.44,.44,.605),vec3(1.),ao);
	float spec = max(0.,dot(n,normalize(sun+v)));
	color += gloss*light*(.32*pow(spec,18.)+.78*pow(spec,103.));
	if (kind==10 && n.y>.48) {
		color -= vec3(.079,.064,.049)*smoothstep(.48,.93,n.y);
		color += .051*cos(UV.x*37.699);
	} else if (kind==3 || kind==11 || kind==14) {
		float pulse = kind==14 ? .065*sin(TIME*3.) : .0;
		color = base*(1.+pulse)+vec3(.37,.195,.021)*(1.-rim)+.47*pow(spec,16.);
	} else if (kind==8) {
		color = base*(.69+.42*UV.y) + vec3(.12,.39,.52)*rim;
		color += vec3(.64,.67,.71)*pow(max(0.,UV.y),4.);
		color += .21*smoothstep(.89,.99,sin(world.y*3.5-TIME*2.6));
	} else if (kind==12) {
		color += vec3(.44,.27,.035)+.43*pow(spec,9.);
	} else if (kind==4 || kind==13) {
		color += vec3(.052,.235,.34)*smoothstep(-.2,.71,n.y);
		color += .52*pow(max(0.,dot(n,normalize(v+vec3(.1,.63,0.)))),54.);
	}
	float haze = smoothstep(13.6,26.,length(world.xz));
	ALBEDO = mix(color,vec3(.608,.67,.926),haze*.56);
}
