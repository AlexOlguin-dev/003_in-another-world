extends StaticBody3D

const Species = preload("res://forest/trees/species.gd")
const Stem = preload("res://forest/trees/stem_profile.gd")
const LEAVES := preload("res://forest/materials/leaves.tres")
const WOOD := preload("res://forest/materials/wood.tres")

@export var tree_id: StringName
@export var species: Species
@export_range(0.0, 1.0, 0.01) var maturity := 0.5
@export_range(0.0, 1.0, 0.01) var integrity := 1.0
## Zero selects a dimension from the species range.
@export var height_m := 0.0
@export var diameter_m := 0.0

var stem: Stem
var leaf_tint: Vector3


func _ready() -> void:
	if species == null:
		push_error("Assign a species to %s before planting it." % name)
		return
	if tree_id.is_empty():
		tree_id = StringName(get_path())
	# Properties belong to this individual. The GLB scenes and materials stay shared.
	species = species.duplicate(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_id.hash()
	if height_m <= 0.0:
		height_m = lerpf(species.height_range_m.x, species.height_range_m.y, maturity)
	if diameter_m <= 0.0:
		var girth := clampf(maturity + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
		diameter_m = lerpf(species.diameter_range_m.x, species.diameter_range_m.y, girth)
	stem = Stem.new(species, height_m, diameter_m, rng)
	$Trunk.mesh = stem.create_mesh(species, rng)
	_build_colliders()
	_build_crown(rng)


func _build_colliders() -> void:
	# A few coaxial spans approximate taper and lean, with a distinct lower bole.
	var levels := [0.0, minf(1.3, stem.length_m * 0.45), stem.length_m * 0.7, stem.length_m]
	for i in range(levels.size() - 1):
		var start := stem.center_at(levels[i])
		var end := stem.center_at(levels[i + 1])
		var span := end - start
		var cylinder := CylinderShape3D.new()
		cylinder.radius = stem.radius_at(lerpf(levels[i], levels[i + 1], 0.35))
		cylinder.height = span.length() + 0.02
		var collider := CollisionShape3D.new()
		collider.name = "StemSpan%d" % i
		collider.shape = cylinder
		collider.transform = Transform3D(Basis(Quaternion(Vector3.UP, span.normalized())), (start + end) / 2.0)
		add_child(collider)


func _build_crown(rng: RandomNumberGenerator) -> void:
	var hue := rng.randf_range(-0.16, 0.16)
	var value := rng.randf_range(0.87, 1.12)
	leaf_tint = Vector3(1.0 + hue, 1.0, 1.0 - hue) * value
	var bearing := rng.randf_range(0, TAU)
	var levels := species.socket_levels
	# Compress the lower tiers on young trees to keep the bole accessible at eye level.
	var first := levels[0] * height_m
	var last := levels[-1] * height_m
	var lift := clampf(species.first_branch_m - first, 0.0, last - first)
	for i in levels.size():
		var progress := float(i) / maxi(levels.size() - 1, 1)
		var reach := lerpf(species.reach.x, species.reach.y, progress) * height_m
		var arms := species.arms_per_level
		var socket_m := levels[i] * height_m + lift * (1.0 - progress)
		for j in arms:
			var angle := bearing + TAU * j / arms + rng.randf_range(-0.25, 0.25)
			var level := socket_m + rng.randf_range(-0.021, 0.021) * height_m
			var scale_m := reach * rng.randf_range(0.88, 1.10)
			var model := species.branches[rng.randi_range(0, species.branches.size() - 1)]
			_attach(model, level, angle, Vector3.ONE * scale_m)
		bearing += 2.39996  # Offset neighbouring tiers by the golden angle.
	var tip := height_m - stem.length_m
	var width := tip * species.crown_width
	_attach(species.leader, stem.length_m, bearing, Vector3(width, tip, width))


func _attach(model: PackedScene, height: float, angle: float, size: Vector3) -> void:
	# The GLB pivot is local to this socket. Branch wood and leaf clusters have
	# separate meshes and travel together with this exact stem coordinate.
	var socket := model.instantiate() as Node3D
	socket.name = "Socket%02d" % $Branches.get_child_count()
	socket.position = stem.center_at(height)
	socket.rotation.y = angle
	socket.scale = size
	socket.set_meta("stem_height_m", height)
	$Branches.add_child(socket)
	for part in socket.get_children():
		if part is MeshInstance3D:
			if part.name.ends_with("Foliage"):
				part.material_override = LEAVES
				part.set_instance_shader_parameter("leaf_tint", leaf_tint)
			else:
				part.material_override = WOOD
