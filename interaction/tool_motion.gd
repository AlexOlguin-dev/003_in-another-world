extends RefCounted

## The tool runs in a plane through the picked point. X is the arm's approach
## (lateral plus inward), Y moves along the surface. All spatial samples are in m.
const Hit = preload("res://interaction/tool_hit.gd")
const Profile = preload("res://items/tool_profile.gd")

var cursor := Vector2.ZERO
var side := 1.0
var axis: Vector3
var vertical: Vector3
var origin: Vector3
var surface_normal: Vector3
var point: Vector3
var previous: Vector3
var edge: Vector3
var kick := 0.0
var vibration := 0.0
var tilt := 0.0
var profile: Profile
var _projection: Projection
var _stop := 0.24
var _draw_m: float


func begin(spec: Profile, contact: Vector3, normal: Vector3, camera: Camera3D, sign_x: float) -> void:
	profile = spec
	side = sign_x
	cursor = Vector2(-0.83 * side, 0)
	place(contact, normal, camera)
	previous = point


## Reposition the working plane without adding travel or energy.
func place(contact: Vector3, normal: Vector3, camera: Camera3D) -> void:
	_projection = camera.get_camera_projection() * Projection(camera.global_transform.affine_inverse())
	var basis := camera.global_basis
	origin = contact
	surface_normal = normal
	vertical = Vector3.UP.slide(normal).normalized()
	if vertical.is_zero_approx():
		vertical = basis.y.slide(normal).normalized()
	var tangent := vertical.cross(normal)
	if tangent.dot(basis.x) < 0:
		tangent = -tangent
	axis = (tangent * (0.72 * side) - normal * 0.81).normalized()
	# On a curved flank the inward normal can outweigh the lateral component.
	# Keep the draw on the grip's screen side. Incidence still uses the actual
	# surface normal, so a glancing approach cannot become a square hit.
	if axis.dot(basis.x) * side < 0.44:
		axis = (axis.slide(basis.x) + basis.x * (0.49 * side)).normalized()
	_draw_m = _span(origin, -axis, profile.stroke_m * profile.swing_scale)
	point = _tip()
	edge = axis * cos(tilt) - vertical * sin(tilt)


## Clip in the working plane before sampling. Both the sprite and collision
## detection use the same 3D limit even if a close backswing crosses the eye.
func _span(base: Vector3, direction: Vector3, wanted: float) -> float:
	const Y_LIMIT := 0.80
	var p := _projection * Vector4(base.x, base.y, base.z, 1.0)
	var d := _projection * Vector4(direction.x, direction.y, direction.z, 0.0)
	var limit := wanted
	for sign_xy in [-1.0, 1.0]:
		var dx: float = sign_xy * d.x - 0.82 * d.w
		var dy: float = sign_xy * d.y - Y_LIMIT * d.w
		if dx > 0.0001:
			limit = minf(limit, (0.82 * p.w - sign_xy * p.x) / dx)
		if dy > 0.0001:
			limit = minf(limit, (Y_LIMIT * p.w - sign_xy * p.y) / dy)
	return maxf(0.0, limit)


## A short draw describes a flatter arc. The same path drives the displayed
## edge and the physics sweep. Holding the mouse still holds the pose.
func _lift(x: float) -> float:
	var draw := minf(x, 0.0) * _draw_m / (profile.stroke_m * profile.swing_scale)
	return profile.arc_lift_m * draw * draw


func _tip() -> Vector3:
	var x := cursor.x * side
	var length := _draw_m if x < 0.0 else profile.stroke_m * profile.swing_scale
	var base := origin + axis * (x * length)
	var height := _lift(x) - cursor.y * profile.vertical_m * profile.swing_scale
	var lift := vertical * signf(height)
	return base + lift * _span(base, lift, absf(height))


func stop_at(contact: Vector3) -> void:
	point = contact
	_stop = minf(0.0, (contact - origin).dot(axis) / maxf(_draw_m, 0.001))
	cursor.x = side * _stop
	var lift := (contact - origin).dot(vertical)
	cursor.y = (_lift(_stop) - lift) / (profile.vertical_m * profile.swing_scale)


func withdrawn() -> bool:
	# Measure from the actual stop, not the centre of an unclipped swing.
	var retreat := (_stop - cursor.x * side) * _draw_m
	if retreat < profile.minimum_draw_m:
		return false
	_stop = 0.24
	return true


## A reaction only affects the displayed grip. It never feeds a second contact
## into the sweep, nor can it re-arm the tool without user travel.
func feedback(impact: Hit, elasticity: float) -> void:
	kick = (0.018 + 0.053 * impact.feedback_level()) * (1.0 + elasticity * 0.36)
	if impact.result == Hit.Result.DEFLECTED:
		kick *= 2.5
	vibration = kick


func move(delta_screen: Vector2, dt: float) -> void:
	kick *= exp(-dt * 19.0)
	vibration = kick * sin(Time.get_ticks_msec() * 0.112)
	previous = point
	cursor += delta_screen
	cursor.x = side * clampf(cursor.x * side, -1.0, _stop)
	cursor.y = clampf(cursor.y, -1.0, 1.0)
	point = _tip()
	var step := point - previous
	if step.is_zero_approx():
		return
	var slope := atan2(-step.dot(vertical), absf(step.dot(axis)))
	tilt = lerpf(tilt, clampf(slope, -1.15, 1.15), 1.0 - exp(-step.length() * 9.0))
	edge = axis * cos(tilt) - vertical * sin(tilt)
