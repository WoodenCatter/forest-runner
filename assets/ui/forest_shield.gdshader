shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
varying vec3 local_point;
uniform float strength = 1.0;
void vertex() { local_point = VERTEX; }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float band = pow(abs(sin(local_point.y * 5.0 + local_point.x * 2.0)), 35.0);
	vec3 sage = vec3(0.58, 0.76, 0.49);
	vec3 edge = vec3(0.93, 0.83, 0.53);
	ALBEDO = mix(sage, edge, rim);
	EMISSION = edge * rim * 0.45;
	ALPHA = (0.012 + rim * 0.33 + band * rim * 0.18) * strength;
}
