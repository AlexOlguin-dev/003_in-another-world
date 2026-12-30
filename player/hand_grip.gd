extends Resource
class_name HandGrip

## Both images use the very same canvas. All offsets are in unscaled pixels.
@export var grip_type: StringName = &"hold_1"
@export var palm: Texture2D
@export var fingers: Texture2D
@export var wrist_px: Vector2
@export var socket_px: Vector2
@export var art_scale := 1.18
