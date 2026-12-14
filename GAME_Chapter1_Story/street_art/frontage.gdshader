shader_type spatial;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normals : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
uniform vec4 pigment : source_color = vec4(0.8,0.72,0.6,1.0);
varying vec3 position_m;
varying vec3 wall_normal;
void vertex() {
	position_m = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wall_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	float h = position_m.y;
	float along = abs(wall_normal.z) > abs(wall_normal.x) ? position_m.x : position_m.z;
	vec2 wall_uv = vec2(along, h);
	vec3 stain = texture(weather, wall_uv * vec2(0.21,0.19)).rgb;
	float light_paint = smoothstep(0.18,0.67,min(base.r,min(base.g,base.b)));
	float feet = 1.0-smoothstep(0.12,1.2+stain.b*0.6,h);
	float grime = clamp(0.17 + 0.45*feet + (stain.g-0.5)*0.72 + (stain.r-0.5)*0.35,0.0,0.78);
	vec3 plaster = base * pigment.rgb * mix(vec3(1.0),vec3(0.39,0.35,0.28),grime);
	ALBEDO = mix(base*0.87,plaster,light_paint);
	NORMAL_MAP = texture(normals,UV).rgb;
	NORMAL_MAP_DEPTH = 0.75;
	ROUGHNESS = mix(0.59,0.94,light_paint);
}
