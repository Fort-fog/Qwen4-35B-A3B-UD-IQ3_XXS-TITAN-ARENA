extends Control
## Прицел: четыре штриха и точка в центре.

func _draw() -> void:
	var c := get_viewport_rect().size * 0.5
	var col := Color(0.3, 0.95, 1.0, 0.9)
	var ln := 11.0
	var gap := 6.0
	var back := Color(0, 0, 0, 0.85)
	for o: Vector2 in [Vector2(gap, 0), Vector2(-gap, 0), Vector2(0, gap), Vector2(0, -gap)]:
		var d := Vector2(signf(o.x), signf(o.y))
		draw_line(c + o, c + o + d * ln, back, 5.0)
	draw_line(c + Vector2(gap, 0), c + Vector2(gap + ln, 0), col, 2.0)
	draw_line(c + Vector2(-gap, 0), c + Vector2(-gap - ln, 0), col, 2.0)
	draw_line(c + Vector2(0, gap), c + Vector2(0, gap + ln), col, 2.0)
	draw_line(c + Vector2(0, -gap), c + Vector2(0, -gap - ln), col, 2.0)
	draw_circle(c, 2.6, back)
	draw_circle(c, 1.6, col)
