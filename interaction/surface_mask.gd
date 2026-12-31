extends RefCounted

## Local (circumference, height) coverage and penetration. Only the first
## removal of material allocates a mask. Storage never depends on stroke count.
const SAMPLES_PER_M := 224

var pixels: Image
var texture: ImageTexture
var _scale_y: float


func _init(circumference: float, height: float) -> void:
	var width := clampi(ceili(circumference * SAMPLES_PER_M), 96, 512)
	var rows := clampi(ceili(height * SAMPLES_PER_M), 128, 2048)
	pixels = Image.create(width, rows, false, Image.FORMAT_RG8)
	_scale_y = rows / height
	texture = ImageTexture.create_from_image(pixels)


## Stamp a tapered edge in the local tangent plane. A seam at zero azimuth
## wraps to the neighbouring column. Combining two stamps can only add depth.
func imprint(azimuth: float, y: float, angle: float, radius: float,
		half_length: float, half_width: float, depth: float, bite: float) -> void:
	var width := pixels.get_width()
	var scale_x := width / (TAU * radius)
	var cx := azimuth / TAU * width
	var cy := y * _scale_y
	var extent := maxf(1.0, half_length * scale_x)
	var rise := sin(angle) * minf(0.18, half_length) * _scale_y
	for col in range(floori(cx - extent), ceili(cx + extent) + 1):
		var u := (col + 0.5 - cx) / extent
		if absf(u) > 1.0:
			continue
		var x := posmod(col, width)
		var taper := 1.0 - u * u * 0.94
		var center := cy + u * rise
		var spread := maxf(0.75, half_width * _scale_y * taper)
		var bottom := maxi(0, floori(center - spread))
		var top := mini(pixels.get_height(), ceili(center + spread))
		for row in range(bottom, top):
			var bevel := 1.0 - absf(row + 0.5 - center) / spread
			if bevel <= 0.0:
				continue
			var old := pixels.get_pixel(x, row)
			var coverage := maxf(old.r, bevel)
			var local_depth := maxf(old.g + bite * bevel, depth * bevel * taper)
			pixels.set_pixel(x, row, Color(coverage, clampf(local_depth, 0, 1), 0, 1))
	texture.update(pixels)
