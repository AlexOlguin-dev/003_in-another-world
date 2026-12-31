extends RefCounted

const Hit = preload("res://interaction/tool_hit.gd")
const Stroke = preload("res://interaction/tool_motion.gd")

var armed := true
var _draw := 0.0
var _speed := 0.0
var _idle := 0.0


func sample(stroke: Stroke, dt: float, body: Carryable, player: CharacterBody3D,
		surface: Node3D, eye: Vector3) -> Hit:
	var step := stroke.point - stroke.previous
	var inward := step.dot(stroke.axis)
	if not armed:
		# A fresh hit requires a real retreat past the preparation plane.
		if inward < 0.0 and stroke.withdrawn():
			armed = true
			reset_travel()
		return null
	if inward < -0.001:
		reset_travel()
		return null
	if inward <= 0.00001:
		if _draw > 0.0:
			_idle += dt
			if _idle >= 0.12:
				reset_travel()
		return null

	# Only forward movement of the working edge counts. Smooth over a short
	# time window so winding up slowly can still lead into a decisive stroke.
	var elapsed := dt + _idle
	_idle = 0.0
	var speed := inward / elapsed
	_speed = speed if _draw == 0.0 else lerpf(_speed, speed, 1.0 - exp(-elapsed / 0.055))
	var space := player.get_world_3d().direct_space_state
	var contact: Dictionary
	if surface.has_method("sweep_edge"):
		contact = surface.sweep_edge(stroke.previous, stroke.point)
		if not contact.is_empty():
			var block := PhysicsRayQueryParameters3D.create(stroke.previous, contact.position, 3,
					[player.get_rid(), surface.get_rid()])
			if not space.intersect_ray(block).is_empty():
				contact.clear()
	else:
		var query := PhysicsRayQueryParameters3D.create(stroke.previous, stroke.point, 3, [player.get_rid()])
		contact = space.intersect_ray(query)
	if contact.is_empty():
		_draw += inward
		return null

	var point: Vector3 = contact.position
	if contact.get("collider", surface) != surface or eye.distance_to(point) > stroke.profile.reach_m:
		reset_travel()
		return null
	armed = false
	# Only count the distance up to the first contact, even for a one-frame flick.
	_draw += maxf(0.0, (point - stroke.previous).dot(stroke.axis))
	var hit := Hit.new()
	hit.position = point
	hit.normal = contact.normal
	hit.direction = step.normalized()
	hit.edge = stroke.edge
	# Vertical adjustments cannot charge a short push against the bark.
	hit.travel_m = _draw
	hit.speed_m_s = _speed
	stroke.stop_at(point)
	hit.evaluate(stroke.profile, stroke.axis, body.ready_to_strike())
	return hit


func reset_travel() -> void:
	_draw = 0.0
	_speed = 0.0
	_idle = 0.0
