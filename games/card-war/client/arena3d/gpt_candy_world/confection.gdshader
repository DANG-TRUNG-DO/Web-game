shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// All batches share a shader. UV2 selects the confection and stores soft sun
// visibility. Vertex alpha stores baked ambient visibility, never transparency.
varying vec3 world;
varying vec3 normal_ws;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_ws = mat3(MODEL_MATRIX) * NORMAL;
	if (abs(UV2.x - 6.0) < 0.1) {
		VERTEX.x += 0.64 * sin(TIME * 0.19 + world.z * 0.25);
	} else if (abs(UV2.x - 8.0) < 0.1) {
		VERTEX.z += UV.x * 0.12 * sin(TIME * 3.2 - UV.x * 5.0);
		VERTEX.y += UV.x * 0.045 * cos(TIME * 3.2 - UV.x * 5.0);
	}
}

float sugar(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	int kind = int(UV2.x + 0.5);
	vec3 base = COLOR.rgb;
	vec3 n = normalize(normal_ws);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	vec3 sun = normalize(vec3(-0.48, 0.83, 0.31));
	float gloss = kind == 1 ? 0.85 : 0.14;
	float shade = 1.0;
	float lit = UV2.y;
	if (kind == 2) {
		// Cross-hatched waffle with toasted recesses and a lit upper lip.
		vec2 uv = vec2(UV.x + UV.y, UV.x - UV.y);
		vec2 d = abs(fract(uv) - 0.5);
		float edge = max(d.x, d.y);
		float ridge = smoothstep(0.31, 0.445, edge);
		base = mix(base * vec3(0.94, 0.79, 0.68), vec3(1.0, 0.805, 0.49), ridge);
		shade = 1.0 - 0.14 * smoothstep(0.14, 0.33, edge) * (1.0 - ridge);
	} else if (kind == 3) {
		float a = cos(TAU * (UV.x + UV.y));
		base = mix(base, vec3(1.0, 0.977, 0.88), smoothstep(-0.09, 0.09, a));
		shade = 1.0 - 0.13 * exp(-9.0 * a*a);
		gloss = 0.8;
	} else if (kind == 4) {
		// Rounded discs have a continuous spiral on both faces.
		float y = UV.y * 2.0 - 1.0;
		vec2 p = vec2(sin(TAU * UV.x) * sqrt(max(0.0, 1.0-y*y)), y);
		float r = length(p);
		float a = atan(p.y, p.x + 0.00001) + r*15.6;
		float groove = cos(2.0 * a);
		base = mix(base, vec3(1.0, 0.985, 0.94), smoothstep(-0.09, 0.09, sin(a)));
		base += vec3(0.09, 0.035, 0.06) * sin(2.0*a);
		shade = 1.0 - 0.21 * smoothstep(0.65, 1.0, groove);
		gloss = 0.85;
		n = normalize(n + vec3(p.x,p.y,0.0)*sin(2.0*a)*0.32);
	} else if (kind == 5) {
		float u = UV.x + sin(UV.y*1.3 - TIME*1.6 + UV.x*9.0)*0.017;
		float ripple = sin(43.0*u) + 0.38 * sin(61.0*u + UV.y - TIME);
		base += vec3(0.082,0.054,0.032) * ripple;
		base += 0.23 * smoothstep(0.43,0.5,abs(u-0.5));
		n = normalize(n + vec3(0.26*ripple,0.05*cos(TIME-UV.y),0.0));
		gloss = 0.9;
	} else if (kind == 10) {
		shade = 0.95 + 0.1*sugar(floor((world.xy+world.zy*0.55)*74.0));
	}

	float ndl = dot(n, sun);
	float facing = clamp(dot(v, n), 0.0, 1.0);
	float rim = pow(1.0-facing, 3.0);
	vec3 half_vec = normalize(v+sun);
	float spec = max(dot(n,half_vec), 0.0);
	float key = (0.5 + 0.5*ndl) * (0.45+0.55*lit);
	vec3 color = base * shade * mix(vec3(0.75,0.55,0.75),vec3(1.13,1.10,1.01),key);
	color += vec3(0.16,0.064,0.074)*max(-n.y,0.0);
	color += vec3(0.22,0.23,0.3)*rim*(0.6+0.4*lit);
	color *= mix(vec3(0.64,0.385,0.55),vec3(1.0),COLOR.a);
	color += lit * gloss * (0.19*pow(spec,14.0)+0.56*pow(spec,96.0));
	color += 0.08*gloss*pow(max(0.0,dot(n,normalize(v+vec3(0.82,0.5,-0.2)))),48.0);

	if (kind == 6) {
		color = mix(vec3(0.71,0.826,1.0),vec3(1.0,0.996,0.98),smoothstep(-0.87,0.54,ndl));
	} else if (kind == 7 || kind == 9 || kind == 8) {
		color = base;
	}
	float haze = smoothstep(10.0,43.0,length(world.xz));
	ALBEDO = mix(color, vec3(0.87,0.935,1.0), (kind == 7 || kind == 9 ? 0.16 : 0.46)*haze);
}
