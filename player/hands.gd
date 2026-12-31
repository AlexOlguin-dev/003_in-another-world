extends CanvasLayer

@onready var left: PlayerHand = $LeftHand
@onready var right: PlayerHand = $RightHand
@onready var pickup_hint = $PickupHint

var breathing := 0.0
var screen := Vector2.ZERO
var art_scale := 1.0
var _use_mode


func use_tool(controller) -> void:
	_use_mode = controller
	pickup_hint.display(null, false, false)
	for hand in [left, right]:
		if controller != null:
			hand.recoil = 0.0
		hand.pose(screen, art_scale, Vector2.ZERO, 0.0)
		hand.show_extension(false)


func _ready() -> void:
	left.partner = right
	right.partner = left
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	screen = get_viewport().get_visible_rect().size
	art_scale = minf(screen.y / 900.0, screen.x / 1440.0)
	left.pose(screen, art_scale, Vector2.ZERO, 0.0)
	right.pose(screen, art_scale, Vector2.ZERO, 0.0)


func animate(phase: float, gait: float, sprint: float, lag: Vector2,
		air: float, impact: float, strength: float) -> void:
	if _use_mode != null:
		var stroke = _use_mode.motion
		var camera := get_viewport().get_camera_3d()
		var point := camera.unproject_position(stroke.point)
		var hand: PlayerHand = _use_mode.active_hand
		var depth: float = stroke.cursor.x * stroke.side
		hand.apply_pose(art_scale, point, depth, stroke.tilt + stroke.vibration * strength)
		if hand.held.definition.hands_required == 2:
			hand.partner.assist_pose(screen, art_scale, hand)
		return
	breathing = fmod(breathing + get_process_delta_time() * 1.85, TAU)
	var swing := sin(phase) * gait * lerpf(1.0, 1.75, sprint)
	var common := -lag * 33.0
	common.y += sin(breathing) * 3.0 - air * 26.0 - impact * 250.0
	var roll := lag.x * 0.08 + swing * 0.052
	var spread := absf(air) * 14.0 + cos(phase * 2.0) * gait * 4.0
	var step := Vector2(spread, 16.0 * swing)
	var tilt := air * 0.08 + impact * 0.6
	left.pose(screen, art_scale, (common - step) * strength, (roll - tilt) * strength)
	right.pose(screen, art_scale, (common + step) * strength, (roll + tilt) * strength)
	var focus := left.aim.target() if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else null
	pickup_hint.display(focus, left.can_take(focus), right.can_take(focus))
