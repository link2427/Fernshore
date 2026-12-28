class_name Keycap extends Control
## A key drawn like a key. `done` fills it up while an action is going on.

var key := ""
var done := 1.0

static func make(k: String, high := 26.0) -> Keycap:
	var c := Keycap.new()
	c.key = k
	c.custom_minimum_size = Vector2(maxf(high, high * (0.55 + 0.33 * k.length())), high)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func fill(k: float) -> void:
	if absf(k - done) < 0.01: return
	done = k
	queue_redraw()

func _draw() -> void:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(5)
	s.bg_color = Color(0.55, 0.52, 0.45)
	draw_style_box(s, Rect2(0, 2, size.x, size.y - 2))
	s.bg_color = Color(0.96, 0.93, 0.85)
	draw_style_box(s, Rect2(0, 0, size.x, size.y - 3))
	if done < 1.0:
		s.bg_color = Color(0.95, 0.66, 0.26)
		draw_style_box(s, Rect2(0, (size.y - 3) * (1.0 - done), size.x, (size.y - 3) * done))
	var f := ThemeDB.fallback_font
	var n := int(size.y * 0.56)
	draw_string(f, Vector2(0, (size.y - 3) * 0.5 + n * 0.36), key, HORIZONTAL_ALIGNMENT_CENTER, size.x, n, Color(0.12, 0.13, 0.12))
