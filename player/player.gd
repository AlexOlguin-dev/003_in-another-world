extends CharacterBody3D

@export_range(0.01, 0.5, 0.005) var sensitivity: float = 0.105
@export_range(45.0, 89.0) var pitch_limit: float = 84.0
@export var walk_speed: float = 4.2
@export var run_speed: float = 7.4
@export var jump_speed: float = 6.0
@export var gravity: float = 18.0

@export_group("Posture")
## Separate exploration toggle. The wheel is available while working regardless.
@export var posture_enabled := false
@export_range(0.65, 1.55, 0.01) var minimum_eye_m := 0.70
@export_range(0.7, 1.6, 0.01) var crouch_eye_m := 1.10
@export_range(0.5, 5.0, 0.1) var posture_speed := 2.6
@export_range(0.01, 0.2, 0.005) var wheel_step_m := 0.075

var crouched := false
var _standing_eye: float
var _target_eye: float
var _headroom: float
var _capsule: CapsuleShape3D
@onready var collider: CollisionShape3D = $Collider

@onready var view = $View
@onready var application = $Application


func _ready() -> void:
	_standing_eye = view.position.y
	_target_eye = _standing_eye
	_capsule = collider.shape.duplicate()
	collider.shape = _capsule
	_headroom = _capsule.height - _standing_eye
	minimum_eye_m = clampf(minimum_eye_m, 2.0 * _capsule.radius - _headroom, _standing_eye)
	crouch_eye_m = clampf(crouch_eye_m, minimum_eye_m, _standing_eye)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_window().focus_exited.connect(_release_mouse)


func _release_mouse() -> void:
	application.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if application.active() and event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var sign_y := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			var step: float = event.factor if event.factor > 0.0 else 1.0
			_target_eye = clampf(_target_eye + sign_y * step * wheel_step_m, minimum_eye_m, _standing_eye)
			return
	if posture_enabled and not application.active() and event.is_action_pressed("crouch"):
		crouched = not crouched
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right") \
			or event.is_action_pressed("move_forward") or event.is_action_pressed("move_back"):
		application.cancel()
	if application.handle(event):
		return
	if event.is_action_pressed("release_mouse"):
		_release_mouse()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var degrees: Vector2 = event.screen_relative * sensitivity
		rotation.y = wrapf(rotation.y - deg_to_rad(degrees.x), -PI, PI)
		view.rotation_degrees.x = clampf(view.rotation_degrees.x - degrees.y, -pitch_limit, pitch_limit)
		view.add_turn(degrees)


func _adjust_posture(delta: float) -> void:
	if not application.engaged():
		_target_eye = crouch_eye_m if crouched else _standing_eye
	var rise: float = _target_eye - view.position.y
	if is_zero_approx(rise):
		return
	# Keep the feet fixed. Test just the next increment and resume standing
	# automatically once the space above the capsule is clear.
	var step := clampf(rise, -posture_speed * delta, posture_speed * delta)
	if step > 0.0 and test_move(global_transform, Vector3.UP * step, null, safe_margin):
		return
	view.position.y += step
	_capsule.height = view.position.y + _headroom
	collider.position.y = _capsule.height * 0.5


func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if application.engaged() and not axes.is_zero_approx():
		application.cancel()
	_adjust_posture(delta)
	var direction := basis * Vector3(axes.x, 0.0, axes.y)
	var speed := run_speed if Input.is_action_pressed("sprint") else walk_speed
	var acceleration := 32.0 if grounded else 9.0
	var planar := Vector2(velocity.x, velocity.z).move_toward(
		Vector2(direction.x, direction.z) * speed, acceleration * delta
	)
	velocity.x = planar.x
	velocity.z = planar.y

	if not grounded:
		velocity.y -= gravity * delta
	elif not application.active() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_speed
		view.impulse(0.72)

	var vertical_speed := velocity.y
	move_and_slide()
	if not grounded and is_on_floor() and vertical_speed < -1.0:
		view.impulse(minf(-vertical_speed * 0.35, 3.0))
