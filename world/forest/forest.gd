extends Node3D

const Terrain = preload("res://world/forest/terrain.gd")


func _ready() -> void:
	for sector in $Sectors.get_children():
		for tree in sector.get_children():
			var point := Vector2(tree.position.x, tree.position.z)
			tree.position = Terrain.ground_point(point)
	$Sign.position = Terrain.ground_point(Vector2(2.2, -7.2))
