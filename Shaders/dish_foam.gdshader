shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform float foam_fraction : hint_range(0.0, 1.0) = 0.0;
uniform float pattern_seed = 0.0;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), blend.x), blend.y);
}

float foam_clusters(vec2 uv) {
	float angle = pattern_seed * 1.47;
	vec2 p = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * uv;
	float wobble = (soft_noise(p * 6.0 + vec2(pattern_seed)) - 0.5) * 0.10;
	float a = 1.0 - smoothstep(0.25, 0.35, length(p - vec2(0.43, 0.10)) + wobble);
	float b = 1.0 - smoothstep(0.20, 0.30, length(p - vec2(-0.36, 0.29)) - wobble);
	float c = 1.0 - smoothstep(0.22, 0.32, length(p - vec2(-0.05, -0.44)) + wobble);
	return max(a, max(b, c));
}

// Rounded bubbles at two scales, with a tangent-space slope for local lighting.
vec4 bubble_detail(vec2 p) {
	vec2 cell = floor(p);
	float nearest = 4.0;
	vec2 nearest_vector = vec2(0.0);
	vec2 nearest_cell = cell;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 sample_cell = cell + offset;
			vec2 center = 0.15 + vec2(grain(sample_cell), grain(sample_cell + vec2(3.7, 9.2))) * 0.7;
			vec2 to_center = fract(p) - offset - center;
			float d = length(to_center);
			if (d < nearest) {
				nearest = d;
				nearest_vector = to_center;
				nearest_cell = sample_cell;
			}
		}
	}
	float radius = 0.22 + grain(nearest_cell + vec2(8.4, 2.3)) * 0.16;
	float softness = max(fwidth(nearest) * 0.8, 0.025);
	float body = 1.0 - smoothstep(radius - softness, radius + softness, nearest);
	float rim = body * smoothstep(radius * 0.45, radius * 0.85, nearest);
	return vec4(nearest_vector / radius * body, body, rim);
}

void vertex() {
	VERTEX += NORMAL * 0.0001;
}

void fragment() {
	vec2 seed = vec2(pattern_seed, pattern_seed * 0.37);
	vec4 large = bubble_detail(UV * 4.6 + seed);
	vec4 small = bubble_detail(UV * 10.0 + seed.yx + vec2(4.1, 8.7));
	float rim = large.w * 0.7 + small.w * 0.3;
	float edge = 1.0 - smoothstep(0.72, 0.94, length(UV));
	// Derive the UV frame from the existing curved surface, including plate backs.
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec2 duvdx = dFdx(UV);
	vec2 duvdy = dFdy(UV);
	float orientation = (duvdx.x * duvdy.y - duvdx.y * duvdy.x) < 0.0 ? -1.0 : 1.0;
	vec3 tangent = normalize((dpdx * duvdy.y - dpdy * duvdx.y) * orientation);
	vec3 bitangent = normalize((dpdy * duvdx.x - dpdx * duvdy.x) * orientation);
	vec2 slope = large.xy * 0.24 + small.xy * 0.08;
	NORMAL = normalize(NORMAL + tangent * slope.x + bitangent * slope.y);
	ALBEDO = mix(vec3(0.98, 0.995, 1.0), vec3(0.72, 0.83, 0.85), rim * 0.35);
	ROUGHNESS = mix(0.42, 0.18, rim);
	SPECULAR = 0.58;
	ALPHA = foam_fraction * edge * foam_clusters(UV) * (0.20 + large.z * 0.24 + small.z * 0.10 + rim * 0.14);
}
