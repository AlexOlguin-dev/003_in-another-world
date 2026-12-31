extends Resource
class_name ItemDefinition

const ToolProfile = preload("res://items/tool_profile.gd")

@export_group("World")
## A GLB with one mesh per solid part. Model axes are Y up, X across, Z depth.
@export var model: PackedScene
@export var dimensions_m := Vector3(0.2, 0.2, 0.2)
@export_range(0.01, 100.0, 0.01, "or_greater") var mass_kg := 1.0
## Rotation relative to the player's horizontal facing when released.
@export var drop_rotation_degrees := Vector3.ZERO
## Extra contact depth per face along the resting normal, in metres.
@export_range(0.0, 0.03, 0.001) var contact_padding_m := 0.0

@export var application: ToolProfile

@export_group("Grip")
@export var sprite: Texture2D
@export var grip_type: StringName = &"hold_1"
## Pixel in the original, unmirrored image which sits inside the fist.
@export var anchor_px := Vector2.ZERO
@export_range(0.01, 4.0, 0.01) var sprite_scale := 1.0
@export_range(1, 2) var hands_required := 1
