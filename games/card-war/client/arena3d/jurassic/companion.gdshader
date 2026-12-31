shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 normal_ws;
varying vec3 world;
varying float coverage;

void vertex() {
	// A small friendly nod, with both boots planted.
	float a = .049 * sin(TIME * 1.46) * smoothstep(.44, .71, VERTEX.y);
	mat2 nod = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
	VERTEX.yz = nod * (VERTEX.yz-vec2(.54,0.)) + vec2(.54,0.);
	NORMAL.yz = nod * NORMAL.yz;
	normal_ws = mat3(MODEL_MATRIX) * NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 dir = normalize(CAMERA_POSITION_WORLD-vec3(0.,1.05,.2));
	float side = dot(normalize(dir.xz), normalize(MODEL_MATRIX[3].xz));
	coverage = 1.-smoothstep(.73,.9,side)*(1.-smoothstep(.31,.39,dir.y));
}

void fragment() {
	vec2 scale = vec2(.5,1.) * (248./256.);
	vec2 coord = vec2(.5*floor(UV2.x * 32.)+.0078125,.015625)+fract(UV)*scale;
	vec4 texel = textureGrad(atlas, coord, dFdx(UV)*scale, dFdy(UV)*scale);
	if (texel.a < .5 || coverage <= fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00584))))) discard;
	vec3 n = normalize(normal_ws);
	vec3 v = normalize(CAMERA_POSITION_WORLD-world);
	if(dot(v,n)<0.) n=-n;
	float diffuse = .5+.5*dot(n,normalize(vec3(-.48,.83,.31)));
	ALBEDO = texel.rgb * mix(vec3(.56,.59,.71),vec3(1.15,1.12,1.06),diffuse)
			+ vec3(.14,.17,.22)*pow(max(0.,1.-dot(n,v)),3.);
}
