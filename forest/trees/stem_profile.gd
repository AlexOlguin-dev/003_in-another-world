extends RefCounted

# All coordinates are local to the foot of the tree. The profile stays available
# to query in metres, independently of the number of rings in the display mesh.
const Species = preload("res://forest/trees/species.gd")
const REFERENCE_HEIGHT := 1.3

var length_m: float
var diameter_m: float
var flare: float
var tilt: Vector3
var bend: Vector3
var heights: Array[float] = [0.0, 0.20, 0.55, 1.0, REFERENCE_HEIGHT]


func _init(species: Species, height: float, diameter: float, rng: RandomNumberGenerator) -> void:
	length_m = height * species.crown_start
	diameter_m = diameter
	flare = species.root_flare
	var angle := rng.randf_range(0, TAU)
	tilt = Vector3(cos(angle), 0, sin(angle)) * height * species.lean * rng.randf_range(0.4, 1.0)
	bend = Vector3(-tilt.z, 0, tilt.x) * rng.randf_range(-0.55, 0.55)


func center_at(height_m: float) -> Vector3:
	var t := clampf(height_m / length_m, 0, 1)
	return Vector3.UP * t * length_m + tilt * t + bend * sin(PI * t)


func radius_at(height_m: float) -> float:
	var y := clampf(height_m, 0, length_m)
	var taper := 1.0 - 0.87 * maxf(y - REFERENCE_HEIGHT, 0.0) / (length_m - REFERENCE_HEIGHT)
	var foot := 1.0 - smoothstep(0.0, minf(length_m * 0.17, 1.1), y)
	return diameter_m * 0.5 * (taper + (flare - 1.0) * foot)


func _ring(y: float, sides: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in sides:
		var theta := i * TAU / sides
		ring.append(center_at(y) + Vector3(cos(theta), 0, sin(theta)) * radius_at(y))
	return ring


func create_mesh(species: Species, rng: RandomNumberGenerator) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones := PackedColorArray()
	for i in species.sides:
		tones.append(species.bark.darkened(rng.randf_range(0.0, 0.22)).srgb_to_linear())

	heights.resize(5)
	for i in range(1, 7):
		var y := lerpf(REFERENCE_HEIGHT, length_m, i / 6.0)
		heights.append(y)

	var previous := _ring(0.0, species.sides)
	for i in range(1, heights.size()):
		var ring := _ring(heights[i], species.sides)
		for side in species.sides:
			var next := (side + 1) % species.sides
			var a := previous[side]
			var b := previous[next]
			var c := ring[next]
			var d := ring[side]
			var normal := (d - a).cross(b - a).normalized()
			var tone := tones[side].darkened(rng.randf_range(0.0, 0.09))
			_quad(surface, a, b, c, d, tone, normal)
			# Short lenticels on birches, longer vertical fissures on rough bark.
			if rng.randf() < 0.62:
				var horizontal := species.pale_bark
				var u := rng.randf_range(0.0, 0.32) if horizontal else rng.randf_range(0.07, 0.79)
				var v := rng.randf_range(0.11, 0.83) if horizontal else rng.randf_range(0.0, 0.37)
				var w := rng.randf_range(0.32, 0.67) if horizontal else 0.115
				var h := 0.07 if horizontal else 0.59
				var bias := normal * 0.0018
				var p := a.lerp(d, v) + bias
				var q := b.lerp(c, v) + bias
				var r := a.lerp(d, v + h) + bias
				var s := b.lerp(c, v + h) + bias
				_quad(surface, p.lerp(q, u), p.lerp(q, u + w), r.lerp(s, u + w * 0.81),
						r.lerp(s, u + 0.04), species.markings.srgb_to_linear(), normal)
		previous = ring
	# Close the two ends without welding away the facets.
	for y in [0.0, length_m]:
		var edge := _ring(y, species.sides)
		surface.set_color(tones[0])
		surface.set_normal(Vector3.DOWN if y == 0 else Vector3.UP)
		for i in range(1, species.sides - 1):
			surface.add_vertex(edge[0])
			surface.add_vertex(edge[i + 1] if y == 0 else edge[i])
			surface.add_vertex(edge[i] if y == 0 else edge[i + 1])
	surface.index()
	return surface.commit()


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		color: Color, normal: Vector3) -> void:
	surface.set_color(color)
	surface.set_normal(normal)
	for v in [a, b, c, a, c, d]:
		surface.add_vertex(v)


## Interpolate between rendered rings, including taper and bend near the roots.
## XYZ is the centre of the cross section and W is its circumradius in metres.
func cross_section(y: float) -> Vector4:
	var upper := clampi(heights.bsearch(y), 1, heights.size() - 1)
	var a := heights[upper - 1]
	var b := heights[upper]
	var t := clampf(inverse_lerp(a, b, y), 0.0, 1.0)
	var c := center_at(a).lerp(center_at(b), t)
	return Vector4(c.x, c.y, c.z, lerpf(radius_at(a), radius_at(b), t))


func radial_normal(p: Vector3) -> Vector3:
	var offset := p - center_at(p.y)
	return Vector3(offset.x, 0, offset.z).normalized()


func surface_point(p: Vector3, rise_m := 0.0) -> Vector3:
	# Follow a single face even as the centre line shifts with height.
	var y := clampf(p.y + rise_m, 0.02, length_m - 0.02)
	return center_at(y) + radial_normal(p) * radius_at(y)


func _outside(p: Vector3) -> bool:
	return p.y < 0.0 or p.y > length_m or (p - center_at(p.y)).length_squared() > radius_at(p.y) ** 2


## Sweep against the same taper as the visual mesh. The broad Jolt spans
## overlap at their caps and miss the lower part of the root flare.
func intersect_edge(start: Vector3, end: Vector3) -> Dictionary:
	if not _outside(start):
		return {}
	var spacing := maxf(radius_at(start.y) * 0.5, 0.009)
	var n := clampi(ceili(start.distance_to(end) / spacing), 1, 112)
	var low := start
	for i in range(1, n + 1):
		var high := start.lerp(end, float(i) / n)
		if _outside(high):
			low = high
			continue
		for k in 8:
			var mid := (low + high) * 0.5
			if _outside(mid):
				low = mid
			else:
				high = mid
		return {"position": high, "normal": radial_normal(high)}
	return {}
