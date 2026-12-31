extends RefCounted

## Slice an indexed, flat-shaded, vertex-coloured mesh once at local Y.
## Both outputs retain their original local coordinates and exact bark details.
static func divide(mesh: ArrayMesh, y: float, ring: PackedVector3Array,
		center: Vector3, wood: Color) -> Array[ArrayMesh]:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lower := SurfaceTool.new()
	var upper := SurfaceTool.new()
	lower.begin(Mesh.PRIMITIVE_TRIANGLES)
	upper.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var first := indices[i]
		var triangle := PackedVector3Array([vertices[first], vertices[indices[i+1]], vertices[indices[i+2]]])
		for side in [lower, upper]:
			side.set_color(colors[first])
			side.set_normal(normals[first])
		_clip(lower, triangle, y, 1.0)
		_clip(upper, triangle, y, -1.0)

	_cap(lower, ring, center, wood, true)
	_cap(upper, ring, center, wood, false)
	lower.index()
	upper.index()
	return [lower.commit(), upper.commit()]


static func _clip(surface: SurfaceTool, input: PackedVector3Array, y: float, side: float) -> void:
	var polygon := PackedVector3Array()
	var a := input[-1]
	for b in input:
		if (a.y < y and b.y > y) or (a.y > y and b.y < y):
			polygon.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
		if (b.y - y) * side <= 0.0:
			polygon.append(b)
		a = b
	for i in range(1, polygon.size() - 1):
		surface.add_vertex(polygon[0])
		surface.add_vertex(polygon[i])
		surface.add_vertex(polygon[i + 1])


static func _cap(surface: SurfaceTool, ring: PackedVector3Array, center: Vector3,
		wood: Color, top: bool) -> void:
	# Interrupted growth rings and a darker bark rim. Reverse the winding on
	# the underside so both faces remain visible with the original material.
	surface.set_normal(Vector3.UP if top else Vector3.DOWN)
	var bands := [0.0, 0.33, 0.40, 0.74, 0.86, 1.0]
	var tones := [wood.darkened(0.19), wood.darkened(0.34), wood, wood.lightened(0.19), wood.darkened(0.57)]
	for i in ring.size():
		var next := (i + 1) % ring.size()
		var p := ring[i] if top else ring[next]
		var q := ring[next] if top else ring[i]
		for j in tones.size():
			var a := center.lerp(p, bands[j])
			var b := center.lerp(p, bands[j + 1])
			var c := center.lerp(q, bands[j + 1])
			var d := center.lerp(q, bands[j])
			surface.set_color(tones[j].darkened(0.055 * (i % 3)).srgb_to_linear())
			for v in [a, b, c]:
				surface.add_vertex(v)
			if j > 0:
				for v in [a, c, d]:
					surface.add_vertex(v)
