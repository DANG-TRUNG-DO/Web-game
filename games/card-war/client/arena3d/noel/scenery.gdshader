shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float coverage = 1.0;
varying vec3 world;
varying vec3 normal_ws;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_ws = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	if (coverage < 1.0 && coverage < fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))))) {
		discard;
	}
	int kind = int(UV2.x + 0.5);
	vec3 base = COLOR.rgb;
	vec3 n = normalize(normal_ws);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world);
	vec3 moon = normalize(vec3(-0.48, 0.83, 0.31));
	float lambert = dot(n, moon);
	float key = (0.5 + 0.5*lambert) * (0.48 + 0.52*UV2.y);
	float facing = max(dot(v,n), 0.0);
	float rim = pow(1.0-min(1.0,facing), 3.0);
	float gloss = 0.1;
	if (kind == 1 || kind == 7) {
		gloss = kind == 1 ? 0.51 : 1.0;
	} else if (kind == 2 || kind == 10) {
		float y = world.y * 3.3;
		float plank = smoothstep(0.012,0.09,fract(y));
		float brick = fract(dot(world.xz,vec2(1.38,1.63)) + 0.5*floor(y));
		if (kind == 10) {
			plank = min(plank,smoothstep(0.02,0.10,brick));
		}
		base *= 0.58+0.42*plank;
		base += 0.072*cos(6.283*(fract(y)-0.21));
	} else if (kind == 3) {
		float wave = cos(TAU*(UV.y+UV.x));
		base = mix(base,vec3(1.0,0.978,0.925), smoothstep(-0.13,0.13,wave));
		gloss = 0.83;
	} else if (kind == 9) {
		base *= 0.92+0.08*cos(16.0*world.y+3.0*world.x);
		gloss = 0.33;
	}
	vec3 col = base * mix(vec3(0.54,0.47,0.76),vec3(1.06,1.035,1.13),key);
	if (kind == 6) {
		// Blue moonlight and the warm reflected light on the underside of the snow.
		col = base * mix(vec3(0.36,0.405,0.76),vec3(0.945,0.998,1.0),key);
		col += vec3(0.11,0.045,0.028)*max(-n.y,0.0);
	}
	float radius = length(world.xz);
	float warm = 1.0-smoothstep(0.2,4.9,length(vec2(abs(world.x)-9.5,world.z+12.0)));
	warm += 1.0-smoothstep(0.0,3.9,length(world.xz-vec2(0.25,-13.08)));
	warm += 1.0-smoothstep(0.0,2.8,length(vec2(abs(world.x)-10.0,world.z+7.96)));
	col += warm * vec3(0.184,0.083,0.021)*(0.45+0.55*base.r);
	col += vec3(0.14,0.195,0.28)*rim*(0.6+0.4*UV2.y);
	col *= mix(vec3(0.47,0.39,0.62),vec3(1.0),COLOR.a);
	float spec = max(dot(n,normalize(moon+v)),0.0);
	col += gloss * (0.23*pow(spec,11.0)+0.64*pow(spec,75.0))*UV2.y;
	col += gloss * vec3(0.95,0.57,0.16)*pow(max(dot(n,normalize(v+vec3(0.86,0.36,0.24))),0.0),16.0);
	if (kind == 4) {
		col = mix(vec3(1.0,0.55,0.087),base*vec3(1.25,1.24,0.91), 0.64+0.32*sin(world.y*3.78));
	}
	float haze = smoothstep(14.0,34.0,radius);
	col *= 1.0-vec3(0.59,0.51,0.21)*haze;
	ALBEDO = mix(col,vec3(0.16,0.234,0.573),haze*0.5);
	if (kind == 8) {
		ALBEDO = mix(base*vec3(0.63,0.62,0.81),base,key) + vec3(0.08,0.043,0.019);
	} else if (kind == 5) {
		ALBEDO = base*1.21+vec3(0.17,0.165,0.09);
	}
}
