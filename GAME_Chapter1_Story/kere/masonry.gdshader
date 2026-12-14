shader_type spatial;
uniform sampler2D plaster:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D stain:filter_linear_mipmap,repeat_enable;
uniform vec4 tone:source_color;
uniform int part=0;
uniform float silt=0.;
uniform float wet=0.;
uniform float bias=0.;
varying vec3 world;
varying vec3 axis;
varying flat float seed;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=MODEL_NORMAL_MATRIX*NORMAL;
	seed=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(3.715,5.432)))*2491.72);
}
void fragment(){
	vec2 p=abs(axis.y)>.65?world.xz:vec2(abs(axis.z)>.5?world.x:world.z,world.y);
	vec2 uv=p*vec2(.212,-.212)+seed;
	vec2 weather=texture(arm,uv,bias).rg;
	vec3 base=texture(plaster,uv,bias).rgb;
	float macro=texture(stain,p*.074+seed,bias).r;
	float drip=texture(stain,p*vec2(.82,.073)+seed,bias).r;
	float foot=1.-smoothstep(.1,.92+drip*.45,world.y);
	float line=smoothstep(.6,1.,macro)*exp(-abs(world.y-.97-drip*.13)*16.);
	vec3 paint=seed<.18?vec3(.94,.75,.49):(seed<.39?vec3(.56,.78,.73):(seed<.6?vec3(.65,.78,.87):(seed<.8?vec3(.88,.6,.49):vec3(.93,.86,.72))));
	vec3 tint=mix(tone.rgb,paint,part==1?.8:.082);
	if(part==2){tint=mix(vec3(.17,.123,.105),paint,.22);}
	float grime=clamp((1.-macro)*.29+(1.-drip)*.18+foot*.32+(line*.38+foot*.26)*silt,0.,.84);
	float band=1.-smoothstep(.02,.29,abs(fract((world.y-.23)/3.08)-.96));
	grime+=band*(.07+.093*drip);
	float lime=texture(grain,uv*.53+vec2(.38,.07),bias).r;
	tint=mix(tint,vec3(.72,.581,.46),part==1?.24:.085);
	ALBEDO=base*vec3(1.27,1.17,1.12)*tint*(1.-grime)*(1.-wet*.17)*(.77+lime*.46);
	ROUGHNESS=.24+weather.y*.66-wet*.29+grime*.08;
	NORMAL_MAP=texture(grain,uv,bias).rgb;
	NORMAL_MAP_DEPTH=.81;
	AO=weather.x*(1.-.37*grime);
	if(part==3){
		float drape=smoothstep(.29,.4,abs(fract(p.x*.71+seed)-.5));
		float pleat=.74+.24*sin(p.x*55.);
		float lit=step(.81,fract(sin(dot(floor(p/vec2(1.9,2.6)),vec2(7.4,40.3))+seed)*756.));
		float blinds=smoothstep(.81,.88,fract(p.y*10.8))*step(.56,seed);
		ALBEDO=mix(vec3(.017,.032,.049),vec3(.24,.19,.133),min(1.,drape*pleat+blinds*.44));
		ROUGHNESS=.076+drip*.04;
		NORMAL_MAP_DEPTH=.012; METALLIC=.61; SPECULAR=.84; CLEARCOAT=.68; CLEARCOAT_ROUGHNESS=.14;
		EMISSION=vec3(.28,.165,.068)*lit*(.15+wet)*(.45+.55*pleat);
	}
}
