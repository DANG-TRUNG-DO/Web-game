shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform sampler2D visibility_map : filter_linear, repeat_disable;
uniform int quality = 2;
varying vec3 world;
varying float coverage;
varying vec3 normal_ws;

void vertex() {
	// Upper bits are a common bearing for every vertex of a tall prop.
	int sector = int(UV2.x+.5) / 32;
	int kind = int(UV2.x+.5) % 32;
	coverage = 1.;
	if (sector > 0) {
		float angle = float(sector-1)*.130899694;
		vec3 dir = normalize(CAMERA_POSITION_WORLD-vec3(0.,1.05,.2));
		float side = dot(normalize(dir.xz),vec2(sin(angle),cos(angle)));
		coverage -= smoothstep(.73,.908,side)*(1.-smoothstep(.31,.39,dir.y));
	}
	vec3 n = NORMAL;
	if (kind == 6 || kind == 14) {
		VERTEX.x += .81*sin(TIME*.21);
		VERTEX.y += (kind == 6 ? .068 : .28)*sin(TIME*.74);
	} else if (kind == 8 || kind == 16) {
		VERTEX.z += UV.x*.154*sin(TIME*3.14-UV.x*7.);
		VERTEX.y += UV.x*.057*sin(TIME*2.59-UV.x*6.);
	} else if (kind == 9) {
		vec2 center = VERTEX.xz - UV;
		float a = TIME*1.62 + .28*center.x + .13*center.y;
		mat2 spin = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xz = center + spin*UV;
		VERTEX.y += .079*sin(a*2.0);
		n.xz = spin*n.xz;
	} else if (kind == 19) {
		VERTEX.y += .047*sin(VERTEX.x*11.0 + TIME*5.49);
	}
	world = VERTEX;
	normal_ws = n;
}

float line_segment(vec2 p, vec2 a, vec2 b) {
	vec2 q = p-a;
	vec2 s = b-a;
	return length(q-s*clamp(dot(q,s)/dot(s,s),0.,1.));
}

float question(vec2 p) {
	// Thick, rounded question stamp and square dot.
	float arc = abs(length(p-vec2(0.,.304))-.269);
	arc = max(arc, .269-p.y);
	float hook = line_segment(p, vec2(.269,.31), vec2(.237,.165));
	hook = min(hook, line_segment(p,vec2(.237,.165),vec2(0.,-.01)));
	hook = min(hook, line_segment(p,vec2(0.,-.01),vec2(0.,-.157)));
	vec2 dot_pos = abs(p+vec2(0.,.536));
	return min(min(arc,hook),max(dot_pos.x,dot_pos.y));
}

float spots(vec2 p, float size) {
	return 1.-smoothstep(size-.017, size+.017, length(p));
}

void fragment() {
	int kind = int(UV2.x+.5) % 32;
	if (coverage < 1.) {
		float noise = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))));
		if (noise >= coverage) discard;
	}
	vec3 n = normalize(normal_ws);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	vec3 sun = normalize(vec3(-.48,.83,.31));
	vec3 base = COLOR.rgb;
	float shine = (kind == 1 || kind == 4 || kind == 9 || kind == 11 || kind == 15) ? .91 : .087;
	float sunlit = UV2.y;
	float ao = COLOR.a;
	if (kind == 17 || kind == 15) {
		ao = mix(.85,1.,ao);
		sunlit = mix(.66,1.,sunlit);
	}
	if (kind == 2) {
		float row = floor(world.y*1.72);
		float tile = mod(floor((world.x + world.z)*1.47)+row,2.);
		base *= .94+.138*tile;
		base += .037*sin(6.3*world.y+sin(world.x*.8+world.z*.73));
	} else if (kind == 3 || kind == 13) {
		if (kind == 3 && world.y < 3.) {
			float contact = texture(visibility_map,world.xz/54.+.5)[quality];
			// Remove the distant island shadows together with the near-side silhouettes.
			vec3 dir = normalize(CAMERA_POSITION_WORLD-vec3(0.,1.05,.2));
			float side = dot(normalize(dir.xz),normalize(world.xz));
			float fade = smoothstep(.61,.86,side)*(1.-smoothstep(.31,.39,dir.y));
			contact = mix(contact,1.,fade);
			float facing = smoothstep(.5,.968,n.y);
			sunlit = mix(sunlit,1.,facing);
			ao = mix(ao,1.,facing);
			base *= 1.-vec3(1.253,1.163,.805)*(1.-contact)*facing;
		}
		float tint = sin(world.x*2.5+world.z*.86)*sin(world.z*3.6-world.y*3.24);
		base += vec3(.046,.042,.012)*tint;
		if (kind == 13) {
			vec2 q = world.xy + vec2(-.56,.39)*world.z;
			q *= 4.64;
			q.x += floor(q.y)*.5;
			float leaf = smoothstep(.31,.58,length(fract(q)-.5));
			base -= vec3(.036,.078,.04)*leaf;
		}
	} else if (kind == 4) {
		vec2 p = vec2(fract(UV.x*6.+.5)-.5, UV.y-.405);
		float spots1 = spots(p,.241);
		float spots2 = spots(vec2((fract(UV.x*4.)-.5)*.865, (UV.y-.815)*1.47),.214);
		base = mix(base,vec3(1.,.993,.931),max(max(spots1,spots2),step(.959,UV.y)));
	} else if (kind == 5 || kind == 17) {
		float row = world.y*(kind == 5 ? 8.5 : 6.);
		vec2 q = fract(vec2((world.x+world.z)*2.91+.5*floor(row),row));
		base *= .91+.09*smoothstep(0.,.13,min(q.x,q.y));
	} else if (kind == 7 || kind == 18) {
		float stripe = smoothstep(-.095,.095,sin(UV.x*37.699+world.y*3.245));
		float dots = spots(fract(UV*vec2(9.,4.))-.5,.217);
		base = mix(base,vec3(1.),kind == 7 ? .127*stripe : .392*dots);
	} else if (kind == 9) {
		sunlit = 1.;
		ao = max(.82,ao);
	} else if (kind == 10) {
		float streams = .5+.5*sin(62.*UV.x+sin(81.*UV.x));
		float flow = .5+.5*cos(UV.y*4.73+TIME*6.7+streams*2.2);
		base = mix(vec3(.142,.661,.936),vec3(.914,1.,1.),.32*flow+.38*streams+.19);
	} else if (kind == 11) {
		vec2 p = UV;
		float aa = clamp(fwidth(p.x)+fwidth(p.y), .013, .08);
		float rim = max(abs(p.x),abs(p.y));
		base = mix(base,vec3(1.,.559,.039),smoothstep(.854,.91,rim));
		base = mix(base,vec3(.638,.273,.05),spots(abs(p)-.712,.066));
		base = mix(base,vec3(.75,.329,.025),1.-smoothstep(.146,.146+aa,question(p+vec2(-.036,.071))));
		base = mix(base,vec3(1.,1.,.976),1.-smoothstep(.131,.131+aa,question(p)));
	} else if (kind == 12) {
		vec2 q = (UV+1.)*.5*vec2(2.,3.);
		q.x += .5*floor(q.y);
		vec2 brick = fract(q);
		vec2 d = min(brick,1.-brick);
		float seam = min(d.x,d.y*.68);
		base *= .44+.56*smoothstep(.026,.053,seam);
		base += .147*smoothstep(.89,.95,brick.y);
	} else if (kind == 14 && COLOR.b < .8) {
		if (world.y > 3.65) {
			base = mix(base, vec3(1.,.97,.86), step(.5,fract(UV.x*8.)));
		}
	} else if (kind == 16) {
		vec2 p = vec2((UV.x-.254)*1.57,UV.y);
		base = mix(base,vec3(1.,.994,.935),spots(p,.247));
		p.x = abs(p.x);
		float m = min(line_segment(p,vec2(.147,-.106),vec2(.096,.095)),
		              line_segment(p,vec2(.096,.095),vec2(0.,-.012)));
		base = mix(base,vec3(.89,.058,.085),1.-smoothstep(.032,.046,m));
	}
	float ndl = dot(n,sun);
	float rim = pow(1.-max(0.,dot(n,v)),3.);
	float key = (.5+.5*ndl)*(.39+.61*sunlit);
	vec3 color = base*mix(vec3(.635,.636,.782),vec3(1.142,1.113,1.014),key);
	color += vec3(.155,.201,.247)*rim*(.61+.39*sunlit);
	color += vec3(.143,.081,.038)*max(0.,-n.y);
	color *= mix(vec3(.591,.57,.64),vec3(1.),ao);
	float spec = max(0.,dot(n,normalize(sun+v)));
	color += shine*sunlit*(.197*pow(spec,16.)+.63*pow(spec,87.));
	if (kind == 6 && base.r > .9) {
		color = mix(vec3(.618,.805,.957),vec3(1.),smoothstep(-.74,.691,ndl));
	}
	if (kind == 9) color += vec3(.24,.132,.015);
	if (kind == 10 || kind == 19) color = mix(color,base,.72);
	if (kind == 4 || kind == 1) color += .078*pow(max(0.,n.y),.75);
	if (kind == 17) color += .105;
	float haze = smoothstep(12.5,40.,length(world.xz));
	ALBEDO = mix(color, vec3(.769,.903,1.), haze*(kind==6 ? .12 : .78));
}
