extends StaticBody3D

# Painted trail boards face the player coming from the courtyard.
func _ready() -> void:
	var timber := Color("65402b")
	_board(Vector3(0, 1.25, 0), Vector3(0.21, 2.55, 0.19), timber)
	_board(Vector3(0, 0.23, 0), Vector3(0.35, 0.49, 0.35), Color("807165"))
	_board(Vector3(0, 2.53, 0), Vector3(0.29, 0.13, 0.29), Color("daa64e"))
	var captions := ["A   ABEDULES", "B   PINOS", "C   ROBLES"]
	var paints := [Color("8b511c"), Color("135449"), Color("773431")]
	for i in 3:
		var center := Vector3(0, 2.08 - i * 0.53, 0.15)
		var high := center + Vector3.BACK * 0.065
		_board(center, Vector3(2.51, 0.515, 0.102), timber)
		_board(high, Vector3(2.39, 0.411, 0.046), paints[i])
		var label := Label3D.new()
		label.text = captions[i]
		label.position = high + Vector3(0.18, 0, 0.026)
		label.font_size = 48
		label.pixel_size = 0.0055
		label.modulate = Color("fff3bc")
		label.outline_size = 0
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(label)
		var arrow := high + Vector3(-0.93, 0, 0.028)
		var angle := (1 - i) * PI / 2.0
		for s in [-1, 1]:
			var centerline := Vector3(s * 0.062, 0.035, 0).rotated(Vector3.BACK, angle)
			_board(arrow + centerline, Vector3(0.18, 0.047, 0.024), Color("ffd469"), angle - s * PI / 4)
		_board(arrow + Vector3.DOWN.rotated(Vector3.BACK, angle) * 0.025,
				Vector3(0.05, 0.23, 0.024), Color("ffd469"), angle)
	var block := BoxShape3D.new()
	block.size = Vector3(2.5, 1.59, 0.33)
	$BoardCollider.shape = block
	$BoardCollider.position = Vector3(0, 1.55, 0.10)
	var post := CylinderShape3D.new()
	post.radius = 0.17
	post.height = 0.8
	$PostCollider.shape = post
	$PostCollider.position.y = 0.39


func _board(pos: Vector3, size: Vector3, color: Color, tilt := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	box.material = material
	var panel := MeshInstance3D.new()
	panel.mesh = box
	panel.position = pos
	panel.rotation.z = tilt
	add_child(panel)
