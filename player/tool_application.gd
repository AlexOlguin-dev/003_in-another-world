extends Node

const Feedback = preload("res://interaction/contact_feedback.gd")
const Profile = preload("res://items/tool_profile.gd")
const Sweep = preload("res://interaction/contact_sweep.gd")
const Hit = preload("res://interaction/tool_hit.gd")
const Gesture = preload("res://interaction/tool_motion.gd")

## Fraction of physical screen height for one full working stroke.
@export_range(0.10, 0.65, 0.01) var stroke_fraction := 0.23

@onready var player: CharacterBody3D = get_parent()
@onready var view: Node3D = $"../View"
@onready var camera: Camera3D = $"../View/Camera3D"
@onready var hands = $"../View/Hands"
@onready var hint = $"../View/Hands/ToolHint"

signal contact_registered(hit: Hit)

var last_result := {}
var last_hit: Hit
var sweep: Sweep
var motion: Gesture
var _relative := Vector2.ZERO
var active_hand: PlayerHand
var tool: Carryable
var surface: Node3D
var contact_local: Vector3
var _starting_eye: float
var _previous_eye: float
var _requested := MOUSE_BUTTON_NONE
var _button := MOUSE_BUTTON_NONE


func _ready() -> void:
	camera.get_viewport().size_changed.connect(_refit_view)


func _refit_view() -> void:
	if active():
		motion.place(motion.origin, motion.surface_normal, camera)


func active() -> bool:
	return _button != MOUSE_BUTTON_NONE


## A grip change is resolved on the next physics tick. Keep the working
## posture until the other grip has either acquired the target or failed.
func engaged() -> bool:
	return active() or _requested != MOUSE_BUTTON_NONE


func handle(event: InputEvent) -> bool:
	if event.is_action_pressed("release_mouse") and active():
		cancel()
		return true
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if active():
				var finish: bool = event.button_index == _button or not is_instance_valid(tool) \
						or tool.definition.hands_required == 2
				cancel()
				if finish:
					return true
			_relative = Vector2.ZERO
			_requested = event.button_index
			return true
	if engaged() and event is InputEventMouseMotion:
		_relative += event.screen_relative
		return true
	return false


func _physics_process(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		cancel()
		return
	if active():
		if not _still_valid():
			cancel()
			return
		var travel_px := maxf(1.0, get_window().size.y * stroke_fraction)
		motion.move(_relative / travel_px, delta)
		_relative = Vector2.ZERO
		var hit := sweep.sample(motion, delta, tool, player, surface, camera.global_position)
		if hit != null:
			last_hit = hit
			last_result = surface.apply_impact(hit, motion.profile)
			if last_result.get("loss", 0.0) > 0.0:
				tool.start_recovery()
			motion.feedback(hit, last_result.get("spring", 0.0))
			if last_result.get("broken", false):
				active_hand.recoil = motion.kick * 2.5
			Feedback.contact(player.get_parent(), hit, last_result)
			contact_registered.emit(hit)
			if not is_instance_valid(surface) or not surface.accepts_tool(motion.profile):
				cancel()
		return
	_update_focus()


func _usable_hand(hand: PlayerHand, target: Node3D, distance: float) -> PlayerHand:
	if not hand.at_rest() or not hand.partner.at_rest():
		return null
	# A shared grip may use either button. A one-handed tool never borrows
	# the other socket, even when both items use the very same resource.
	var other := hand.partner
	if hand.held == null and is_instance_valid(other.held) and other.held.definition.hands_required == 2:
		hand = other
	if not is_instance_valid(hand.held) or hand.held.holder != hand:
		return null
	var profile: Profile = hand.held.definition.application
	if profile == null or distance > profile.reach_m or not target.accepts_tool(profile):
		return null
	return hand


## Preview and activation share the first unobstructed contact and hand checks.
func _update_focus() -> void:
	var button := _requested
	_requested = MOUSE_BUTTON_NONE
	# A click and its first motion can arrive before the same physics tick.
	# Keep only that button's fresh input, including during a direct switch.
	var first_motion := _relative
	_relative = Vector2.ZERO
	if hands.left.held == null and hands.right.held == null:
		hint.clear()
		return
	var aim: RayCast3D = hands.left.aim
	aim.force_raycast_update()
	var hit := aim.get_collider() as Node3D
	if not is_instance_valid(hit) or not hit.has_method("accepts_tool") or not hit.has_method("apply_impact"):
		hint.clear()
		return
	var point := aim.get_collision_point()
	var normal := aim.get_collision_normal()
	if hit.has_method("sweep_edge"):
		# Broad collision spans extend beyond the bark on a tapered stem.
		var contact: Dictionary = hit.sweep_edge(camera.global_position, aim.to_global(aim.target_position))
		if contact.is_empty():
			hint.clear()
			return
		point = contact.position
		normal = contact.normal
	elif hit.has_method("tool_contact"):
		var actual: Dictionary = hit.tool_contact(point)
		point = actual.position
		normal = actual.normal
	var distance := camera.global_position.distance_to(point)
	var left := _usable_hand(hands.left, hit, distance)
	var right := _usable_hand(hands.right, hit, distance)
	if normal.is_zero_approx() or (left == null and right == null) or not _clear_sight(hit, point):
		hint.clear()
		return
	var hand: PlayerHand = left if button == MOUSE_BUTTON_LEFT else right
	if button == MOUSE_BUTTON_NONE or hand == null:
		hint.display(hit, point, left != null, right != null, MOUSE_BUTTON_NONE, left == right)
		return
	var profile: Profile = hand.held.definition.application
	var side := -1.0 if hand.right_side else 1.0
	# The reticle selects the object. Approach its near face from this grip
	# rather than aiming both blades at a single identical point in the bark.
	if hit.has_method("grip_contact"):
		var touch: Dictionary = hit.grip_contact(point, -camera.global_basis.x * side)
		if camera.global_position.distance_to(touch.position) <= profile.reach_m and _clear_sight(hit, touch.position):
			point = touch.position
			normal = touch.normal
	_starting_eye = view.position.y
	_previous_eye = _starting_eye
	active_hand = hand
	tool = hand.held
	surface = hit
	contact_local = hit.to_local(point)
	_button = button
	hands.left.input_locked = true
	hands.right.input_locked = true
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	_relative = first_motion
	sweep = Sweep.new()
	last_hit = null
	last_result = {}
	motion = Gesture.new()
	motion.begin(profile, point, normal, camera, side)
	hands.use_tool(self)
	hint.display(hit, point, left != null, right != null, button, left == right)


func _follow_posture() -> void:
	var eye_y := view.position.y
	if is_equal_approx(eye_y, _previous_eye):
		return
	_previous_eye = eye_y
	var base := surface.to_global(contact_local)
	var change := eye_y - _starting_eye
	var mark := base + Vector3.UP * change
	var normal := motion.surface_normal
	if surface.has_method("tool_contact"):
		var adjusted: Dictionary = surface.tool_contact(base, change)
		mark = adjusted.position
		normal = adjusted.normal
	# Move the entire working plane before sampling the mouse. Lowering the
	# body alone must never count as a swing, even with the edge at the bark.
	motion.place(mark, normal, camera)


func _still_valid() -> bool:
	if not is_instance_valid(surface) or not surface.is_inside_tree() or not is_instance_valid(tool):
		return false
	if not is_instance_valid(active_hand) or active_hand.held != tool or tool.holder != active_hand:
		return false
	if tool.definition.application != motion.profile:
		return false
	if not surface.accepts_tool(motion.profile):
		return false
	_follow_posture()
	var distance := camera.global_position.distance_to(motion.origin)
	return distance <= motion.profile.reach_m and _clear_sight(surface, motion.origin)


func _clear_sight(target: Node3D, mark: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, mark, 3,
			[player.get_rid(), target.get_rid()])
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func cancel() -> void:
	_requested = MOUSE_BUTTON_NONE
	_relative = Vector2.ZERO
	hint.clear()
	if not active():
		return
	hands.use_tool(null)
	motion = null
	sweep = null
	hands.left.input_locked = false
	hands.right.input_locked = false
	_button = MOUSE_BUTTON_NONE
	surface = null
	active_hand = null
	tool = null
	contact_local = Vector3.ZERO
