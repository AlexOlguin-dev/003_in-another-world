extends Control

const Outline = preload("res://player/interaction_outline.gd")
const GOLD := Color("ffda48")
const ACTIVE := Color("ffa32d")
const PAPER := Color("fff5dd")
const PLATE := Color("211811ed")

var _ready_outline := Outline.make(GOLD)
var _active_outline := Outline.make(ACTIVE, 1.5)
var _mesh: MeshInstance3D
var _original: Material
var _paired := false
var _left := false
var _right := false
var _button := MOUSE_BUTTON_NONE
var _mark: Vector3


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_viewport().size_changed.connect(queue_redraw)
	hide()


func _exit_tree() -> void:
	clear()


func clear() -> void:
	if is_instance_valid(_mesh):
		_mesh.material_overlay = _original
	_mesh = null
	_button = MOUSE_BUTTON_NONE
	hide()


func display(target: Node3D, point: Vector3, left: bool, right: bool, button: MouseButton, paired: bool) -> void:
	if not is_instance_valid(target) or not (left or right):
		clear()
		return
	var mesh := target as MeshInstance3D
	if target.has_method("application_mesh"):
		mesh = target.application_mesh()
	if _mesh != mesh:
		clear()
		_mesh = mesh
		if mesh != null:
			_original = mesh.material_overlay
	_button = button
	_paired = paired
	_left = left
	_right = right
	_mark = point
	var border := _ready_outline if button == MOUSE_BUTTON_NONE else _active_outline
	if mesh != null and mesh.material_overlay != border:
		mesh.material_overlay = border
	show()
	queue_redraw()


func _draw() -> void:
	var factor := maxf(1.0, size.y / 360.0)
	var canvas := size / factor
	if _button == MOUSE_BUTTON_NONE:
		var anchor := get_viewport().get_camera_3d().unproject_position(_mark) / factor
		var rows := 2 if _left and _right and not _paired else 1
		var h := 10 + rows * 17
		var center := Vector2(anchor.x, anchor.y - 21.0 - h * 0.5)
		_panel(center, Vector2(225, h), factor, GOLD)
		if _paired:
			_pair(9, 16, "Clic izq. o der.", "Usar ambas manos")
		else:
			if _left:
				_pair(9, 16, "Clic izquierdo", "Aplicar con la izquierda")
			if _right:
				_pair(9, 16 + (17 if _left else 0), "Clic derecho", "Aplicar con la derecha")
		return

	var button := "Clic izquierdo" if _button == MOUSE_BUTTON_LEFT else "Clic derecho"
	if _paired:
		button = "Clic izq. o der."
	_panel(Vector2(canvas.x * 0.5, canvas.y - 31.0), Vector2(374, 46), factor, ACTIVE)
	_pair(10, 17, "Mouse", "Manipular herramienta")
	_pair(190, 17, "Rueda", "Agacharse o levantarse")
	_pair(10, 35, "WASD o flechas", "Salir y moverse")
	_pair(190, 35, button + " o Esc", "Cancelar")


func _panel(center: Vector2, extent: Vector2, factor: float, accent: Color) -> void:
	var ratio := minf(factor, (size.x - 8.0) / extent.x)
	var start := (center * factor - extent * ratio * 0.5).round()
	start = start.clamp(Vector2.ONE * 3, size - extent * ratio - Vector2.ONE * 3)
	draw_set_transform(start, 0.0, Vector2.ONE * ratio)
	draw_rect(Rect2(Vector2.ZERO, extent), PLATE)
	draw_rect(Rect2(0, 0, extent.x, 2), accent)


func _pair(x: int, y: int, key: String, label: String) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, Vector2(x, y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	draw_string(font, Vector2(x + width + 6, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
