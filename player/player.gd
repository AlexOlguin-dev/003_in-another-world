extends CharacterBody3D

@export_range(0.01, 0.5, 0.005) var sensitivity: float = 0.105
@export_range(45.0, 89.0) var pitch_limit: float = 84.0
@export var walk_speed: float = 4.2
@export var run_speed: float = 7.4
@export var jump_speed: float = 6.0
@export var gravity: float = 18.0

@onready var view = $View


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_window().focus_exited.connect(_release_mouse)


func _release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		_release_mouse()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var degrees: Vector2 = event.screen_relative * sensitivity
		rotation.y = wrapf(rotation.y - deg_to_rad(degrees.x), -PI, PI)
		view.rotation_degrees.x = clampf(view.rotation_degrees.x - degrees.y, -pitch_limit, pitch_limit)
		view.add_turn(degrees)


func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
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
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_speed
		view.impulse(0.72)

	var vertical_speed := velocity.y
	move_and_slide()
	if not grounded and is_on_floor() and vertical_speed < -1.0:
		view.impulse(minf(-vertical_speed * 0.35, 3.0))
