shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform int stain_kind = 0;
uniform float pattern_seed = 0.0;
uniform float remaining_fraction : hint_range(0.0, 1.0) = 1.0;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float mottling(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), blend.x), blend.y);
}

void fragment() {
	vec2 p = UV + vec2(pattern_seed, pattern_seed * 0.37);
	float flecks = mottling(p * 32.0);
	float marbling = mottling(p * 4.0);
	float edge = 1.0 - smoothstep(0.62, 0.94, length(UV) + (0.5 - mottling(p * 7.0)) * 0.24);
	if (stain_kind == 0) {
		ALBEDO = mix(vec3(0.15, 0.057, 0.019), vec3(0.46, 0.23, 0.078), flecks * 0.4 + marbling * 0.6);
		ROUGHNESS = 0.87;
		ALPHA = edge * (0.72 + 0.25 * flecks);
	} else {
		ALBEDO = mix(vec3(0.45, 0.22, 0.045), vec3(0.72, 0.47, 0.12), marbling);
		ROUGHNESS = 0.16;
		SPECULAR = 0.65;
		ALPHA = edge * (0.44 + 0.18 * marbling);
	}
	ALPHA *= remaining_fraction;
}
