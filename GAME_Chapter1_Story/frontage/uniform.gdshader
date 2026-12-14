shader_type spatial;
render_mode cull_disabled;
uniform float motion=0.;
uniform bool rescue=false;
void vertex(){
	float loose=1.-smoothstep(1.015,1.29,UV.y);
	VERTEX.z+=motion*loose*(.007+.005*sin(UV.x*7.+TIME*6.));
	VERTEX.y+=abs(motion)*.006*loose;
}
float band(float x,float c,float w){return 1.-smoothstep(w,w+.002,abs(x-c));}
void fragment(){
	float x=sin(UV.x)*.21;
	float h=UV.y;
	float seam=band(abs(x),.121,.025);
	float cross=max(band(h,1.066,.014),band(h,1.169,.014));
	float tape=max(seam,cross);
	float fiber=.94+.03*cos(665.*x)+.02*sin(827.*h);
	vec3 dye=rescue?vec3(.84,.103,.008):vec3(.84,.422,.009);
	dye*=.87+.13*smoothstep(1.,1.19,h);
	vec3 cloth=mix(dye,vec3(.55,.58,.52),tape);
	float trim=band(h,.996,.005)+band(h,1.438,.006);
	if(cos(UV.x)>0.)trim+=band(x,0.,.005);
	cloth=mix(cloth,vec3(.023,.03,.038),clamp(trim,0.,1.));
	if(cos(UV.x)<0. && abs(x)<.079 && abs(h-1.30)<.021){
		cloth=vec3(.032,.024,.014);
		float s=abs(fract(39.*x)-.5);
		if(abs(h-1.3)<.011 && (s>.273 || abs(h-1.30+.029*sin(248.*x))<.005))cloth=vec3(.68,.42,.079);
	}
	ALBEDO=cloth*fiber;
	ROUGHNESS=mix(.83,.36,tape);
	SPECULAR=.23+.21*tape;
	RIM=.064;
}
