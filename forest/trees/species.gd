extends Resource

## Units are metres and kg/m³. Material properties are provisional, not measured test data.
@export var common_name: String
@export var height_range_m: Vector2
@export var diameter_range_m: Vector2
@export var density_kg_m3: float
@export_range(0, 1, 0.01) var hardness := 0.5
@export_range(0, 1, 0.01) var moisture := 0.35
@export_range(0, 1, 0.01) var elasticity := 0.5

@export_group("Stem")
@export_range(5, 16) var sides := 9
@export var bark: Color
@export var markings: Color
@export var pale_bark := false
@export var root_flare := 1.6
@export var lean := 0.025

@export_group("Crown")
@export var branches: Array[PackedScene]
@export var leader: PackedScene
## Lowest branch joint, independent of tree size. Leaves can hang below it.
@export var first_branch_m := 1.95
## Sections from the base, as fractions of the tree's total height.
@export var socket_levels: PackedFloat32Array
@export var arms_per_level := 3
@export var reach := Vector2(0.25, 0.15)
@export var crown_start := 0.75
@export var crown_width := 1.0
