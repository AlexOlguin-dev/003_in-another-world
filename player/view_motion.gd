extends Node3D

@export_range(0.0, 2.0, 0.05) var motion_intensity: float = 1.0
@export_range(0.0, 0.1, 0.001) var walk_bob: float = 0.027
@export_range(0.0, 0.1, 0.001) var run_bob: float = 0.052
@export_range(0.0, 2.0, 0.05) var hand_intensity: float = 1.0

@onready var body: CharacterBody3D = get_parent()
@onready var camera: Camera3D = $Camera3D
@onready var hands = $Hands

var stride := 0.0
var motion := 0.0
var running := 0.0
var turn_target := Vector2.ZERO
var turn_lag := Vector2.ZERO
var spring := 0.0
var spring_speed := 0.0
var airborne := 0.0


func add_turn(degrees: Vector2) -> void:
	turn_target = (turn_target + degrees * 0.12).limit_length(1.5)


func impulse(strength: float) -> void:
	spring_speed -= strength


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var speed := Vector2(body.get_real_velocity().x, body.get_real_velocity().z).length()
	var grounded := body.is_on_floor()
	var weight := 1.0 - exp(-12.0 * dt)
	var pace := clampf(speed / body.walk_speed, 0.0, 1.0) if grounded else 0.0
	var sprint := smoothstep(body.walk_speed, body.run_speed, speed)
	motion = lerpf(motion, pace, weight)
	running = lerpf(running, sprint, weight)
	if grounded:
		# One phase drives both hands and two footfalls per full stride.
		stride = fmod(stride + speed * 1.38 * dt, TAU)

	turn_lag = turn_lag.lerp(turn_target, 1.0 - exp(-14.0 * dt))
	turn_target *= exp(-9.0 * dt)
	var lift := 0.0 if grounded else clampf(body.velocity.y / body.jump_speed, -1.0, 1.0)
	airborne = lerpf(airborne, lift, weight)
	spring_speed -= (160.0 * spring + 17.0 * spring_speed) * dt
	spring += spring_speed * dt

	var bob := sin(stride * 2.0) * lerpf(walk_bob, run_bob, running) * motion
	camera.position.y = (bob + spring - airborne * 0.024) * motion_intensity
	hands.animate(stride, motion, running, turn_lag, airborne, spring, motion_intensity * hand_intensity)
