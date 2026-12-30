shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

instance uniform vec3 leaf_tint = vec3(1.0);

void fragment() {
	ALBEDO = COLOR.rgb * leaf_tint;
	ROUGHNESS = 1.0;
}
