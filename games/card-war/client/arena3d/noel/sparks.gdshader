shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float coverage = 1.0;
varying vec2 point;
varying float energy;
varying flat int kind;

void vertex() {
	kind = int(UV2.x+0.5);
	vec3 p = VERTEX;
	vec2 corner = sign(UV);
	float radius = UV2.y;
	// A tiny non-degenerate carrier triangle survives the glTF importer.
	p -= vec3(corner*0.006,0.0);
	point = corner;
	float phase = dot(p.xz,vec2(2.3,-1.4))+p.y*2.64;
	energy = coverage * (0.90+0.10*sin(TIME*2.3+phase));
	if (kind == 2) {
		float t = TIME*(0.58+radius*7.0);
		p.y = mod(p.y-t,12.0);
		p.x += 0.48*sin(t*0.81+phase);
		p.z += 0.27*cos(phase+t*0.65);
		energy *= smoothstep(0.0,1.5,p.y)*smoothstep(3.0,9.0,length(p-CAMERA_POSITION_WORLD));
		energy *= mix(0.25,0.88,smoothstep(7.8,11.5,max(abs(p.x),abs(p.z))));
	} else if (kind == 3) {
		float t = fract(TIME*0.29+VERTEX.y*20.83);
		p.xy += vec2(t*t*1.19+0.16*sin(t*8.0),t*2.36);
		radius *= 0.45+t*1.43;
		energy *= 0.39*(1.0-t)*smoothstep(0.0,0.15,t);
	}
	VERTEX = p + mat3(INV_VIEW_MATRIX)*vec3(corner*radius,kind < 2 ? radius*0.29 : 0.0);
}

void fragment() {
	float r = length(point);
	float strength = max(0.0, 1.0-r);
	if (kind == 2) {
		strength = 1.0-smoothstep(0.25,1.0,r);
	} else if (kind == 3) {
		strength = 1.0-smoothstep(0.06,1.0,r);
	} else {
		strength *= strength*(0.42+0.4*strength);
		if (kind == 1) {
			strength += max(0.0,1.0-r)*exp(-63.0*min(abs(point.x),abs(point.y)));
		}
	}
	ALBEDO = COLOR.rgb;
	ALPHA = strength*energy;
}
