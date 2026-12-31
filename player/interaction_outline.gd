extends RefCounted

const EDGE := preload("res://player/pickup_outline.gdshader")


static func make(tint := Color.WHITE, width := 1.0) -> StandardMaterial3D:
	# Write a mask without replacing the item's own colours or textures.
	var marker := StandardMaterial3D.new()
	marker.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.albedo_color = Color.TRANSPARENT
	# Include the rim under raised bark marks in the silhouette. The coloured
	# passes still depth-test against the world.
	marker.no_depth_test = true
	marker.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	marker.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	marker.stencil_reference = 1

	# Reuse the same passes for every target. Flat-shaded meshes have hard normals,
	# so offset in screen space to keep the outline continuous at corners.
	var tail: Material = marker
	for i in 8:
		var edge := ShaderMaterial.new()
		edge.shader = EDGE
		edge.render_priority = 1
		edge.set_shader_parameter("direction", Vector2.from_angle(TAU * i / 8.0) * width)
		edge.set_shader_parameter("tint", tint)
		tail.next_pass = edge
		tail = edge
	return marker
