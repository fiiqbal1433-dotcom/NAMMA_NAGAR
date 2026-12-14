shader_type spatial;
uniform sampler2D tiles:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grit:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D rough:filter_linear_mipmap,repeat_enable;
uniform sampler2D wear:filter_linear_mipmap,repeat_enable;
uniform float wet=0.;
uniform float silt=0.;
uniform float bias=0.;
uniform int layer=0;
varying vec3 world;
varying vec3 plane;
void vertex(){plane=MODEL_NORMAL_MATRIX*NORMAL;world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world.xz;
	if(layer==1 && abs(plane.y)<.6){p=vec2(abs(plane.z)>.65?world.x:world.z,-world.y);}
	vec2 uv=p*(layer==0?.243:(layer==1?.43:.215));
	vec3 base=texture(tiles,uv,bias).rgb;
	float fog=texture(wear,p*.058,bias).r;
	vec2 arm=texture(rough,uv,bias).rg;
	float r=arm.g;
	float streak=texture(wear,p*vec2(.056,.39),bias).r;
	float cracks=texture(wear,p*.32,bias).r;
	float edge=smoothstep(2.5,3.6,abs(world.z))*(1.-smoothstep(3.6,4.9,abs(world.z)));
	float mud=silt*smoothstep(.28,.75,streak*.35+fog*.29+cracks*.36+edge*.23)*(layer==2?.35:1.);
	float pool=smoothstep(.56,.82,r*.18+fog*.46+streak*.24+.11*edge+.26*wet)*wet;
	if(layer==0){
		vec3 aggregate=texture(tiles,p.yx*.138+vec2(.177,.381),bias).rgb;
		base=mix(base,aggregate,.34);
		float patch=1.-smoothstep(.05,.10,max(abs(fract(p.x*.139)-.5)-.084,abs(fract(p.y*.19)-.5)-.088)+cracks*.06);
		base*=1.-.19*patch*step(.47,fog);
		// Wheel paths and a more porous shoulder along both travel lanes.
		float lane=abs(abs(p.y)-1.83);
		float polish=1.-smoothstep(.13,.56,abs(lane-.72)+.11*(fog-.5));
		float flecks=texture(tiles,p.yx*1.79,bias).r;
		base*=vec3(.355,.348,.36)*(.76+streak*.43)*(1.-polish*.21);
		base*=.68+clamp(flecks*2.86,0.,1.);
		base+=vec3(.044,.034,.022)*smoothstep(.24,.55,flecks);
		base+=edge*vec3(.051,.033,.014)*fog;
		r-=.22*polish;
	} else if(layer==1){
		base*=vec3(.79,.96,1.16)*(.72+.34*arm.r);
		if(abs(plane.y)<.6){base=mix(base,vec3(.159,.14,.11),.54);}
	}
	if(layer==2){
		base=mix(base,texture(tiles,uv.yx*.377,bias).rgb,.52)*vec3(.76,.87,.59)*(.54+.77*fog);
		pool=0.;
	}
	ALBEDO=mix(base,vec3(.177,.103,.048),mud*.68)*(.81+fog*.28)*(1.-.45*wet-.17*pool);
	ROUGHNESS=mix(.34+.57*r,.145+.06*r,wet*.33+pool*.66);
	SPECULAR=mix(.29,.57,wet);
	NORMAL_MAP=texture(grit,uv,bias).rgb;
	if(layer==0)NORMAL_MAP.xy+=(texture(grit,p.yx*.98,bias).rg-.5)*.47;
	NORMAL_MAP_DEPTH=(layer==1?1.08:1.18)*(1.-.78*pool);
	AO=(.86+.14*cracks)*(layer==2?1.:.27+.73*arm.r);
}
