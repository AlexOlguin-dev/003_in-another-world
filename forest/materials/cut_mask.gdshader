shader_type spatial;
render_mode shadows_disabled;

uniform sampler2D damage : filter_nearest, repeat_enable;
uniform vec3 interior : source_color;

void fragment() {
	vec2 mark = texture(damage, UV).rg;
	if (mark.r == 0.0) {
		discard;
	}
	vec3 rim = vec3(0.061, 0.023, 0.012);
	vec3 grain = mix(interior * 0.68, interior + vec3(0.12), smoothstep(0.3, 0.66, mark.r));
	float cavity = smoothstep(0.6, 0.9, mark.r) * smoothstep(0.015, 0.38, mark.g);
	ALBEDO = mix(mix(rim, grain, smoothstep(0.08, 0.24, mark.r)), rim * 0.22, cavity);
	ROUGHNESS = 0.98;
}
