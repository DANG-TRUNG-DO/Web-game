shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

float orbit_coverage(vec3 eye, vec2 bearing) {
	vec3 dir = normalize(eye - vec3(0., 1.05, .2));
	float side = dot(normalize(dir.xz), bearing);
	return 1. - smoothstep(.69, .89, side) * (1. - smoothstep(.31, .402, dir.y));
}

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
		coverage = orbit_coverage(CAMERA_POSITION_WORLD, vec2(sin(angle), cos(angle)));
	}
	vec3 n = NORMAL;
	if (kind == 6) {
		VERTEX.x += .75*sin(TIME*.21);
		VERTEX.y += .083*sin(TIME*.74);
	} else if (kind == 22) {
		VERTEX.x += .37*sin(TIME*.83 + VERTEX.y*.746);
		VERTEX.y += .139*sin(TIME*1.32 + VERTEX.y*.22);
	} else if (kind == 24) {
		VERTEX.x += .077*UV.y*sin(TIME*1.91+VERTEX.y+VERTEX.z*.52);
	} else if (kind == 25) {
		float flap = sin(TIME*4.42 + float(sector)*.693);
		VERTEX.y += max(UV.x-.15,0.) * (.33*flap);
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
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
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
	} else if (kind == 20) {
		vec2 q = vec2(UV.x * 5., UV.y * 3.);
		q.x += floor(q.y)*.5;
		vec2 patch_uv = fract(q)-.5;
		base = mix(vec3(1.,.977,.87),base,spots(patch_uv,.279));
		shine = .39;
	} else if (kind == 21) {
		float pulse = .5+.5*sin(7.*world.y+TIME*3.37);
		base = mix(vec3(1.,.183,.021),vec3(1.,.859,.095),pulse);
	} else if (kind == 24) {
		base *= 1.114 - .212 * abs(UV.x);
		base += vec3(.135,.124,.022) * (1.-smoothstep(.029,.076,abs(UV.x)));
		base += .038*sin(46.*(UV.y-abs(UV.x)*.079));
		if (dot(n,v)<0.) n=-n;
	} else if (kind == 25 && dot(n,v)<0.) {
		n=-n;
	} else if (kind == 26) {
		float height = world.y + .17*sin(world.x*2.1+world.z);
		base = mix(vec3(.31,.62,.275),base,smoothstep(.62,1.29,height));
		base = mix(base,vec3(.395,.256,.297),smoothstep(1.6,3.5,height));
	}
	float ndl = dot(n,sun);
	float rim = pow(clamp(1.-dot(n,v),0.,1.),3.);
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
	if (kind == 21) color = base + vec3(.247,.08,0.);
	if (kind == 23) color = color*.83 + vec3(.441,.21,.021);
	if (kind == 22) color = mix(vec3(.442,.466,.55), vec3(.934,.94,.97), .45+.48*ndl);
	float haze = smoothstep(15.,39.,length(world.xz));
	if (kind >= 21 && kind != 24) haze *= .41;
	ALBEDO = mix(color, vec3(.769,.903,1.), haze*(kind==6 ? .12 : .78));
}
