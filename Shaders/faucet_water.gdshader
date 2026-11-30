shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back;

uniform float flow_time = 0.0;
uniform bool is_impact = false;

void fragment() {
	ALBEDO = vec3(0.58, 0.84, 0.94);
	ROUGHNESS = 0.18;
	SPECULAR = 0.8;
	if (is_impact) {
		float radius = length(UV * 2.0 - 1.0);
		float ring = pow(0.5 + 0.5 * cos(radius * 28.0 - flow_time * 14.0), 10.0);
		ALPHA = ring * (1.0 - smoothstep(0.45, 1.0, radius)) * 0.38;
	} else {
		float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
		float streak = pow(0.5 + 0.5 * sin(UV.x * 37.7 + sin(UV.y * 28.0 + flow_time * 9.0) * 0.4), 8.0);
		float pulse = 0.5 + 0.5 * sin(UV.y * 110.0 + flow_time * 30.0);
		ALBEDO += vec3(streak * 0.24 + pulse * 0.08);
		ALPHA = 0.24 + edge * 0.22 + streak * 0.18 + pulse * 0.08;
	}
}
