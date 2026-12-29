shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// All batches share a shader. UV2 selects the surface and stores soft sun
// visibility. Vertex alpha stores baked ambient visibility, never transparency.
varying vec3 world;
varying vec3 normal_ws;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	int kind = int(UV2.x + 0.5);
	float t = TIME;
	float wind = 0.55 + 0.45*sin(t*1.37 - VERTEX.x*.82 - VERTEX.z*.43);
	vec3 n = NORMAL;
	if (kind == 6) {
		VERTEX.x += 1.85*sin(t*.078+VERTEX.z*.13);
	} else if (kind == 11 || kind == 12) {
		float bend = kind == 11 ? UV.x : 1.0;
		VERTEX.x += bend*(.022 + .062*wind + .019*sin(t*3.4 + VERTEX.z*2.0));
	} else if (kind == 13) {
		VERTEX.x += .022*wind*VERTEX.y;
	} else if (kind == 15) {
		VERTEX.y += .075*sin(t*1.02 + VERTEX.z*.52) + .036*VERTEX.y*wind;
		VERTEX.x += .104*sin(t*.58+VERTEX.z*.39);
	} else if (kind == 16) {
		float a = t*.34 + .09*sin(t*1.37);
		mat2 spin = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy += spin*UV - UV;
		n.xy = spin*n.xy;
	} else if (kind == 17) {
		VERTEX.y += .23*sin(t*.53+VERTEX.z);
		VERTEX.x += .49*sin(t*.27+VERTEX.z);
	} else if (kind == 18) {
		float flap = .88*sin(t*16.0+UV.y);
		VERTEX.x += UV.x*(cos(flap)-1.0) + .54*sin(t*.92+UV.y);
		VERTEX.z += abs(UV.x)*sin(flap) + .7*cos(t*.94+UV.y);
		VERTEX.y += .23*sin(t*2.3+UV.y);
	} else if (kind == 19) {
		VERTEX += vec3(.61*sin(t+VERTEX.z),.31*sin(t*1.3+VERTEX.x),1.4*sin(t*.52+VERTEX.x));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_ws = mat3(MODEL_MATRIX) * n;
}

void fragment() {
	int kind = int(UV2.x + 0.5);
	vec3 base = COLOR.rgb;
	vec3 n = normalize(normal_ws);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	vec3 sun = normalize(vec3(-0.48, 0.83, 0.31));
	float gloss = kind == 1 ? 0.85 : 0.14;
	float lit = UV2.y;

	float ndl = dot(n, sun);
	float facing = clamp(dot(v, n), 0.0, 1.0);
	float rim = pow(1.0-facing, 3.0);
	vec3 half_vec = normalize(v+sun);
	float spec = max(dot(n,half_vec), 0.0);
	float key = (0.5 + 0.5*ndl) * (0.45+0.55*lit);
	vec3 color = base * mix(vec3(0.75,0.55,0.75),vec3(1.13,1.10,1.01),key);
	color += vec3(0.16,0.064,0.074)*max(-n.y,0.0);
	color += vec3(0.22,0.23,0.3)*rim*(0.6+0.4*lit);
	color *= mix(vec3(0.64,0.385,0.55),vec3(1.0),COLOR.a);
	color += lit * gloss * (0.19*pow(spec,14.0)+0.56*pow(spec,96.0));
	color += 0.08*gloss*pow(max(0.0,dot(n,normalize(v+vec3(0.82,0.5,-0.2)))),48.0);

	if (kind == 14) {
		float u = clamp((-local_pos.z-9.0)/4.35,0.0,1.0);
		float path = abs(local_pos.x - mix(.65,1.15,u) + .94*sin(u*6.283));
		float width = mix(.73,.4,u);
		float trail = (1.0-smoothstep(width-.07,width+.04,path))*(1.0-smoothstep(13.9,14.4,-local_pos.z));
		color *= .96 + .04*sin(world.z*3.0+sin(world.x*2.0))*cos(world.x*2.5);
		color = mix(color,vec3(.94,.71,.41)*(.9+.1*lit),trail);
	}
	if (kind == 13 || kind == 14 || kind == 11) {
		color *= .94 + .06*sin(world.x*.63 + world.z*.48 - TIME*.31);
		color += vec3(.065,.066,.008)*smoothstep(.2,.95,n.y);
	}
	if (kind == 6 || kind == 15) {
		float light = smoothstep(-.62,.95,ndl*.82+n.y*.18);
		color = mix(vec3(.62,.795,.98),vec3(1.,.997,.98),light);
		if (kind == 15) {
			color *= mix(vec3(.79,.89,.99),vec3(1.),smoothstep(.04,.72,local_pos.y));
			color *= .81 + .19*COLOR.a;
		}
	}
	float haze = smoothstep(10.0,43.0,length(world.xz));
	ALBEDO = mix(color, vec3(0.87,0.935,1.0), (kind == 6 ? .18 : .58)*haze);
}
