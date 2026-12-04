shader_type spatial;
render_mode cull_disabled;
// Palm crowns swaying in the sea breeze. Vertices are relative to the crown
// centre, so frond tips (far from the centre) move most. Phase depends on the
// world position, so neighbouring palms don't move in lockstep.

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(VERTEX.xz);
	float gust = 0.7 + 0.3 * sin(TIME * 0.31 + wp.x * 0.05);
	VERTEX.y += sin(TIME * 1.1 + wp.x * 0.21 + wp.z * 0.17 + d) * 0.05 * d * gust;
	VERTEX.x += sin(TIME * 0.8 + wp.z * 0.3) * 0.035 * d * gust;
	VERTEX.z += cos(TIME * 0.9 + wp.x * 0.27) * 0.025 * d * gust;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
}
