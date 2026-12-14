// Flood and lake water. Per-instance depth arrives in INSTANCE_CUSTOM.r (0..1 of MAX depth).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

global uniform float storm;
uniform vec3 shallow : source_color = vec3(0.42, 0.62, 0.70);   // muddy monsoon shallows
uniform vec3 deep : source_color = vec3(0.10, 0.24, 0.38);
uniform sampler2D waves_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D waves_b : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying float depth01;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth01 = INSTANCE_CUSTOM.r;
}

void fragment() {
	float speed = 0.025 + storm * 0.09;
	vec2 uv = world_pos.xz * 0.18;
	vec3 n1 = texture(waves_a, uv + TIME * speed * vec2(1.0, 0.35)).rgb;
	vec3 n2 = texture(waves_b, uv * 2.3 - TIME * speed * vec2(0.4, 1.0)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.5 + storm * 1.2;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 0.8, depth01));
	col = mix(col, col * 0.75 + vec3(0.06, 0.05, 0.02), storm * 0.5);   // silt-brown floodwater in storms
	ALBEDO = col + fresnel * 0.25;
	ROUGHNESS = 0.06 + storm * 0.12;
	SPECULAR = 0.7;
	ALPHA = mix(0.62, 0.9, smoothstep(0.0, 0.6, depth01));
}
