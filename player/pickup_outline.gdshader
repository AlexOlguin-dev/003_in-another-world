shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;

// The transparent overlay marks the entire model with stencil reference 1.
// Only draw the displaced silhouette outside that mask, even across mesh seams.
stencil_mode read, compare_not_equal, 1;
uniform vec2 direction;
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 offset_px = round(direction * max(2.0, VIEWPORT_SIZE.y / 180.0));
	clip.xy += offset_px * (2.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = 1.0;
}
