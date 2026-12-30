extends Node3D

const Terrain = preload("res://world/forest/terrain.gd")
const KIT := preload("res://assets/forest/models/undergrowth.glb")
const SURFACE := preload("res://forest/materials/undergrowth.tres")

var rng := RandomNumberGenerator.new()
var library := {}


func _ready() -> void:
	rng.seed = 12101
	var models := KIT.instantiate()
	for piece in models.get_children():
		if piece is MeshInstance3D:
			library[String(piece.name).trim_prefix("undergrowth_")] = piece.mesh
	models.free()
	# Keep each batch local enough to cull out the other two sectors.
	for site in [-1, 0, 1]:
		_meadow(site)
	_rim()
	library.clear()


func _meadow(side: int) -> void:
	var patches := {"Grass": [], "Fern": [], "Flowers": [], "Rock": []}
	for i in 228:
		var center := Vector2(side * Terrain.SECTOR_SPACING + rng.randf_range(-12.5, 12.5),
				rng.randf_range(-47.5, -1.5))
		if Terrain.trail_distance(center) < 1.85:
			continue
		var base := Terrain.ground_point(center)
		var amount := rng.randf_range(0.6, 1.22)
		for j in 4:
			var offset := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.06, 0.56)
			patches.Grass.append(_pose(Terrain.ground_point(center + offset), amount * rng.randf_range(0.5, 1.2)))
		if i % 4 == 0:
			patches.Flowers.append(_pose(base, amount * 1.14))
		elif i % 9 == 0:
			patches.Fern.append(_pose(base, amount))
		elif i % 3 == 0:
			patches.Rock.append(_pose(base, rng.randf_range(0.09, 0.30)))
	for part in patches:
		_batch(part, patches[part], str(side + 2))


func _rim() -> void:
	var outcrops := []
	for x in range(-41, 42, 2):
		var p := Vector2(x, -51)
		outcrops.append(_pose(Terrain.ground_point(p), rng.randf_range(1.6, 3.4)))
	for side in [-1, 1]:
		for z in range(-49, 0, 2):
			var p := Vector2(41 * side, z)
			outcrops.append(_pose(Terrain.ground_point(p), rng.randf_range(1.5, 3.0)))
		for x in range(4, 42, 2):
			var p := Vector2(x * side, -0.2)
			outcrops.append(_pose(Terrain.ground_point(p), rng.randf_range(1.0, 2.2)))
	_batch("Rock", outcrops, "Rim")


func _pose(pos: Vector3, size: float) -> Transform3D:
	var rot := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
	return Transform3D(rot.scaled_local(Vector3.ONE * size), pos)


func _batch(part: String, transforms: Array, suffix: String) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = library[part]
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var display := MultiMeshInstance3D.new()
	display.name = part + suffix
	display.multimesh = batch
	display.material_override = SURFACE
	if part != "Rock":
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
