extends Control
# Round boost meter, Rocket League style.

var value := 100.0:
	set(amount):
		if not is_equal_approx(amount, value):
			value = amount
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	var radius := size.x / 2.0 - 9.0
	var start := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	draw_circle(middle, radius + 9.0, Color(0.012, 0.025, 0.055, 0.82))
	draw_arc(middle, radius, start, start + sweep, 64, Color(0.15, 0.22, 0.32), 10.0, true)
	if value > 0.0:
		draw_arc(middle, radius, start, start + sweep * value / 100.0, 64, Color(1.0, 0.62, 0.08), 10.0, true)
	var font := get_theme_default_font()
	draw_string(font, Vector2(0.0, middle.y + 14.0), str(int(value)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 42, Color.WHITE)
	draw_string(font, Vector2(0.0, middle.y + 42.0), tr("BOOST"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(0.45, 0.83, 1.0))
