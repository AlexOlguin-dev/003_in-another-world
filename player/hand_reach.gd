extends RayCast3D
class_name HandReach

## A single line of sight for both hands. Walls and other objects block the ray.
@export var player: CharacterBody3D
@export_range(0.6, 4.0, 0.05) var reach_m := 2.65


func _ready() -> void:
	add_exception(player)
	target_position = Vector3.FORWARD * reach_m


func target() -> Carryable:
	var item := get_collider() as Carryable
	if item != null and item.holder == null:
		return item
	return null


func can_reach(item: Carryable, local_contact: Vector3) -> bool:
	# Keep the original hit while the arm reaches, even if the player turns.
	var contact := item.to_global(local_contact)
	if item.holder != null or global_position.distance_squared_to(contact) > reach_m * reach_m:
		return false
	var sight := PhysicsRayQueryParameters3D.create(global_position, contact, collision_mask,
			[player.get_rid(), item.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(sight).is_empty()


func place(item: Carryable, hand: Node2D, side: float) -> bool:
	var space := get_world_3d().direct_space_state
	var size := item.placement_box.size
	var facing := player.global_basis.orthonormalized()
	var orientation := facing * item.placement_basis
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = item.placement_box
	query.margin = 0.035
	query.exclude = [player.get_rid(), item.get_rid()]
	# Start with the rear face at the player's chest. The full length of a tool
	# would otherwise extend into the wall behind a player turning away from it.
	var forward := -facing.z
	var half_depth := (orientation.inverse() * forward).abs().dot(size) * 0.5
	var start := global_position - Vector3.UP * 0.36 + forward * (half_depth + query.margin)
	query.transform = Transform3D(orientation, start)
	# A shape cast ignores initial penetrations, so check the starting volume as well.
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var distance := minf(1.37, reach_m * 0.68)
	var lateral := facing.x * side * (size.x * 0.5 + 0.145)
	var pitch := -global_basis.z.y
	var end := global_position + forward * distance + lateral
	end.y += clampf(pitch * 0.95, -0.86, 0.4) - 0.36
	var motion := end - start
	query.motion = motion
	var safe_fraction := space.cast_motion(query)[0]
	var travel := motion * maxf(0.0, safe_fraction - 0.025)
	if (start + travel - global_position).dot(forward) < 0.65:
		return false

	# Include the capsule in the final check and keep the held item on a blocked release.
	var pose := Transform3D(orientation, start + travel)
	query.transform = pose
	query.motion = Vector3.ZERO
	query.exclude = [item.get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	item.release(hand, pose)
	return true
