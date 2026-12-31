shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D visibility_map : filter_linear, repeat_disable;
uniform int quality = 2;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

void fragment() {
	vec2 p = pos;
	if (length(p) > 31.) discard;
	vec4 shade = texture(visibility_map,p/54.+.5);
	float time = TIME * 1.36;
	float waves = sin(p.y*11.7 + sin(p.x*3.1 - time) + time)
	            + sin(p.x*2.7 + p.y*19.24 - time + cos(p.y*3.4 + time));
	float depth = 0.5 + 0.5 * sin(p.x*.54 + cos(p.y*.92+time*.33));
	vec3 base = mix(vec3(.049,.586,.829), vec3(.164,.83,.854), depth);
	base += .033 * waves;
	base += vec3(.324,.345,.268) * smoothstep(1.71,1.995,waves);
	vec2 edge = max(abs(p) - vec2(8.8,8.42),vec2(0.0));
	float shore = length(edge) - 2.99 + .044*waves;
	base = mix(base, vec3(.84,1.,1.), 1.0-smoothstep(.042,.19, shore));
	base += .16 * (1.0-smoothstep(.015,.069,abs(shore-.383)));
	float tide = shade.a + .037*waves;
	base = mix(base,vec3(.852,.996,1.),1.-smoothstep(.52,.81,tide));
	base *= .41+.59*shade[quality];
	float d = min(length(p-vec2(-6.59,-14.21)),length(p-vec2(-9.5,-13.53)));
	float foam = abs(fract(d*1.858-TIME*.92)-.5);
	base += vec3(.44,.35,.18)*(1.-smoothstep(.02,.14,foam))*(1.-smoothstep(.45,1.86,d));
	// Broad concentric ripples around the swimming dinosaur.
	vec2 q = p-vec2(.68,-15.49);
	float radius = length(vec2(.6*q.x,q.y)) + .028*waves;
	float ripple = abs(fract(radius*1.941-TIME*.647)-.5);
	base += .33 * (1.-smoothstep(.03,.141,ripple))*(1.-smoothstep(.89,1.685,radius));
	ALBEDO = mix(base,vec3(.742,.913,1.),smoothstep(21.,31.,length(p)));
}
