shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D visibility_map : filter_linear_mipmap, repeat_disable;
uniform int quality = 2;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

float box(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + radius;
	return min(max(q.x,q.y),0.) + length(max(q,vec2(0.))) - radius;
}

#include "res://arena3d/moon_base/noise.gdshaderinc"
#include "res://arena3d/moon_base/orbit.gdshaderinc"
#include "res://scripts/arena3d/connected_court.gdshaderinc"

vec3 regolith(vec2 p) {
	float grain = .55*noise(.91*p)+.31*noise(2.5*p)+.14*noise(8.7*p);
	vec3 dust = mix(vec3(.522,.529,.726),vec3(.929,.877,.889),grain);
	// Small impact pits in the dust beyond the raised crater rims.
	vec2 uv = p*.67;
	float h = hash(floor(uv));
	vec2 q = fract(uv)-.32-.33*vec2(hash(floor(uv)+2.),hash(floor(uv)-4.));
	float d = length(q);
	float radius = .04+.135*hash(floor(uv)+1.);
	dust += step(.62,h)*(.11*stroke(d-radius,.024)
	        -(.17-q.y*.72)*(1.-smoothstep(radius-.047,radius,d)));
	float path = min(abs(p.y+.43*sin(p.x)),abs(p.x-.29*(p.y+12.)-.38*sin(p.y))+.02);
	if (p.y>8.) path = abs(p.x-1.4*sin(.71*p.y));
	dust = mix(dust, vec3(.964,.804,.567)+.195*(grain-.48),
	           1.-smoothstep(.841,1.11,path+.477*(grain-.5)));
	return dust;
}

vec3 sun_badge(vec2 p) {
	float a = atan(p.y,p.x+.0001);
	float r = length(p);
	vec3 badge = mix(vec3(.387,.363,.459),vec3(.941,.935,.896),.5+.5*sin(2.*a));
	badge += .31*stroke(r-1.263,.036);
	badge = mix(badge,vec3(1.,.833,.523),1.-smoothstep(1.045,1.106,r));
	badge -= .24*stroke(r-1.09,.027);
	float ray = abs(mod(a+.392699,.785398)-.392699);
	float sun = min(r*(cos(ray)+1.775*sin(ray)),r*1.564);
	badge = mix(badge,vec3(.725,.352,.059),1.-smoothstep(.98,1.054,sun));
	badge = mix(badge,vec3(1.,.781,.15),1.-smoothstep(.896,.96,sun));
	badge += .218*stroke(r-.545,.044);
	badge -= .26*stroke(r-.481,.026);
	badge += .13*(1.-smoothstep(.3,.473,length(p+vec2(.13))));
	return badge;
}

void fragment() {
	vec2 p = pos;
	if (length(p)>22.85) discard;
	float outer = box(p,extent,.17);
	float border = box(p,extent+vec2(.51),.667);
	vec3 color;
	if (border > 0.) {
		color = regolith(p);
		color *= 1.-.31*exp(-border*5.5);
	} else {
		float grain = .54*noise(p*.947)+.33*noise(p*2.04)+.13*noise(p*9.);
		vec3 sand = vec3(1.,.826,.548)+vec3(.056,.123,.164)*(grain-.55);
		vec3 trim = p.y>0. ? vec3(.0,.679,.789) : vec3(.991,.26,.207);
		vec3 ink = vec3(.685,.352,.164);
		color = draw_lands(p,sand,vec3(1.,.898,.674)+.13*(grain-.5),ink,trim);
		color += .066*stroke(lane_distance(p)-.064,.028);
		if (outer > .0) {
			float along = abs(p.x)-extent.x>abs(p.y)-extent.y ? p.y : p.x;
			float seam = abs(fract(along*.806+.5)-.5);
			color = mix(vec3(.408,.415,.551),vec3(.903,.925,.99),smoothstep(.07,.16,outer));
			color -= .29*stroke(seam,.014);
			color += .107*stroke(outer-.213,.028);
			color -= .242*stroke(border+.05,.038);
			color = mix(color,trim,stroke(outer-.093,.043));
		} else {
			float stripe = abs(p.y);
			color = mix(color,ink,.38*stroke(stripe-.122,.032));
			color += .098*stroke(stripe-.19,.036);
		}
		if (length(p)<1.31) color = sun_badge(p);
	}
	color += .034*(hash(floor(p*77.))-.5);
	// Static illumination on the left, removable landmark shadows on the right.
	vec2 uv = clamp(p/42.+.5, .002, .998)*vec2(.5,1.);
	float visibility = texture(visibility_map,uv)[quality];
	uv.x += .5;
	ivec2 pixel = ivec2(uv*vec2(textureSize(visibility_map,0)));
	float sector = round(texelFetch(visibility_map,pixel,0).a*255.)-1.;
	visibility *= mix(1.,texture(visibility_map,uv)[quality],coverage_for_sector(CAMERA_POSITION_WORLD,sector));
	visibility = mix(visibility,1.,smoothstep(19.8,20.99,max(abs(p.x),abs(p.y))));
	color *= 1.-vec3(1.36,1.23,.822)*(1.-visibility);
	ALBEDO = mix(color,vec3(.63,.682,.944),.55*smoothstep(14.,26.,length(p)));
}
