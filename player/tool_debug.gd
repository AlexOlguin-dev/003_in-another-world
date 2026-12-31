extends Control

## The trace is collected only while the diagnostic overlay is enabled.
const Hit = preload("res://interaction/tool_hit.gd")
const OUTCOMES := ["Débil", "Rebote", "Corte", "Potente"]
const GOLD := Color("ffd986")
const INK := Color("161923e8")
const PAPER := Color("fff6e0")
const TRACE := Color("67e1cc")

@onready var controller = $"../../../Application"
@onready var camera: Camera3D = $"../../Camera3D"

var path := PackedVector3Array()
var _motion


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_physics_process(false)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		visible = not visible
		set_physics_process(visible)
		path.clear()
		queue_redraw()


func _physics_process(_delta: float) -> void:
	if controller.active():
		if _motion != controller.motion:
			path.clear()
			_motion = controller.motion
		var tip: Vector3 = controller.motion.point
		if path.is_empty() or path[-1].distance_squared_to(tip) > 0.000005:
			path.append(tip)
			if path.size() > 54:
				path.remove_at(0)
	else:
		_motion = null
	queue_redraw()


func _draw() -> void:
	var factor := maxf(1.0, get_viewport_rect().size.y / 360.0)
	var hit: Hit = controller.last_hit
	var rows := PackedStringArray()
	if controller.active():
		var status := "Listo" if controller.sweep.armed else "Retirar filo"
		if not controller.tool.ready_to_strike():
			status = "Recuperando"
		rows.append("F3   ·   %s" % status)
		_trace()
	else:
		rows.append("F3   ·   Exploración")
	if hit != null:
		var region: Dictionary = controller.last_result
		rows.append("%s    %.2f m/s    %.0f cm" % [OUTCOMES[hit.result], hit.speed_m_s, hit.travel_m * 100])
		rows.append("Dirección  %+.2f  %+.2f  %+.2f" % [hit.direction.x, hit.direction.y, hit.direction.z])
		rows.append("Incidencia %.0f°    Filo %d%%" % [rad_to_deg(acos(hit.incidence)), hit.alignment * 100])
		if region.has("cut_m"):
			rows.append("Corte %.3f m    Ángulo %+.0f°" % [region.cut_m, rad_to_deg(region.angle)])
			rows.append("Prof. %.1f cm    Soporte %d%%" % [region.depth_m * 100, region.support * 100])
		if controller.active() and not camera.is_position_behind(hit.position):
			var point := camera.unproject_position(hit.position)
			draw_circle(point, 3.0 * factor, GOLD)
			draw_line(point, camera.unproject_position(hit.position + hit.direction * 0.16), GOLD, factor)
	draw_set_transform(Vector2(9, 9) * factor, 0, Vector2.ONE * factor)
	var font := ThemeDB.fallback_font
	var width := 0.0
	for line in rows:
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	draw_rect(Rect2(0, 0, width + 19, rows.size() * 16 + 12), INK)
	draw_rect(Rect2(0, 0, 2, rows.size() * 16 + 12), GOLD)
	for i in rows.size():
		draw_string(font, Vector2(10, 17 + 16 * i), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GOLD if i == 0 else PAPER)


func _trace() -> void:
	var trail := PackedVector2Array()
	for sample in path:
		if not camera.is_position_behind(sample):
			trail.append(camera.unproject_position(sample))
	if trail.size() > 1:
		draw_polyline(trail, INK, 3.0)
		draw_polyline(trail, TRACE, 1.0)
	if not trail.is_empty():
		draw_circle(trail[-1], 2.5, TRACE)
	var origin := camera.unproject_position(controller.motion.origin)
	draw_arc(origin, 5.0, 0.0, TAU, 16, GOLD, 1.0)
