extends StaticBody3D

# Local -Z goes from the courtyard threshold to the far edge of the clearing.
const HALF_WIDTH := 42
const DEPTH := 52
const FORK := Vector2(0, -8)
const SECTOR_SPACING := 25.0


func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-DEPTH, 1):
		for x in range(-HALF_WIDTH, HALF_WIDTH + 1):
			var p := Vector2(x, z)
			var shade := 0.5 + 0.22 * sin(x * 0.47 + z * 0.28) + 0.28 * cos(z * 0.67 - x * 0.17)
			surface.set_uv(Vector2(trail_distance(p), shade))
			surface.add_vertex(Vector3(x, _height(p), z))
	var row := HALF_WIDTH * 2 + 1
	for z in DEPTH:
		for x in (row - 1):
			var a := z * row + x
			for index in [a, a + 1, a + 1 + row, a, a + 1 + row, a + row]:
				surface.add_index(index)
	surface.generate_normals()
	var ground := surface.commit()
	$Meadow.mesh = ground
	$GroundCollider.shape = ground.create_trimesh_shape()
	# The only opening in the perimeter is the four-metre return path.
	_edge(Vector3(0, 2, -DEPTH), Vector3(HALF_WIDTH * 2, 10, 0.4))
	for side in [-1, 1]:
		_edge(Vector3(HALF_WIDTH * side, 2, -DEPTH / 2), Vector3(0.4, 10, DEPTH))
		_edge(Vector3(22 * side, 2, 0), Vector3(40, 10, 0.35))


func _edge(center: Vector3, size: Vector3) -> void:
	var edge := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	edge.shape = box
	edge.position = center
	add_child(edge)


static func trail_distance(point: Vector2) -> float:
	var d := distance_to_segment(point, Vector2.ZERO, FORK)
	for side in [-1, 0, 1]:
		var bend := Vector2(side * SECTOR_SPACING, -16)
		d = minf(d, distance_to_segment(point, FORK, bend))
		d = minf(d, distance_to_segment(point, bend, Vector2(bend.x, -37)))
	return d


static func distance_to_segment(point: Vector2, start: Vector2, end: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, start, end))


static func _height(p: Vector2) -> float:
	var slope := sin(p.x * 0.18 + p.y * 0.14) * 0.39 + cos(p.y * 0.29) * 0.32
	var hollow := cos(p.x * 0.41) * sin(p.y * 0.52) * 0.16
	var rim := maxf(absf(p.x) - HALF_WIDTH + 5.0, -p.y - DEPTH + 6.0)
	var rise := 2.7 * smoothstep(0.0, 5.0, rim)
	return (slope + hollow + rise) * smoothstep(0, 8, -p.y)


## Interpolate on the same two triangles as the ground collision, even on a hillside.
static func ground_point(p: Vector2) -> Vector3:
	var cell := p.floor()
	var f := p - cell
	var a := _height(cell)
	var c := _height(cell + Vector2.ONE)
	var y := a * (1.0 - maxf(f.x, f.y)) + c * minf(f.x, f.y)
	if f.x > f.y:
		y += _height(cell + Vector2.RIGHT) * (f.x - f.y)
	else:
		y += _height(cell + Vector2.DOWN) * (f.y - f.x)
	return Vector3(p.x, y, p.y)
