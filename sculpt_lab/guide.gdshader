shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_back, blend_mix;
void fragment(){
	float edge=pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.4);
	ALBEDO=vec3(1.0,.91,.56);
	ALPHA=.10+edge*.89;
}
