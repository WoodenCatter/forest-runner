shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

varying vec3 sheet;
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);

float ink_noise(vec3 p) {
	return fract(sin(dot(p, vec3(23.13, 47.29, 91.71))) * 43758.54);
}

void vertex() {
	sheet = VERTEX;
}

void fragment() {
	float distance_fade = 1.0 - smoothstep(4.0, 38.0, length(VERTEX));
	float tooth = ink_noise(floor(sheet * 77.0));
	float fibre = ink_noise(floor(sheet * vec3(161.0, 38.0, 153.0)));
	float pulp = ink_noise(floor(sheet * 15.0));
	float grain = (tooth - 0.5) * 0.11 + (fibre - 0.5) * 0.08;
	vec3 ink = mix(COLOR.rgb, dye.rgb, dye.a);
	ALBEDO = ink * (0.96 + grain * distance_fade + pulp * 0.075);
	ROUGHNESS = 1.0;
}
