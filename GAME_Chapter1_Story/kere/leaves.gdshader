shader_type spatial;
render_mode cull_disabled;
uniform float wind=0.;
uniform vec3 wash=vec3(1000.);
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float phase=p.x*.68+p.z*.46;
	float bend=smoothstep(.8,4.4,VERTEX.y);
	float gust=sin(TIME*1.92+phase)+.38*sin(TIME*3.5+phase*.87);
	float heli=1.-smoothstep(.0,13.,distance(p.xz,wash.xz)+abs(p.y-wash.y)*.42);
	VERTEX.xz+=bend*(vec2(.92,.24)*(.036+.135*wind)*gust+.23*heli*normalize(p.xz-wash.xz+vec2(.001)));
	VERTEX.y+=bend*(.012+.04*wind+.1*heli)*sin(TIME*4.9+phase*3.8);
}
void fragment(){
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	ALBEDO=COLOR.rgb*(.78+.34*smoothstep(1.,4.,p.y));
	ROUGHNESS=.84-wind*.19;
	BACKLIGHT=COLOR.rgb*.38;
}
