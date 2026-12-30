extends StaticBody3D

# Distances in metres. Only the surfaces the player can reach need colliders.
const STONE := Color("b29b80")
const TRIM := Color("e2c497")
const SHADE := Color("78655d")
const MOSS := Color("759343")
const CLOTH := Color("bd3930")
const GOLD := Color("ffd064")

var rng := RandomNumberGenerator.new()
var blocks: Array[Transform3D] = []
var tints := PackedColorArray()
var crowns: Array[Transform3D] = []
var needles := PackedColorArray()


func _ready() -> void:
	rng.seed = 812
	_ground()
	_gateway()
	_garden()
	_hills()

	var cone := CylinderMesh.new()
	cone.radial_segments = 7
	cone.rings = 1
	cone.bottom_radius = 0.5
	cone.top_radius = 0.0
	cone.height = 1.0
	_batch($Stonework, BoxMesh.new(), blocks, tints)
	_batch($Foliage, cone, crowns, needles)
	blocks.clear()
	tints.clear()
	crowns.clear()
	needles.clear()


func _batch(target: MultiMeshInstance3D, mesh: PrimitiveMesh, poses: Array[Transform3D],
		colors: PackedColorArray) -> void:
	var surface := StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.roughness = 1.0
	mesh.material = surface
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = poses.size()
	for i in poses.size():
		instances.set_instance_transform(i, poses[i])
		# Forward+ multiplies instance colors in linear light.
		instances.set_instance_color(i, colors[i].srgb_to_linear())
	target.multimesh = instances


func _box(pos: Vector3, size: Vector3, color: Color, angle: float = 0.0) -> void:
	var basis := Basis(Vector3.BACK, angle).scaled_local(size)
	blocks.append(Transform3D(basis, pos))
	tints.append(color)


func _solid(pos: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = pos
	add_child(collider)


func _ground() -> void:
	var floor_size := Vector3(26, 1, 32)
	_solid(Vector3(0, -0.5, -3), floor_size)
	_box(Vector3(0, -0.52, -3), floor_size, Color("506033"))
	# A level surface under the flagstone joints keeps movement and bob even.
	var paving := [Color("bead91"), Color("ac9680"), Color("caba9f"), Color("b8a592")]
	var turf := [Color("5b8a4d"), Color("688f4b"), Color("799850"), Color("6f9043")]
	for z in range(-19, 13):
		for x in range(-13, 13):
			var pos := Vector3(x + 0.5, -0.08, z + 0.5)
			var path := absf(pos.x) < 2 or absf(pos.z + 2) < 2
			if path or (absf(pos.x) < 3 and rng.randf() < 0.24):
				_box(pos, Vector3(0.982, 0.16, 0.982), paving[rng.randi_range(0, 3)])
			else:
				_box(pos, Vector3(1, 0.15, 1), turf[rng.randi_range(0, 3)])

	# Dark border stones make ground speed easier to read at low resolution.
	for side in [-1, 1]:
		for z in range(-18, 12):
			if absf(z + 2.5) > 1.5:
				var line := Vector3(side * 1.81, 0.004, z + 0.5)
				_box(line, Vector3(0.16, 0.014, 0.96), SHADE)
				_box(line, Vector3(0.042, 0.018, 0.92), TRIM)
		_parapet(Vector3(side * 12.6, 0, -3), Vector3(0.8, 1.5, 32))
		# Continue the four-metre avenue through the north wall, including its backstop.
		_parapet(Vector3(side * 7.15, 0, -18.6), Vector3(10.1, 1.5, 0.8))
		# Keep the far edge of the parapet closed even when jumping from a block.
		_solid(Vector3(side * 12.95, 2, -3), Vector3(0.1, 4, 32))
		_solid(Vector3(side * 7.5, 2, -18.95), Vector3(10.8, 4, 0.1))
	_parapet(Vector3(0, 0, 12.6), Vector3(24.4, 1.5, 0.8))
	_solid(Vector3(0, 2, 12.95), Vector3(26, 4, 0.1))

	# Three different heights to judge takeoff, clearance and landing.
	for i in 3:
		var height := 0.42 * (i + 1)
		var center := Vector3(-3.4 - 2.0 * i, 0, 2.3)
		_box(center + Vector3.UP * (height - 0.12) * 0.5, Vector3(1.65, height - 0.12, 1.65), STONE)
		_box(center + Vector3.UP * (height - 0.06), Vector3(1.85, 0.12, 1.85), TRIM)
		_solid(center + Vector3.UP * height * 0.5, Vector3(1.85, height, 1.85))


func _parapet(center: Vector3, size: Vector3) -> void:
	var middle := center + Vector3.UP * size.y * 0.5
	_solid(middle, size)
	_box(middle, size, STONE)
	_box(center + Vector3.UP * 1.43, size * Vector3(1, 0.1, 1) + Vector3(0.14, 0, 0.14), TRIM)


func _pillar(base: Vector3, height: float, width: float) -> void:
	_solid(base + Vector3.UP * height * 0.5, Vector3(width, height, width))
	var count := ceili(height / 0.85)
	for i in count:
		var y := (i + 0.5) * height / count
		var shade := STONE.darkened(rng.randf_range(0.0, 0.19))
		_box(base + Vector3.UP * y, Vector3(width, height / count - 0.014, width), shade)
	for y in [0.17, height - 0.17]:
		_box(base + Vector3.UP * y, Vector3(width + 0.26, 0.34, width + 0.26), TRIM)
	_box(base + Vector3.UP * (height - 0.43), Vector3(width + 0.09, 0.14, width + 0.09), SHADE)
	_box(base + Vector3.UP * (height + 0.04), Vector3(width + 0.18, 0.11, width + 0.18), MOSS)


func _gateway() -> void:
	for side in [-1, 1]:
		_pillar(Vector3(2.8 * side, 0, -5), 3.65, 1.22)
		_pillar(Vector3(4.8 * side, 0, -5), 5.7, 0.95)
		_pillar(Vector3(6.0 * side, 0, -12), 2.7, 1.05)
		_pillar(Vector3(4.55 * side, 0, 3.65), 2.1 if side < 0 else 3.4, 0.92)
		_banner(4.8 * side)
		_box(Vector3(side * 3.75, 3.38, -5), Vector3(1.85, 0.36, 0.92), TRIM)
		_solid(Vector3(side * 3.75, 3.38, -5), Vector3(1.85, 0.36, 0.92))

	# Radial stone voussoirs with an inset golden keystone.
	var hub := Vector3(0, 3.65, -5)
	for i in 15:
		var theta := PI * (i + 0.5) / 15.0
		var radial := Vector3(cos(theta), sin(theta), 0)
		var color := TRIM if i % 2 == 0 else STONE
		_box(hub + radial * 2.8, Vector3(1.08, 0.615, 1.2), color, theta)
		_box(hub + radial * 3.36, Vector3(0.12, 0.706, 1.31), SHADE, theta)
		if i == 7:
			var key := hub + radial * 2.8 + Vector3.BACK * 0.62
			_box(key, Vector3(0.48, 0.48, 0.08), GOLD, PI / 4.0)
			_box(key + Vector3.BACK * 0.05, Vector3(0.24, 0.24, 0.06), SHADE, PI / 4.0)


func _banner(x: float) -> void:
	_box(Vector3(x, 5.06, -4.3), Vector3(1.72, 0.1, 0.11), SHADE)
	_box(Vector3(x, 3.76, -4.26), Vector3(1.28, 2.62, 0.065), CLOTH)
	_box(Vector3(x, 2.46, -4.26), Vector3(0.9, 0.9, 0.04), CLOTH, PI / 4.0)
	for side in [-1, 1]:
		_box(Vector3(x + side * 0.55, 3.76, -4.22), Vector3(0.038, 2.6, 0.018), GOLD)
	_box(Vector3(x, 3.86, -4.21), Vector3(0.54, 0.54, 0.02), GOLD, PI / 4.0)
	_box(Vector3(x, 3.86, -4.19), Vector3(0.33, 0.33, 0.02), CLOTH, PI / 4.0)
	_box(Vector3(x, 3.86, -4.17), Vector3(0.12, 0.12, 0.02), GOLD, PI / 4.0)


func _garden() -> void:
	for site in [Vector3(-8, 0, -7), Vector3(8, 0, -9), Vector3(9, 0, 3),
			Vector3(-9, 0, 8), Vector3(5, 0, 9), Vector3(-5, 0, -15)]:
		_tree(site, rng.randf_range(4.8, 7.8), true)

	var flowers := [Color("ffb732"), Color("fff2c4"), Color("fa6246")]
	for i in 540:
		var p := Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-18, 12))
		if absf(p.x) < 2.05 or absf(p.z + 2) < 2.05:
			continue
		var height := rng.randf_range(0.09, 0.32)
		for j in 3:
			var blade := p + Vector3((j - 1) * 0.07, height * 0.4, rng.randf_range(-0.09, 0.09))
			var tint := Color("aabf4f") if j == 1 else Color("658432")
			_box(blade, Vector3(0.048, height, 0.052), tint, (1 - j) * 0.48)
		if rng.randf() < 0.28:
			_box(p + Vector3.UP * height, Vector3(0.116, 0.093, 0.115), flowers[i % 3])


func _tree(base: Vector3, height: float, solid: bool) -> void:
	var trunk := Vector3(0.55, height * 0.65, 0.55)
	_box(base + Vector3.UP * trunk.y * 0.5, trunk, Color("624839"))
	if solid:
		_solid(base + Vector3.UP * trunk.y * 0.5, trunk)
	for i in 3:
		var diameter := height * (0.57 - 0.11 * i)
		var center := base + Vector3.UP * height * (0.49 + i * 0.15)
		_cone(center, Vector3(diameter, height * 0.49, diameter), Color("1d564d").lightened(0.076 * i))


func _cone(center: Vector3, size: Vector3, color: Color) -> void:
	var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled_local(size)
	crowns.append(Transform3D(basis, center))
	needles.append(color)


func _hills() -> void:
	for i in 42:
		var angle := i * TAU / 42.0
		var direction := Vector3(cos(angle), 0, sin(angle))
		var height := rng.randf_range(23, 54)
		var center := direction * rng.randf_range(56, 88) + Vector3.UP * (height * 0.5 - 21)
		# Keep the old skyline beyond the new playable clearing.
		if center.z < -16.0 and absf(center.x) < 62.0:
			center += direction * 53.0
		_cone(center, Vector3(38, height, 36), Color("55718a"))
		_cone(center + Vector3.UP * height * 0.406, Vector3(7.2, height * 0.19, 6.82), Color("ecf6ee"))
		var backdrop := direction * rng.randf_range(24, 34) + Vector3.DOWN * 3
		if backdrop.z < -14.0:
			backdrop += direction * 68.0
		_tree(backdrop, rng.randf_range(6, 16), false)
