shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;
#include "res://arena3d/moon_base/orbit.gdshaderinc"

varying vec2 point;
varying float brightness;

void vertex() {
	int code = int(UV2.x+.5);
	float radius = UV2.y;
	point = sign(UV);
	vec3 center = VERTEX;
	if (code % 32 == 11) center.y += .104*sin(TIME*1.68);
	brightness = coverage_for_sector(CAMERA_POSITION_WORLD,float(code / 32));
	brightness *= .89+.11*sin(TIME*2.67+center.x);
	VERTEX = center + mat3(INV_VIEW_MATRIX)*vec3(point*radius,radius*.38);
}

void fragment() {
	float distance_from_center = max(0.,1.-length(point));
	ALBEDO = COLOR.rgb;
	ALPHA = brightness*pow(distance_from_center,2.6)*.68;
}
