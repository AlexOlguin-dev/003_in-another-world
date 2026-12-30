extends CanvasLayer

# The PNGs have mirrored wrist pivots. Measurements are in the original artwork's pixels.
const WRIST := Vector2(228, 836)
const OVERDRAW := Vector2(74, 80)

@onready var left: Sprite2D = $LeftHand
@onready var right: Sprite2D = $RightHand

var breathing := 0.0
var screen := Vector2.ZERO
var art_scale := 1.0


func _ready() -> void:
	left.offset = -WRIST
	right.offset = -Vector2(right.texture.get_width() - WRIST.x, WRIST.y)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	screen = get_viewport().get_visible_rect().size
	art_scale = minf(screen.y / 900.0, screen.x / 1440.0)
	left.scale = Vector2.ONE * art_scale
	right.scale = left.scale
	_pose(left, -1.0, Vector2.ZERO, 0.0)
	_pose(right, 1.0, Vector2.ZERO, 0.0)


func animate(phase: float, gait: float, sprint: float, lag: Vector2,
		air: float, impact: float, strength: float) -> void:
	breathing = fmod(breathing + get_process_delta_time() * 1.85, TAU)
	var swing := sin(phase) * gait * lerpf(1.0, 1.75, sprint)
	var common := -lag * 33.0
	common.y += sin(breathing) * 3.0 - air * 26.0 - impact * 250.0
	var roll := lag.x * 0.08 + swing * 0.052
	var spread := absf(air) * 14.0 + cos(phase * 2.0) * gait * 4.0
	var step := Vector2(spread, 16.0 * swing)
	var tilt := air * 0.08 + impact * 0.6
	_pose(left, -1.0, (common - step) * strength, (roll - tilt) * strength)
	_pose(right, 1.0, (common + step) * strength, (roll + tilt) * strength)


func _pose(hand: Sprite2D, side: float, shift: Vector2, angle: float) -> void:
	var corner := Vector2(0.0 if side < 0.0 else screen.x, screen.y)
	var rest := Vector2(-side * (WRIST.x - OVERDRAW.x), WRIST.y - hand.texture.get_height() + OVERDRAW.y)
	# Keep both cut edges outside the frame even at maximum rotation and sway.
	var safe_shift := shift.clamp(Vector2(-40, -40), Vector2(40, 64))
	hand.position = (corner + (rest + safe_shift) * art_scale).round()
	hand.rotation = clampf(angle, -0.125, 0.125)
