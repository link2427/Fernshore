class_name Icon extends Control
## A small drawn picture of an item

var item := "":
	set(v):
		if v != item: queue_redraw()
		item = v

static func make(what: String, size: float) -> Icon:
	var i := Icon.new()
	i.item = what
	i.custom_minimum_size = Vector2(size, size)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

func line(a: Vector2, b: Vector2, c: Color, w: float) -> void:
	draw_line(a, b, c, w, true)
	draw_circle(a, w * 0.5, c, true, -1.0, true)
	draw_circle(b, w * 0.5, c, true, -1.0, true)

func shape(points: Array, c: Color, edge := Color(0, 0, 0, 0.35)) -> void:
	var p := PackedVector2Array(points)
	draw_colored_polygon(p, c)
	p.append(p[0])
	draw_polyline(p, edge, 1.5, true)

func _draw() -> void:      # everything is drawn in a square of 48
	var s := minf(size.x, size.y) / 48.0
	draw_set_transform((size - Vector2(48, 48) * s) * 0.5, 0.0, Vector2(s, s))
	var wood := Color(0.52, 0.35, 0.20)
	var pale := Color(0.72, 0.53, 0.33)
	var steel := Color(0.66, 0.68, 0.70)
	var string := Color(0.78, 0.68, 0.45)
	match item:
		"stick":
			line(Vector2(9, 39), Vector2(39, 9), wood, 5.0)
			line(Vector2(24, 24), Vector2(24, 12), wood, 3.5)
			line(Vector2(10, 37), Vector2(37, 10), pale, 1.4)
		"wood":
			for p: Vector2 in [Vector2(15, 32), Vector2(33, 32), Vector2(24, 17)]:
				draw_circle(p, 9.5, Color(0.36, 0.23, 0.13), true, -1.0, true)
				draw_circle(p, 7.2, pale, true, -1.0, true)
				draw_arc(p, 4.4, 0, TAU, 24, wood, 1.3, true)
				draw_circle(p, 1.6, wood, true, -1.0, true)
		"stone":
			shape([Vector2(7, 33), Vector2(12, 17), Vector2(25, 10), Vector2(38, 17), Vector2(42, 32), Vector2(32, 39), Vector2(14, 40)], Color(0.50, 0.51, 0.52))
			shape([Vector2(12, 17), Vector2(25, 10), Vector2(38, 17), Vector2(27, 23)], Color(0.68, 0.69, 0.69), Color(0, 0, 0, 0.1))
		"fibre":
			for i in 7:
				var x := (i - 3) * 1.0
				draw_polyline(PackedVector2Array([Vector2(24 + x * 1.6, 41), Vector2(24 + x * 1.2, 28), Vector2(24 + x * 3.4, 16), Vector2(24 + x * 6.0, 8 + absf(x) * 2.0)]), Color(0.52, 0.66, 0.30).lerp(Color(0.80, 0.78, 0.45), i / 6.0), 2.6, true)
			line(Vector2(18, 30), Vector2(30, 30), string, 4.0)
		"berries":
			draw_polyline(PackedVector2Array([Vector2(16, 26), Vector2(24, 8), Vector2(32, 25)]), Color(0.36, 0.48, 0.22), 2.5, true)
			shape([Vector2(24, 9), Vector2(36, 5), Vector2(41, 12), Vector2(32, 16)], Color(0.42, 0.60, 0.26))
			for p: Vector2 in [Vector2(15, 30), Vector2(33, 29), Vector2(24, 35)]:
				draw_circle(p, 8.6, Color(0.42, 0.07, 0.14), true, -1.0, true)
				draw_circle(p, 7.4, Color(0.76, 0.16, 0.24), true, -1.0, true)
				draw_circle(p - Vector2(2.6, 2.8), 2.1, Color(1, 0.78, 0.78, 0.85), true, -1.0, true)
		"raw_meat", "cooked_meat":
			var c := Color(0.76, 0.25, 0.25) if item == "raw_meat" else Color(0.50, 0.27, 0.13)
			line(Vector2(30, 31), Vector2(40, 41), Color(0.93, 0.89, 0.78), 5.0)
			draw_circle(Vector2(42, 38), 3.4, Color(0.93, 0.89, 0.78), true, -1.0, true)
			draw_circle(Vector2(37, 43), 3.4, Color(0.93, 0.89, 0.78), true, -1.0, true)
			shape([Vector2(8, 14), Vector2(18, 6), Vector2(31, 10), Vector2(37, 22), Vector2(34, 33), Vector2(23, 35), Vector2(11, 28)], c)
			if item == "raw_meat":
				draw_polyline(PackedVector2Array([Vector2(13, 16), Vector2(21, 13), Vector2(29, 19), Vector2(30, 27)]), Color(0.97, 0.76, 0.70), 2.4, true)
			else:
				for i in 3: line(Vector2(13 + i * 7, 24 - i * 2), Vector2(20 + i * 5, 13 + i * 3), Color(0.27, 0.13, 0.06), 2.4)
		"axe":
			line(Vector2(12, 41), Vector2(32, 9), wood, 4.6)
			shape([Vector2(25, 13), Vector2(33, 18), Vector2(42, 27), Vector2(45, 13), Vector2(37, 4), Vector2(30, 6)], steel)
			line(Vector2(26, 13), Vector2(33, 17), string, 3.0)
		"spear":
			line(Vector2(8, 41), Vector2(33, 15), wood, 3.8)
			shape([Vector2(29, 14), Vector2(43, 5), Vector2(35, 19)], steel)
			line(Vector2(28, 16), Vector2(33, 20), string, 3.0)
		"torch":
			line(Vector2(15, 42), Vector2(26, 22), wood, 4.6)
			shape([Vector2(20, 21), Vector2(23, 11), Vector2(29, 3), Vector2(31, 10), Vector2(37, 15), Vector2(34, 24), Vector2(27, 27)], Color(0.95, 0.52, 0.14), Color(0, 0, 0, 0))
			shape([Vector2(25, 21), Vector2(28, 12), Vector2(32, 18), Vector2(30, 24)], Color(1.0, 0.87, 0.42), Color(0, 0, 0, 0))
		"campfire":
			line(Vector2(9, 40), Vector2(39, 33), wood, 5.0)
			line(Vector2(9, 33), Vector2(39, 40), wood, 5.0)
			shape([Vector2(13, 28), Vector2(17, 16), Vector2(24, 4), Vector2(28, 13), Vector2(35, 19), Vector2(34, 30), Vector2(24, 34)], Color(0.95, 0.48, 0.13), Color(0, 0, 0, 0))
			shape([Vector2(19, 28), Vector2(24, 15), Vector2(30, 25), Vector2(25, 32)], Color(1.0, 0.85, 0.40), Color(0, 0, 0, 0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
