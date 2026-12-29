shader_type sky;
#include "res://arena3d/non_song_gam_voc/horizon.gdshaderinc"

void sky(){
	COLOR=valley_sky(EYEDIR,TIME);
}
