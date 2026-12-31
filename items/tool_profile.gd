extends Resource

## Shared application parameters. Distances use metres and speeds use m/s.
@export var operation: StringName = &"cut"
@export var reach_m := 2.65
@export var stroke_m := 0.72
@export var vertical_m := 0.46
## Lift at full extension of the backswing. Contact stays on the aimed plane.
@export_range(0.0, 0.25, 0.005) var arc_lift_m := 0.0
## Scales the working plane, not the contact tolerances or the tool's reach.
@export_range(0.6, 1.8, 0.05) var swing_scale := 1.0
## Centre of the working edge in the unmirrored sprite.
@export var edge_px := Vector2.ZERO
@export var rest_angle := 0.34

@export_group("Recovery")
## Minimum interval after a successful stroke at the reference mass and balance.
@export_range(0.0, 3.0, 0.05) var recovery_s := 1.0
@export_range(0.2, 2.0, 0.05) var balance_factor := 1.0

@export_group("Impact")
## Inward speed and backswing required for a single, fixed bite.
@export_range(0.1, 8.0, 0.05) var minimum_speed := 1.35
@export_range(0.02, 0.50, 0.01) var minimum_draw_m := 0.12
@export var bite_m := 0.034
@export var edge_span_m := 0.154
