extends Control


func _draw() -> void:
	var pixel := maxf(1.0, roundf(size.y / 360.0))
	var center := (size * 0.5).round()
	var radius := Vector2.ONE * pixel
	# A dark rim keeps the ivory centre readable against sky and pale bark.
	draw_rect(Rect2(center - radius * 2, radius * 4), Color("180f0bbb"))
	draw_rect(Rect2(center - radius, radius * 2), Color("fff8e4f2"))
