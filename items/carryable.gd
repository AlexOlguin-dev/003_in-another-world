extends RigidBody3D
class_name Carryable

@export var definition: ItemDefinition

var holder: Node2D
var placement_box := BoxShape3D.new()
var placement_basis: Basis
var _saved_layer: int
var _saved_mask: int

# Recovery belongs to the physical item, across grips, drops and mode changes.
var _recovery_left := 0.0


func _physics_process(delta: float) -> void:
	_recovery_left = maxf(0.0, _recovery_left - delta)
	if _recovery_left == 0.0:
		set_physics_process(false)


func ready_to_strike() -> bool:
	return _recovery_left <= 0.0


func start_recovery() -> void:
	var spec := definition.application
	_recovery_left = spec.recovery_s * spec.balance_factor * sqrt(mass / 1.25)
	set_physics_process(_recovery_left > 0.0)


func _ready() -> void:
	set_physics_process(false)
	if definition == null or definition.model == null or definition.sprite == null:
		push_error("Assign a complete item definition to %s." % name)
		return
	mass = definition.mass_kg
	placement_basis = Basis.from_euler(definition.drop_rotation_degrees * (PI / 180.0))
	# Jolt allows a small amount of penetration at rest. Compensate along the
	# support axis only, keeping the visual dimensions and global physics intact.
	var skin := placement_basis.inverse() * Vector3.UP * definition.contact_padding_m
	placement_box.size = definition.dimensions_m + 2.0 * skin.abs()
	_build_model(skin)


func _build_model(skin: Vector3) -> void:
	var visual := definition.model.instantiate() as Node3D
	add_child(visual)
	var parts := visual.find_children("*", "MeshInstance3D", true, false)
	if visual is MeshInstance3D:
		parts.push_front(visual)
	var relative: Array[Transform3D] = []
	var bounds := AABB()
	for i in parts.size():
		var part := parts[i] as MeshInstance3D
		var local := global_transform.affine_inverse() * part.global_transform
		relative.append(local)
		var box := local * part.get_aabb()
		bounds = box if i == 0 else bounds.merge(box)

	if not bounds.has_volume():
		push_error("The physical model needs a mesh with volume.")
		return
	# Fit visible geometry and physics together, keeping the body origin at the centre.
	var factor := definition.dimensions_m / bounds.size
	var fit := Transform3D(Basis.from_scale(factor), -bounds.get_center() * factor)
	visual.transform = fit * visual.transform
	for i in parts.size():
		var part := parts[i] as MeshInstance3D
		var shape := part.mesh.create_convex_shape()
		shape.margin = 0.003
		var points := shape.points
		var pose := fit * relative[i]
		for j in points.size():
			var point := pose * points[j]
			points[j] = point + skin
			if not skin.is_zero_approx():
				points.append(point - skin)
		shape.points = points
		var collider := CollisionShape3D.new()
		collider.name = str(part.name) + "Collider"
		collider.shape = shape
		add_child(collider)


func pick_up(hand: Node2D) -> bool:
	if holder != null:
		return false
	holder = hand
	_saved_layer = collision_layer
	_saved_mask = collision_mask
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	collision_layer = 0
	collision_mask = 0
	hide()
	return true


func release(hand: Node2D, pose: Transform3D) -> void:
	if holder != hand:
		return
	global_transform = pose
	reset_physics_interpolation()
	collision_layer = _saved_layer
	collision_mask = _saved_mask
	holder = null
	show()
	freeze = false
	sleeping = false
