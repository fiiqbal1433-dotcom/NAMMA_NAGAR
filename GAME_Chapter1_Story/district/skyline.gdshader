shader_type spatial;
uniform vec4 paint : source_color = vec4(0.65,0.62,0.57,1.0);
varying vec3 at;
varying vec3 face;
void vertex(){
	at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment(){
	vec2 uv = vec2(abs(face.z)>abs(face.x) ? at.x : at.z,at.y)/vec2(2.25,2.85);
	vec2 p = abs(fract(uv)-0.5);
	vec2 aa = max(fwidth(uv),vec2(0.005));
	vec2 pane = 1.0-smoothstep(vec2(0.24,0.22)-aa,vec2(0.24,0.22)+aa,p);
	float mask = pane.x*pane.y*(1.0-step(0.6,abs(normalize(face).y)))*smoothstep(0.5,1.4,at.y);
	float variation = fract(sin(dot(floor(uv),vec2(32.8,75.2)))*1862.4);
	ALBEDO = mix(paint.rgb,vec3(0.065,0.095,0.11)*(0.75+variation*0.9),mask);
	ROUGHNESS = mix(0.89,0.38,mask);
}
