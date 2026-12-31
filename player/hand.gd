extends Node2D
class_name PlayerHand

const OPEN_WRIST := Vector2(228, 836)
const OPEN_OVERDRAW := Vector2(74, 80)
const GRIP_OVERDRAW := Vector2(72, 83)
const CONTACT := 0.105
const RETURN := 0.14
const DURATION := CONTACT + RETURN

@export var action: StringName
@export var right_side := false
@export var open_hand: Texture2D
@export var grips: Array[HandGrip]
@export var aim: HandReach

@onready var palm: Sprite2D = $Palm
@onready var anchor: Marker2D = $Anchor
@onready var item_art: Sprite2D = $Anchor/Object
@onready var fingers: Sprite2D = $Fingers

var recoil := 0.0
var input_locked := false
var partner: PlayerHand
var held: Carryable
var _pending: Carryable
var _contact_local: Vector3
var _elapsed := DURATION
var _rest := Vector2.ZERO
var _size := 1.0
var _side := -1.0


func _ready() -> void:
	_side = 1.0 if right_side else -1.0
	_open()


func _open() -> void:
	held = null
	palm.texture = open_hand
	palm.offset = -Vector2(open_hand.get_width() - OPEN_WRIST.x if right_side else OPEN_WRIST.x, OPEN_WRIST.y)
	_rest = Vector2(-_side * (OPEN_WRIST.x - OPEN_OVERDRAW.x),
			OPEN_WRIST.y - open_hand.get_height() + OPEN_OVERDRAW.y)
	_size = 1.0
	fingers.hide()
	anchor.hide()
	item_art.texture = null


func _grip_for(item: Carryable) -> HandGrip:
	if item == null:
		return null
	for grip in grips:
		if grip.grip_type == item.definition.grip_type:
			return grip
	return null


func at_rest() -> bool:
	return _elapsed >= DURATION


func can_take(item: Carryable) -> bool:
	if input_locked or held != null or not at_rest() or _grip_for(item) == null:
		return false
	return item.definition.hands_required == 1 or (
			partner.held == null and partner.at_rest() and partner._grip_for(item) != null)


func _grasp(item: Carryable) -> void:
	var grip := _grip_for(item)
	if grip == null or (item.definition.hands_required == 2 and partner.held != null):
		return
	if not item.pick_up(self):
		return
	held = item
	var definition := held.definition
	var wrist := grip.wrist_px
	var width := grip.palm.get_width()
	var edge := width - wrist.x if right_side else wrist.x
	_rest = Vector2(-_side * (edge - GRIP_OVERDRAW.x),
			wrist.y - grip.palm.get_height() + GRIP_OVERDRAW.y)
	_size = grip.art_scale
	palm.texture = grip.palm
	palm.offset = -wrist
	fingers.texture = grip.fingers
	fingers.offset = -wrist
	anchor.position = grip.socket_px - wrist
	item_art.texture = definition.sprite
	item_art.offset = -definition.anchor_px
	# Mirror the object about the grasp point, never the independently drawn fingers.
	item_art.scale = Vector2(-_side, 1.0) * definition.sprite_scale
	anchor.show()
	fingers.show()


func _physics_process(delta: float) -> void:
	if input_locked:
		return
	if partner.held != null and partner.held.definition.hands_required == 2:
		return
	if _elapsed >= DURATION:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not Input.is_action_just_pressed(action):
			return
		if held == null:
			aim.force_raycast_update()
			_pending = aim.target()
			if not can_take(_pending):
				return
			_contact_local = _pending.to_local(aim.get_collision_point())
		_elapsed = 0.0

	var before := _elapsed
	_elapsed = minf(_elapsed + delta, DURATION)
	if before < CONTACT and _elapsed >= CONTACT:
		if held != null:
			if aim.place(held, self, _side):
				_open()
		elif is_instance_valid(_pending) and aim.can_reach(_pending, _contact_local):
			_grasp(_pending)
		_pending = null


func pose(screen: Vector2, art_scale: float, shift: Vector2, angle: float) -> void:
	var corner := Vector2(screen.x if right_side else 0.0, screen.y)
	var reach := 1.0 - smoothstep(0.0, 1.0, absf(_elapsed - CONTACT) / (CONTACT if _elapsed < CONTACT else RETURN))
	# Keep the cut edges of the forearm outside the screen through the reach.
	var safe_shift := shift.clamp(Vector2(-40, -40), Vector2(40, 64))
	safe_shift = safe_shift.lerp(Vector2(-_side * 52.0, -49.0), reach)
	var ratio := art_scale * _size
	position = (corner + (_rest + safe_shift) * ratio).round()
	if recoil > 0.001:
		angle += _side * recoil
		recoil *= exp(-get_process_delta_time() * 15.0)
	rotation = lerpf(clampf(angle, -0.125, 0.125), _side * 0.08, reach)
	scale = Vector2.ONE * ratio


## Pose the common wrist pivot. The edge, palm and fingers keep their grip offsets.
func apply_pose(art_scale: float, point: Vector2, depth: float, tilt: float) -> void:
	var spec := held.definition
	var edge := anchor.position + (spec.application.edge_px - spec.anchor_px) * item_art.scale
	var turn := spec.application.rest_angle + 0.14 * depth + 0.29 * tilt
	rotation = -_side * clampf(turn, -0.21, 0.87)
	scale = Vector2.ONE * art_scale * _size * lerpf(1.12, 0.98, (depth + 1.0) / 1.24)
	position = (point - (edge * scale).rotated(rotation)).round()
	show_extension(true)


func assist_pose(screen: Vector2, art_scale: float, primary: PlayerHand) -> void:
	var socket := primary.anchor.global_position
	var support := socket + Vector2(0.0, screen.y * 0.105).rotated(primary.rotation)
	position = (support - Vector2(-_side * 65, -27) * art_scale).round()
	rotation = primary.rotation * 0.55
	scale = Vector2.ONE * art_scale


func show_extension(enabled: bool) -> void:
	$Forearm.visible = enabled
	if not enabled or $Forearm.texture == palm.texture:
		return
	# Extend the two open boundaries of the supplied artwork behind the wrist.
	var width := palm.texture.get_width()
	var y := palm.texture.get_height() - 1.0
	var x := width - 1.0 if right_side else 0.0
	var shoulder := Vector2(x, y - 100.0)
	var corner := Vector2(x, y)
	var inner := Vector2(x - _side * 219.0, y)
	var reach := Vector2(560.0 * _side, 570.0)
	$Forearm.texture = palm.texture
	$Forearm.position = palm.offset
	$Forearm.polygon = PackedVector2Array([shoulder, corner, inner, inner + reach, corner + reach, shoulder + reach])
	$Forearm.uv = PackedVector2Array([shoulder, corner, inner, inner, corner, shoulder])
