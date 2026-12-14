shader_type spatial;
render_mode cull_disabled;
uniform sampler2D foliage:source_color,filter_linear_mipmap;
uniform float gust;
varying float shade;
void vertex(){
	vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	shade=.59+.52*smoothstep(1.29,3.34,VERTEX.y);
	VERTEX.x+=sin(pos.z*1.9+pos.x*.73+TIME*1.85)*(.012+.03*gust)*smoothstep(1.,3.5,VERTEX.y);
}
void fragment(){
	vec4 col=texture(foliage,UV);
	ALPHA=col.a;
	ALPHA_SCISSOR_THRESHOLD=.28;
	ALBEDO=col.rgb*shade*vec3(1.06,1.13,.91);
	ROUGHNESS=.77;
	BACKLIGHT=vec3(.26,.32,.12)*shade;
	SPECULAR=.19;
}
