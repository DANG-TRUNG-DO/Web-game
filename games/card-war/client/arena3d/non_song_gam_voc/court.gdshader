shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
uniform sampler2D visibility_map : filter_linear_mipmap, repeat_disable;
uniform float glint = 0.0;
uniform int quality = 2;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.103,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 k = smoothstep(0.,1.,fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),k.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1)),k.x),k.y);
}

float box(vec2 p, vec2 half_size, float r) {
	vec2 q=abs(p)-half_size+r;
	return min(max(q.x,q.y),0.)+length(max(q,vec2(0.)))-r;
}

#include "res://scripts/arena3d/connected_court.gdshaderinc"

#include "res://arena3d/non_song_gam_voc/horizon.gdshaderinc"

void fragment() {
	vec2 p=ground;
	float dist=length(p);
	vec3 data=(texture(fields,p/48.+.5).rgb-.502)*5.2;
	float broad=noise(p*.68);
	float medium=noise(p*3.44);
	float fine=noise(p*10.1);
	float dirt=broad*.48+medium*.28+fine*.24;
	float edge=box(p,extent+vec2(.47),1.65);
	float erosion=(dirt-.5)*1.24;
	float worn=max(-edge,data.g)+erosion;
	float water=data.r+.108*erosion;
	vec3 turf=mix(vec3(.256,.501,.14),vec3(.822,.912,.25),dirt);
	turf=mix(turf,vec3(.94,.705,.14),.83*smoothstep(-.061,.12,data.b+erosion*.21));
	turf*=.89+.14*noise(p*.35-vec2(TIME*.053,0.));
	vec3 dust=mix(vec3(.87,.585,.313),vec3(1.07,.907,.591),.18+dirt*.71);
	dust+=.034*(hash(floor(p*71.))-.5);
	vec3 base=mix(turf,dust,smoothstep(-.28,.32,worn));
	float mote=length(fract(p*5.)-.5);
	base+=vec3(.14,.118,.051)*(1.-smoothstep(.038,.143,mote))*step(.79,hash(floor(p*5.)));
	// Keep the open yard at y=0. The four grooves end softly in grass.
	float seam=min(lane_distance(p),abs(p.y));
	float groove=stroke(seam,.027+.014*medium)*(1.-smoothstep(-.33,.13,edge+.17*erosion));
	base=mix(base,vec3(.449,.206,.095),groove*.56);
	float disc=texture(relief,p/3.14+.5,-.77).r;
	base=mix(base,vec3(.594,.282,.092),disc*(.316+.18*dirt));
	base+=vec3(.082,.113,.032)*disc*glint;
	// Riverbanks, reflected cloud bands, current, wheel spray and koi rings.
	if (water>-.24) {
		float t=TIME;
		float wave=noise(vec2(p.x*2.3+t*.87,p.y*14.2+t*.54));
		float flow=noise(p*vec2(.67,4.5)-vec2(t*.56,0.));
		vec3 river=mix(vec3(.29,.816,.757),vec3(.128,.622,.61),smoothstep(0.,1.9,water));
		river+=vec3(.17,.15,.12)*(flow-.36)+.32*smoothstep(.68,.94,wave*.67+flow*.33);
		float ring=length(p-vec2(-7.53,-13.16));
		float bell=sin(22.*ring-t*6.);
		river+=.35*smoothstep(.86,1.,bell)*(1.-smoothstep(.1,1.53,ring));
		for(int j=0;j<3;j++){
			float a=.84+float(j)*2.03+t*.81;
			float r=length(p-vec2(10.67+float(j)*.86+.39*sin(a),-2.32+.36*cos(a)));
			river+=.097*smoothstep(.9,1.,cos(28.*r-t*4.))*(1.-smoothstep(.22,.78,r));
		}
		base=mix(base,vec3(.58,.435,.194),.56*smoothstep(-.24,-.04,water));
		base=mix(base,river,smoothstep(-.032,.009,water));
		base+=vec3(.14,.118,.094)*(1.-smoothstep(.008,.094,abs(water-.053)));
	}
	float shade=texture(visibility_map,p/42.+.5)[quality];
	shade=mix(shade,1.,smoothstep(19.2,20.94,max(abs(p.x),abs(p.y))));
	float near_side=smoothstep(.49,.72,dot(normalize(CAMERA_POSITION_WORLD.xz),normalize(p+.001)));
	shade=mix(shade,1.,near_side*smoothstep(9.8,13.1,dist));
	base*=1.-vec3(1.14,1.05,.65)*(1.-shade);
	base=mix(base,vec3(.669,.826,.72),smoothstep(17.,35.,dist));
	if(dist>25.){
		vec3 ray=normalize(vec3(p.x,0.,p.y)-CAMERA_POSITION_WORLD);
		base=mix(base,valley_sky(ray,TIME),smoothstep(25.,39.,dist));
	}
	ALBEDO=base;
}
