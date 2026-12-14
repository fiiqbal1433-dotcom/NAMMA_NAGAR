shader_type sky;
// Heavy monsoon overcast: layered cloud masses, bright band at the horizon, lightning flash.
// Deliberately no TIME: a static sky keeps the radiance cubemap from re-baking every frame.

uniform vec3 top_color : source_color = vec3(0.30, 0.33, 0.37);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.64, 0.64);
uniform vec3 cloud_color : source_color = vec3(0.21, 0.23, 0.26);
uniform vec3 ground_color : source_color = vec3(0.30, 0.29, 0.27);
uniform float cover = 0.8;
uniform float flash = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 6; k++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col;
	if (d.y >= 0.0) {
		col = mix(horizon_color, top_color, pow(d.y, 0.55));
		vec2 uv = d.xz / (d.y + 0.12) * 0.9;
		float c = fbm(uv);
		float mass = smoothstep(1.0 - cover, 1.0 - cover + 0.35, c);
		float fade = smoothstep(0.0, 0.18, d.y);
		float shafts=pow(max(0.,dot(d,normalize(vec3(.65,.55,.52)))),18.);
		col=mix(col,cloud_color*(.76+.43*c),mass*.93*fade);
		col+=vec3(1.,.76,.47)*shafts*(1.-mass*.68)*(1.-smoothstep(.64,.95,cover))*.74;
		col += vec3(0.05) * smoothstep(0.55, 0.8, fbm(uv * 2.0 + 4.0)) * fade;  // lit cloud edges
	} else {
		col = mix(horizon_color * 0.9, ground_color, clamp(-d.y * 4.0, 0.0, 1.0));
	}
	col += vec3(0.7, 0.75, 0.95) * flash * (0.4 + 0.6 * clamp(d.y * 2.0, 0.0, 1.0));
	COLOR = col;
}
