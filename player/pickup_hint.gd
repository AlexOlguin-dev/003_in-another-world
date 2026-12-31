extends PanelContainer

const Outline = preload("res://player/interaction_outline.gd")

var _focused: Carryable
var _previous: Dictionary[MeshInstance3D, Material] = {}
var _outline := Outline.make()


func _exit_tree() -> void:
	_focus(null)


func _focus(item: Carryable) -> void:
	for mesh in _previous:
		if is_instance_valid(mesh):
			mesh.material_overlay = _previous[mesh]
	_previous.clear()
	_focused = item
	if item != null:
		for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
			_previous[mesh] = mesh.material_overlay
			mesh.material_overlay = _outline


func display(item: Carryable, can_left: bool, can_right: bool) -> void:
	if not (can_left or can_right):
		item = null
	if item != _focused:
		_focus(item)
	visible = item != null
	if not visible:
		return

	if $Row/Left.visible != can_left or $Row/Right.visible != can_right:
		$Row/Left.visible = can_left
		$Row/Or.visible = can_left and can_right
		$Row/Right.visible = can_right
		reset_size()

	var screen := get_viewport().get_visible_rect().size
	var ratio := maxf(1.0, screen.y / 360.0)
	scale = Vector2.ONE * ratio

	# Stay above the projected item, leaving its original silhouette readable.
	var camera := get_viewport().get_camera_3d()
	var bounds := AABB(-item.placement_box.size * 0.5, item.placement_box.size)
	var top := screen.y
	var bottom := 0.0
	for i in 8:
		var corner := item.to_global(bounds.get_endpoint(i))
		var projected_y := camera.unproject_position(corner).y
		top = minf(top, projected_y)
		bottom = maxf(bottom, projected_y)
	var anchor_x := camera.unproject_position(item.global_position).x
	var extent := size * ratio
	var x := clampf(anchor_x - extent.x * 0.5, 0.0, screen.x - extent.x)
	var above := top - extent.y - 9.0 * ratio
	var below := bottom + 9.0 * ratio
	var y := above if above >= 4.0 else below
	position = Vector2(x, clampf(y, 4.0, screen.y - extent.y - 4.0)).round()
