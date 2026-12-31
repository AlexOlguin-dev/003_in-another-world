extends RigidBody3D

const Feedback = preload("res://interaction/contact_feedback.gd")

var source_id: StringName
var cut_m: float
var length_m: float
var landed := false
var _stump: RID


func release(stump: StaticBody3D, direction: Vector3, length: float, density: float,
		volume: float, elasticity: float) -> void:
	mass = maxf(0.3, density * volume)
	length_m = length
	continuous_cd = true
	var material := PhysicsMaterial.new()
	material.friction = 0.79
	material.bounce = 0.03 + elasticity * 0.08
	physics_material_override = material
	_stump = stump.get_rid()
	max_contacts_reported = 8
	# Give the newly free bole the angular speed of the initial buckle.
	# The matching translation approximates rotation about its cut end.
	var speed := clampf(1.28 / sqrt(length), 0.35, 1.32)
	angular_velocity = Vector3.UP.cross(direction) * speed
	linear_velocity = direction * (speed * length * 0.35) + Vector3.UP * 0.08
	Feedback.play(get_parent(), global_position, &"fall", -9.0)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if landed:
		return
	for i in state.get_contact_count():
		if state.get_contact_collider(i) == _stump:
			continue
		var support := state.get_contact_collider_object(i)
		if not (support is StaticBody3D or (support is RigidBody3D and support.freeze)):
			continue
		var normal := state.get_contact_local_normal(i)
		if normal.y < 0.6:
			continue

		# One end can touch first on uneven ground. Only allow the other end
		# to tip down, removing spin about the shaft and sideways sliding.
		var axis := state.transform.basis.y
		var hinge := axis.cross(Vector3.UP).normalized()
		state.angular_velocity = hinge * state.angular_velocity.dot(hinge)
		state.linear_velocity = Vector3.UP * minf(state.linear_velocity.y, 0.0)
		var tipping := state.angular_velocity.length() * length_m
		if absf(axis.dot(normal)) > 0.065 and tipping > 0.18:
			return

		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		landed = true
		_settle.call_deferred()
		return


func _settle() -> void:
	freeze = true
	max_contacts_reported = 0
	Feedback.play(get_parent(), global_position + global_basis.y * (length_m * 0.6), &"land", -1.0)
