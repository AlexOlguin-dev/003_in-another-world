extends TextureRect

## Vertical resolution. The width follows the window's aspect ratio.
@export_range(90, 2160, 1) var internal_height: int = 360
@export var pixelated: bool = true

@onready var world: SubViewport = $World


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = world.get_texture()
	get_viewport().size_changed.connect(_resize_world)
	_resize_world()


func _resize_world() -> void:
	var pixels := get_window().size
	if pixels.x <= 0 or pixels.y <= 0:
		return
	if pixelated:
		var width := roundi(float(pixels.x) * internal_height / pixels.y)
		pixels = Vector2i(maxi(width, 2), internal_height)
	world.size = pixels


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pixelation"):
		pixelated = not pixelated
		_resize_world()
		return
	# A viewport presented as a texture needs its input forwarded explicitly.
	world.push_input(event, true)
