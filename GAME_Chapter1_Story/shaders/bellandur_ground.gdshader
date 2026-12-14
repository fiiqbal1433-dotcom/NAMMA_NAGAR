shader_type spatial;
render_mode cull_disabled;
uniform vec4 ground_tint : source_color = vec4(0.16,0.17,0.15,1.0);
uniform float ground_roughness = 0.95;
varying vec3 world_at;
void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	if (world_at.x > 2.0 && world_at.x < 62.0 && world_at.z > 35.0 && world_at.z < 85.0) {
		discard;
	}
	ALBEDO = ground_tint.rgb;
	ROUGHNESS = ground_roughness;
}
