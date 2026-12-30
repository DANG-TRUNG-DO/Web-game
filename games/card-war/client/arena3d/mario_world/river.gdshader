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
	vec3 base = mix(vec3(.127,.526,.765), vec3(.279,.778,.914), depth);
	base += .033 * waves;
	base += vec3(.324,.345,.268) * smoothstep(1.71,1.995,waves);
	vec2 edge = max(abs(p) - vec2(8.8,8.42),vec2(0.0));
	float shore = length(edge) - 2.99 + .044*waves;
	base = mix(base, vec3(.84,1.,1.), 1.0-smoothstep(.042,.19, shore));
	base += .16 * (1.0-smoothstep(.015,.069,abs(shore-.383)));
	float tide = shade.a + .037*waves;
	base = mix(base,vec3(.852,.996,1.),1.-smoothstep(.52,.81,tide));
	base *= .41+.59*shade[quality];
	float d = length(vec2(abs(p.x)-2.92, (p.y+17.12)*1.37));
	float rings = abs(fract(d*2.15-TIME*.92)-.5);
	base += vec3(.44,.35,.18)*(1.-smoothstep(.02,.14,rings))*(1.-smoothstep(.48,1.84,d));
	ALBEDO = mix(base,vec3(.742,.913,1.),smoothstep(21.,31.,length(p)));
}
