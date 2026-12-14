shader_type spatial;
// Muddy monsoon floodwater for the street slice: brown body, rain ripples, soft edge foam.
render_mode blend_mix, cull_back, depth_draw_always;

uniform vec3 mud : source_color = vec3(0.36, 0.28, 0.17);
uniform vec3 deep : source_color = vec3(0.22, 0.17, 0.11);
uniform sampler2D ripple_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float rain_strength : hint_range(0.0, 1.0) = 1.0;
uniform float edge_soft = 1.2;     // metres of foam/fade at the patch border
uniform vec2 half_size = vec2(10.0, 4.3);
uniform float chapter_depth = 0.0; // main catchment only; zero for basin and legacy water
uniform vec2 flow_direction = vec2(0.65, 0.25);
uniform float flow_strength : hint_range(0.0, 1.0) = 0.45;
uniform int detail=2;
uniform sampler2D scene_depth:hint_depth_texture,filter_nearest,repeat_disable;
uniform float night = 0.0;         // 0 day .. 1 night: glassier surface, faint glow so the flood still reads

varying vec2 local_xz;
uniform sampler2D basis_grid : filter_linear, repeat_disable;
uniform vec3 heads;
uniform vec3 branch_flow;
uniform vec4 rescue_keel = vec4(0.,0.,1.,0.);
uniform float propwash = 0.;
float surface(vec2 p) {
	return dot(textureLod(basis_grid,(p+vec2(111.0))/222.0,0.0).rgb,heads);
}
void vertex() {
	local_xz = VERTEX.xz;
    float wave_mask=1.0;
    if (chapter_depth>0.0) {
        float local_depth=surface(local_xz);
        // The mesh origin is the area-average water level; reach ground at dry edges.
        VERTEX.y += local_depth-chapter_depth;
        wave_mask=smoothstep(0.008,0.10,local_depth);
    }
    VERTEX.y += wave_mask * mix(0.005, 0.012, rain_strength) * sin(dot(VERTEX.xz, vec2(1.6,0.85)) + TIME * 1.7);
}

// Staggered concentric impact rings, anchored to the water surface.
float impact_rings(vec2 p, float time) {
    vec2 cell = floor(p);
    vec2 uv = fract(p);
    float seed = fract(sin(dot(cell, vec2(127.1,311.7))) * 43758.5453);
    vec2 center = vec2(0.3 + 0.4*seed, 0.3 + 0.4*fract(seed*17.13));
    float phase = fract(time*1.25 + seed);
    float radius = length(uv-center);
    return (1.0-smoothstep(0.012,0.048,abs(radius-phase*0.45))) * (1.0-phase);
}
void fragment() {
	vec2 uv = local_xz * 0.35;
	float t = TIME;
	vec2 drift = flow_direction;
	float eddy=0.0;
	if (chapter_depth>0.0) {
		vec2 goal = local_xz.x < -5.0 ? vec2(-12.0,-4.4) : (local_xz.x < 14.0 ? vec2(4.0,4.4) : vec2(21.0,-4.4));
		float suction = dot(texture(basis_grid,(local_xz+vec2(111.0))/222.0).rgb,branch_flow);
		eddy=(1.-smoothstep(.12,1.55,distance(goal,local_xz)))*suction;
		drift = mix(drift,normalize(goal-local_xz+vec2(0.001)),clamp(suction,0.0,1.0));
	}
	vec3 n1 = texture(ripple_a, uv - drift * t * (0.04 + flow_strength * 0.09)).rgb;
	vec3 n2 = texture(ripple_b, uv * 1.9 - vec2(t * 0.03, t * 0.07)).rgb;
	// Combine slopes in tangent space, then encode them for the normal-map output.
	vec2 slopes = (n1.xy+n2.xy-vec2(1.0))*1.1;
	NORMAL_MAP = normalize(vec3(slopes,1.0))*0.5+0.5;
	NORMAL_MAP_DEPTH = mix(0.22, 0.6, rain_strength);
	vec2 d = half_size - abs(local_xz);
	float edge_dist = min(d.x, d.y);
	float boundary_noise = texture(ripple_a, local_xz * 0.16).r - 0.5;
    float edge = clamp((edge_dist + boundary_noise * min(edge_soft * 0.6, 0.7)) / max(edge_soft,0.01), 0.0, 1.0);
    if (chapter_depth>0.0) {
        float local_depth=surface(local_xz);
        if (local_depth<0.004) { discard; }
        edge=smoothstep(0.004,0.12,local_depth);
    }
	float swirl = texture(ripple_a, uv * 0.3 + t * 0.01).r;
	float streak = smoothstep(0.78, 0.96, sin(dot(local_xz,drift)*2.1 - t * 1.6 + swirl * 5.0) * 0.5 + 0.5);
	ALBEDO = mix(mud * 1.25, mix(deep, mud, swirl), edge);
	ALBEDO = mix(ALBEDO, vec3(0.62, 0.57, 0.44), streak * (0.025 + flow_strength * 0.18));
	float rings = detail>0 ? impact_rings(local_xz*2.6,t) + 0.55*impact_rings(local_xz*1.7+vec2(0.63,0.27),t*0.86) : 0.;
    float foam = (1.0-edge)*smoothstep(0.52,0.76,swirl)*smoothstep(0.03,0.35,flow_strength);
    if(detail>=2){
        float depth=texture(scene_depth,SCREEN_UV).r;
        vec4 floor_p=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
        float shallow=1.-smoothstep(.01,.25,abs(VERTEX.z-floor_p.z/max(floor_p.w,.0001)));
        foam+=shallow*mix(.07,.54,swirl)*(.3+rain_strength);
        float pulse=impact_rings(local_xz*3.5+t*drift*.22,t*1.52)*rain_strength;
        slopes+=vec2(rings-pulse,pulse)*.13;
        NORMAL_MAP=normalize(vec3(slopes,1.))*.5+.5;
    }
    foam+=eddy*(.45+.36*sin(16.*swirl+TIME*4.));
    if (detail>0 && propwash>.025) {
        vec2 relative=local_xz-rescue_keel.xy;
        float behind=-dot(relative,rescue_keel.zw);
        float width=abs(dot(relative,vec2(rescue_keel.w,-rescue_keel.z)));
        float wake=smoothstep(.4,2.1,behind)*(1.-smoothstep(3.,13.,behind))*propwash*edge;
        float crest=width-.74-behind*.245+sin(behind*2.1-TIME*2.)*.084;
        float lip=exp(-abs(crest)*4.5);
        float froth=(1.-smoothstep(.14,1.35,width))*exp(-abs(behind-2.)*.78);
        foam+=wake*(lip+froth)*(.66+.8*swirl);
        slopes+=wake*vec2(sin(crest*15.-TIME*3.),cos(crest*12.+TIME*2.))*lip*.31;
        NORMAL_MAP=normalize(vec3(slopes,1.))*.5+.5;
    }
    float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    ALBEDO=mix(ALBEDO,vec3(.076,.125,.149),.33*fresnel+.10*rain_strength);
    ALBEDO = mix(ALBEDO,vec3(0.68,0.65,0.52),clamp(foam*0.42+rings*rain_strength*edge*0.09,0.0,0.5));
	ROUGHNESS = clamp(0.14 + 0.08*rain_strength + 0.18*foam + 0.06*rings*rain_strength,0.12,0.50);
	EMISSION = mix(deep, mud, swirl) * 0.22 * night * edge;
	METALLIC = 0.0;
	SPECULAR = 0.59;
    ALPHA = 0.9 * smoothstep(0.0, 1.0, edge) * smoothstep(0.0, min(edge_soft,0.15), edge_dist);
    if (chapter_depth>0.0) { ALPHA=mix(.63,.96,smoothstep(.015,.54,surface(local_xz)))*edge; }
}
