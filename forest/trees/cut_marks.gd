extends MeshInstance3D

## One bark shell and one bounded, local damage mask per marked trunk.
const Mask = preload("res://interaction/surface_mask.gd")
const Stem = preload("res://forest/trees/stem_profile.gd")
const CUT = preload("res://forest/materials/cut_mask.gdshader")

var mask: Mask


func setup(stem: Stem, sides: int, wood: Color) -> void:
	mask = Mask.new(TAU * stem.radius_at(0.0), stem.length_m)
	var skin := ShaderMaterial.new()
	skin.shader = CUT
	skin.set_shader_parameter("damage", mask.texture)
	skin.set_shader_parameter("interior", wood)
	material_override = skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _shell(stem, sides, 0.0, stem.length_m)


func add_cut(record: Dictionary) -> void:
	if record.loss <= 0.0:
		return
	var radius: float = record.radius_m
	var depth := clampf(record.depth_m / (2.0 * radius), 0.0, 1.0)
	var dose := clampf(record.bite_m / 0.034, 0.0, 1.0)
	var half_length := minf(1.82 * radius, record.span_m * 0.25 * sqrt(dose) + radius * sqrt(depth) * 1.48)
	var half_width := minf(0.091, 0.0025 + record.bite_m * 0.54 + 0.085 * depth)
	mask.imprint(record.azimuth, record.height_m, record.angle, radius,
			half_length, half_width, depth, record.bite_m / (2.0 * radius))


## Clip the existing projection exactly at the fracture. The upper copy keeps
## the same UVs and texture when the rigid body starts to rotate.
func split(stem: Stem, sides: int, y: float, pivot: Vector3, upper: Node3D) -> void:
	mesh = _shell(stem, sides, 0.0, y)
	var top := MeshInstance3D.new()
	top.name = name
	top.material_override = material_override
	top.cast_shadow = cast_shadow
	top.position = -pivot
	top.mesh = _shell(stem, sides, y, stem.length_m)
	upper.add_child(top)


func _shell(stem: Stem, sides: int, low: float, high: float) -> ArrayMesh:
	# Follow the original low-poly facets, including the duplicate UV seam.
	var levels := PackedFloat32Array([low])
	for y in stem.heights:
		if y > low and y < high:
			levels.append(y)
	levels.append(high)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(levels.size() - 1):
		var bottom := stem.cross_section(levels[row])
		var top := stem.cross_section(levels[row + 1])
		for i in sides:
			var u := float(i) / sides
			var next := float(i + 1) / sides
			var normal := Vector3(cos((u + next) * PI), 0, sin((u + next) * PI))
			surface.set_normal(normal)
			for uv in [Vector2(u, 0), Vector2(next, 0), Vector2(next, 1),
					Vector2(u, 0), Vector2(next, 1), Vector2(u, 1)]:
				var ring := bottom if uv.y == 0 else top
				var radial := Vector3(cos(uv.x * TAU), 0, sin(uv.x * TAU))
				surface.set_uv(Vector2(uv.x, ring.y / stem.length_m))
				surface.add_vertex(Vector3(ring.x, ring.y, ring.z) + radial * (ring.w + 0.0035))
	surface.index()
	return surface.commit()
