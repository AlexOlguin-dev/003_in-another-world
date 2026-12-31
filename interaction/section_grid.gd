extends RefCounted

## A section is a disk of fibre cells. Only a contact in this axial band can
## affect it. Cells are addressed in local XZ, never by the tree's species.
var height_m: float
var radius_m: float
var intact := 1.0
var remaining := 1.0
var centroid := Vector2.ZERO
var positions := PackedVector2Array()
var fibres := PackedFloat32Array()
var strikes: Array[Dictionary] = []
var _cell_area: float


func _init(y: float, radius: float, grid: int) -> void:
	height_m = y
	radius_m = radius
	var step := radius * 2.0 / grid
	_cell_area = step * step
	for x in grid:
		for z in grid:
			var local := (Vector2(x, z) + Vector2.ONE * 0.5) * step - Vector2.ONE * radius
			if local.length_squared() <= radius * radius:
				positions.append(local)
				fibres.append(1.0)


## Bounded diagnostic history. The fibres and the surface mask retain the
## contribution of a strike after its individual record has expired.
func record(impact: Dictionary) -> void:
	if strikes.size() == 24:
		strikes.pop_front()
	strikes.append(impact)


func carve(outward: Vector2, travel: Vector2, area_m2: float) -> float:
	# Visit fibres in the order the edge encounters them. A slanted approach
	# favours one flank. A notch on the opposite face still starts in sound wood.
	var tangent := outward.orthogonal()
	var skew := clampf(travel.dot(tangent), -0.8, 0.8)
	var front := PackedFloat32Array()
	for point in positions:
		var depth := radius_m - point.dot(outward)
		var across := absf(point.dot(tangent) - skew * depth * 0.36)
		front.append(depth + across * 0.44)
	var order := []
	for i in positions.size():
		if fibres[i] > 0.0:
			order.append(i)
	order.sort_custom(func(i, j): return front[i] < front[j])

	var budget := minf(area_m2 / _cell_area, fibres.size() * 0.29)
	var deepest := 0.0
	for i in order:
		if budget <= 0.0:
			break
		var removed := minf(budget, fibres[i])
		fibres[i] -= removed
		budget -= removed
		deepest = maxf(deepest, front[i] + sqrt(_cell_area) * (0.5 - fibres[i]))

	var sound := 0.0
	centroid = Vector2.ZERO
	for i in fibres.size():
		sound += fibres[i]
		centroid += positions[i] * fibres[i]
	intact = sound / fibres.size()
	centroid /= maxf(0.001, sound)
	# A narrow eccentric ligament carries less bending load than a centred core.
	remaining = intact * (1.0 - 0.28 * clampf(centroid.length() / radius_m, 0, 1))
	return clampf(deepest, 0.0, 2.0 * radius_m)
