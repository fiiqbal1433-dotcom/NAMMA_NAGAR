shader_type sky;
// Two camera-linear panoramas. Match the photographed solar azimuth to the key.
uniform sampler2D fair : filter_linear, repeat_enable;
uniform sampler2D cloud : filter_linear, repeat_enable;
uniform float cover = 0.41;
uniform float flash = 0.0;
uniform vec3 horizon_color : source_color = vec3(.6,.72,.79);
void sky(){
	vec3 ray=EYEDIR;
	float storm=clamp((cover-.41)/.51,0.,1.);
	vec2 uv=vec2(.4552+atan(ray.x,ray.z)*.15915494,acos(clamp(ray.y,0.,1.))*.31830989);
	vec3 a=texture(fair,uv).rgb;
	vec3 b=texture(cloud,uv).rgb;
	// Limit bright spots in the irradiance map. Direct light already comes from the sun.
	a=min(a,vec3(AT_CUBEMAP_PASS?2.4:10.))*vec3(1.13,1.27,1.43);
	float zenith=smoothstep(.0,.37,ray.y);
	a=mix(a,a*vec3(.187,.47,1.11)+vec3(.016,.083,.22),zenith);
	b=b*vec3(.153,.192,.241);
	vec3 base=mix(a,b,storm);
	vec3 ground=mix(vec3(.192,.157,.123),vec3(.079,.097,.123),storm);
	base=mix(horizon_color,base,smoothstep(-.035,.128,ray.y));
	base=mix(ground,base,smoothstep(-.35,.02,ray.y));
	COLOR=base+vec3(.64,.75,.99)*flash*(.55+smoothstep(.0,.68,ray.y));
}

