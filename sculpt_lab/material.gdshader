shader_type spatial;
render_mode cull_disabled;
uniform vec4 base_color : source_color = vec4(.65,.37,.16,1);
uniform float finish = 0.0;
uniform int medium = 0;
varying vec3 local_p;
varying float tool_mark;
void vertex(){local_p=VERTEX;tool_mark=COLOR.r;}
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float noise(vec3 p){vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
void fragment(){
	float n=noise(local_p*vec3(5,1.5,5));
	float grain=sin(32.0*(local_p.x+.12*sin(local_p.y*4.0)+.12*local_p.z)+5.0*n);
	float fine=noise(local_p*55.0);
	float markings=medium==0 ? (grain*.065+(n-.5)*.19+(fine-.5)*.09) : ((noise(local_p*12.0)-.5)*.10+(fine-.5)*.06);
	ALBEDO=base_color.rgb*(1.0+markings+finish*.13-tool_mark*(.35+.13*grain));
	ROUGHNESS=clamp(mix(.89,medium==2?.24:.42,finish)+tool_mark*.20,0.0,1.0);
	METALLIC=medium==2?.65:0.0;
	SPECULAR=.45;
}
