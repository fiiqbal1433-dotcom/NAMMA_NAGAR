// Low-rise Bengaluru buildings: painted walls (instance colour), window rows per storey,
// some windows lit as the storm darkens the sky, wet sheen in rain.
shader_type spatial;

global uniform float storm;
uniform float storey = 0.28;        // world units per floor
uniform float bay = 0.17;           // window spacing along a wall
uniform vec3 glass : source_color = vec3(0.16, 0.2, 0.26);
uniform vec3 lamp : source_color = vec3(1.0, 0.78, 0.45);

varying vec3 world_pos;
varying vec3 world_normal;
varying flat vec2 building_id;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	building_id = MODEL_MATRIX[3].xz;
}

void fragment() {
	vec3 wall = COLOR.rgb;
	ROUGHNESS = mix(0.85, 0.35, storm);   // wet in the rain
	if (world_normal.y > 0.5) {
		ALBEDO = wall * 0.92;                  // roof
	} else {
		// coordinate along this wall face, and up the wall
		vec2 t = normalize(vec2(-world_normal.z, world_normal.x));
		float u = dot(world_pos.xz, t) / bay;
		float v = world_pos.y / storey;
		vec2 cell = floor(vec2(u, v));
		vec2 f = fract(vec2(u, v));
		float win = step(0.28, f.x) * step(f.x, 0.72) * step(0.38, f.y) * step(f.y, 0.78);
		win *= step(0.2, world_pos.y);         // no windows at street level

		float lit = step(0.55, hash(cell + building_id * 13.0 + world_normal.xz * 7.0)) * smoothstep(0.2, 0.9, storm);
		ALBEDO = mix(wall, glass, win);
		EMISSION = lamp * win * lit * 2.2;
		// trim line at each floor slab
		ALBEDO *= 1.0 - 0.12 * step(0.94, f.y);
	}
}
