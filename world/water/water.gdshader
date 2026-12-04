shader_type spatial;
// Stylized tropical water: depth-based colour, shoreline foam, gentle waves.
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.0, 0.78, 0.8, 1.0);
uniform vec4 deep_color : source_color = vec4(0.01, 0.24, 0.5, 1.0);
uniform float depth_range = 2.5;
uniform float clarity = 0.6; // opacity of the shallowest water
uniform vec4 foam_color : source_color = vec4(1.0);
uniform float foam_width = 0.07;
uniform float wave_height = 0.05;
uniform sampler2D normal_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(world_pos.x * 0.35 + TIME * 1.1)
		+ 0.8 * sin(world_pos.z * 0.27 - TIME * 0.8)
		+ 0.3 * sin((world_pos.x + world_pos.z) * 0.6 + TIME * 1.7);
	VERTEX.y += w * wave_height;
}

void fragment() {
	vec2 uv = world_pos.xz;
	vec3 na = texture(normal_a, uv * 0.045 + TIME * vec2(0.012, 0.008)).rgb;
	vec3 nb = texture(normal_b, uv * 0.08 + TIME * vec2(-0.01, 0.015)).rgb;
	NORMAL_MAP = mix(na, nb, 0.5);
	NORMAL_MAP_DEPTH = 0.6;

	// Vertical water depth: surface height minus the height of what is behind it.
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	view.xyz /= view.w;
	float bed_y = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).y;
	float surf_y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	float depth = max(surf_y - bed_y, 0.0);
	float t = clamp(depth / depth_range, 0.0, 1.0);

	float noise = texture(foam_noise, uv * 0.18 + vec2(TIME * 0.02, TIME * 0.01)).r;
	float edge = 1.0 - smoothstep(0.0, foam_width, depth);
	float pulse = 0.5 + 0.5 * sin(TIME * 1.3 - depth * 12.0);
	float foam = smoothstep(0.5, 0.56, edge * (0.55 + noise * 0.6) + edge * pulse * 0.25);

	ALBEDO = mix(mix(shallow_color.rgb, deep_color.rgb, sqrt(t)), foam_color.rgb, foam);
	ALPHA = clamp(mix(clarity, 1.0, sqrt(t)) + foam, 0.0, 1.0);
	ROUGHNESS = mix(0.05, 0.7, foam);
	SPECULAR = 0.5;
}
