class_name BodyFigure extends Control
## Front and rear atlas. Hit testing uses the same contours as the artwork,
## including an individual's musculature, fat and anatomical left / right.

signal picked(part: String)
const WELL := Color("9bb297")
const BONE := Color("f7e6bd")
const SHADE := Color("13322c")
const HAIR := Color("493a2d")
const SLOTS := {
	"head": ["head"], "chest": ["body", "back", "cloak"], "belly": ["body", "belt"],
	"left_arm": ["body", "hands"], "right_arm": ["body", "hands"],
	"left_leg": ["legs", "feet"], "right_leg": ["legs", "feet"],
}
const MID := {"head": Vector2(0, 29), "chest": Vector2(0, 85), "belly": Vector2(0, 143), "arm": Vector2(51, 118), "leg": Vector2(21, 242)}
const ARM := [Vector2(32, 60), Vector2(43, 57), Vector2(54, 66), Vector2(54, 82), Vector2(58, 99), Vector2(57, 115), Vector2(65, 130), Vector2(66, 150), Vector2(69, 165), Vector2(75, 177), Vector2(73, 193), Vector2(66, 197), Vector2(63, 181), Vector2(58, 185), Vector2(60, 171), Vector2(57, 154), Vector2(47, 136), Vector2(46, 119), Vector2(39, 104), Vector2(36, 83)]
const LEG := [Vector2(2, 166), Vector2(30, 148), Vector2(39, 176), Vector2(37, 201), Vector2(29, 232), Vector2(34, 249), Vector2(33, 273), Vector2(29, 300), Vector2(31, 314), Vector2(41, 325), Vector2(39, 331), Vector2(17, 331), Vector2(15, 320), Vector2(17, 293), Vector2(11, 265), Vector2(13, 232), Vector2(6, 210)]
var part := ""
var over := ""
var state := {}
var shapes := {}
var gear := false
var rear := false
var muscle := 28.0
var fat := 9.0
var look := {}
var worn := {}
var has_beard := false
var _extent := Vector2.ZERO

func _init() -> void:
	custom_minimum_size = Vector2(278, 342)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = FOCUS_ALL
	mouse_exited.connect(func() -> void: _hover(""))
	focus_exited.connect(func() -> void: _hover(""))
	focus_entered.connect(func() -> void:
		if over == "": _hover(part if part != "" else "head"))
	_build()

static func _round(p: PackedVector2Array) -> PackedVector2Array:
	for pass_no in 2:
		var edges := PackedVector2Array()
		for i in p.size():
			edges.append(p[i - 1].lerp(p[i], 0.20))
			edges.append(p[i - 1].lerp(p[i], 0.80))
		p = edges
	return p

func _side(k: String) -> float:
	if k in ["head", "chest", "belly"]: return 0.0
	return 1.0 if k.begins_with("left") != rear else -1.0

func _build() -> void:
	shapes.clear()
	var build := clampf((muscle - 28.0) * 0.42, -4.0, 8.0)
	var waist := 27.0 + clampf((fat - 9.0) * 0.53, -3.0, 16.0)
	var shoulder := 37.0 + build
	_extent = Vector2(shoulder, waist)
	for k: String in ["left_arm", "right_arm", "left_leg", "right_leg"]:
		var shape := PackedVector2Array()
		var arm := k.ends_with("arm")
		for point: Vector2 in ARM if arm else LEG:
			var side := _side(k)
			var widen := build * 0.42 if arm else (waist - 27.0) * 0.3
			var center := 43.0 + 0.18 * (point.y - 60.0) if arm else 22.0
			var widen_at := smoothstep(169.0, 80.0, point.y) if arm else smoothstep(297.0, 180.0, point.y)
			var x := point.x + ((build if arm else build * 0.2) + signf(point.x - center) * widen) * widen_at
			shape.append(Vector2(x * side, point.y))
		shapes[k] = _round(shape)
	shapes.belly = _round([Vector2(-waist, 108), Vector2(waist, 108), Vector2(waist - 1, 125), Vector2(waist + 5, 149), Vector2(34, 160), Vector2(5, 179), Vector2(-5, 179), Vector2(-34, 160), Vector2(-waist - 5, 149), Vector2(-waist + 1, 125)])
	shapes.chest = _round([Vector2(-9, 39), Vector2(9, 39), Vector2(11, 51), Vector2(shoulder + 5, 59), Vector2(shoulder - 2, 83), Vector2(waist, 111), Vector2(0, 119), Vector2(-waist, 111), Vector2(-shoulder + 2, 83), Vector2(-shoulder - 5, 59), Vector2(-11, 51)])
	shapes.head = _round([Vector2(-14, 10), Vector2(-7, 5), Vector2(6, 5), Vector2(16, 11), Vector2(17, 25), Vector2(19, 25), Vector2(17, 33), Vector2(14, 33), Vector2(12, 42), Vector2(4, 48), Vector2(-4, 48), Vector2(-12, 42), Vector2(-14, 33), Vector2(-17, 33), Vector2(-19, 25), Vector2(-17, 25)])

func show_state(s: Dictionary, chosen: String, actor: Actor = null, clothes := false) -> void:
	state = s
	part = chosen
	gear = clothes
	if actor:
		look = actor.traits.get("body_look", {})
		has_beard = actor.looks().get("beard", false)
		worn = actor.traits.get("clothes", {})
		if actor.body and (muscle != actor.body.muscle or fat != actor.body.fat):
			muscle = actor.body.muscle
			fat = actor.body.fat
			_build()
	queue_redraw()

func turn() -> void:
	rear = not rear
	_build()
	queue_redraw()

func middle(k: String) -> Vector2:
	var pt: Vector2 = MID[k.get_slice("_", 1) if "_" in k else k]
	return Vector2(size.x * 0.5 + pt.x * _side(k), pt.y)

func _tag(k: String) -> Rect2:
	var x := _side(k)
	if is_zero_approx(x): x = -1.0 if k == "chest" else 1.0
	return Rect2(Vector2(2.0 if x < 0 else size.x - 65.0, middle(k).y - 11.0), Vector2(63, 22))

func at(pt: Vector2) -> String:
	for k: String in Medical.PARTS:
		if _tag(k).has_point(pt) or Geometry2D.is_point_in_polygon(pt - Vector2(size.x * 0.5, 0), shapes[k]): return k
	return ""

func _hover(k: String) -> void:
	if k == over: return
	over = k
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if k != "" else Control.CURSOR_ARROW
	tooltip_text = Medical.PART_NAMES.get(k, "").capitalize()
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion: _hover(at(e.position))
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var k := at(e.position)
		UI.sound("click")
		picked.emit("" if k == part else k)
		accept_event()
	elif e is InputEventKey and e.pressed:
		if e.is_action("ui_accept"):
			UI.sound("click")
			picked.emit("" if over == part else over)
		elif e.is_action("ui_up") or e.is_action("ui_down"):
			var index := Medical.PARTS.find(over) + (-1 if e.is_action("ui_up") else 1)
			_hover(Medical.PARTS[posmod(index, Medical.PARTS.size())])
		else: return
		accept_event()

func color_of(k: String) -> Color:
	if gear:
		for slot: String in SLOTS[k]:
			if worn.has(slot): return UI.COLD
		return WELL.darkened(0.25)
	var s: Dictionary = state.get(k, {})
	var n: float = s.get("bad", 0.0)
	if n <= 0.0: return WELL.lerp(Color("bf956c"), look.get("tan", 0.0))
	if s.get("bleed", false) or s.get("germs", 0.0) > 0.45: return UI.BAD
	return UI.WARN.lerp(UI.BAD, minf(n, 1.0))

func _draw() -> void:
	var center := Vector2(size.x * 0.5, 0)
	draw_set_transform(center)
	for r: float in [76.0, 84.0, 127.0]:
		draw_arc(Vector2(0, 156), r, 0.0, TAU, 100, Color(UI.INK, 0.045), 1.0, true)
	for i in 33:
		var length := 6 if i % 5 == 0 else 3
		for side: int in [-1, 1]:
			draw_line(Vector2(side * 85, i * 10 + 8), Vector2(side * (85 + length), i * 10 + 8), Color(BONE, 0.15))
	for k: String in shapes:
		var c := color_of(k)
		if k == over or k == part: c = c.lightened(0.18)
		var shape: PackedVector2Array = shapes[k]
		var colors := PackedColorArray()
		for v: Vector2 in shape:
			var delta := v.x - middle(k).x + center.x
			colors.append(c.darkened(clampf(0.18 + delta * 0.009, 0, 0.38)))
		draw_polygon(shape, colors)
		var line := shape.duplicate()
		line.append(line[0])
		draw_polyline(line, UI.INK if k == part else BONE if k == over else SHADE, 2.0 if k == part else 1.15, true)
	_anatomy()
	draw_set_transform(Vector2.ZERO)
	for k: String in Medical.PARTS:
		_label(k)
		_mark(k)

func _anatomy() -> void:
	var bone := Color(BONE, 0.57 if not gear else 0.18)
	var ink := Color(SHADE, 0.55)
	for sign_x: float in [-1.0, 1.0]:
		for pair: Array in [[Vector2(_extent.x + 6, 71), Vector2(52, 117)], [Vector2(52, 117), Vector2(65, 166)], [Vector2(19, 171), Vector2(21, 235)], [Vector2(21, 235), Vector2(23, 309)]]:
			var start: Vector2 = pair[0] * Vector2(sign_x, 1)
			var end: Vector2 = pair[1] * Vector2(sign_x, 1)
			draw_line(start, end, bone, 3.2, true)
			draw_circle(start, 4.0, bone, false, 1.8, true)
			draw_circle(end, 3.2, bone, true, -1, true)
		for n in 6:
			var y := 71.0 + n * 6.7
			var w := sign_x * (24.0 + 5.0 * sin(n * 0.65))
			var rib := Curve2D.new()
			rib.add_point(Vector2(sign_x * 2, y), Vector2.ZERO, Vector2(w, -7 if not rear else 2))
			rib.add_point(Vector2(w * 0.86, y + 8), Vector2(w * 0.35, -6))
			draw_polyline(rib.get_baked_points(), bone, 1.8, true)
		draw_polyline([Vector2(sign_x * 2, 63), Vector2(sign_x * 12, 65), Vector2(sign_x * (_extent.x - 4), 62)], bone, 2.3, true)
		draw_polyline([Vector2(sign_x * 5, 153), Vector2(sign_x * 21, 145), Vector2(sign_x * 27, 153), Vector2(sign_x * 11, 166), Vector2(0, 166)], bone, 2.5, true)
		if not rear:
			draw_line(Vector2(sign_x * 5, 26), Vector2(sign_x * 11, 25), ink, 2.2, true)
			draw_line(Vector2(sign_x * 5, 132), Vector2(sign_x * 13, 130), ink, 1.0, true)
	if rear:
		for i in 21: draw_circle(Vector2(0, 54 + 5 * i), 2.4, bone)
	else:
		draw_line(Vector2(0, 67), Vector2(0, 102), bone, 3.2, true)
		draw_circle(Vector2(0, 137), 1.5, ink)
		draw_line(Vector2(-5, 39), Vector2(5, 39), ink, 1.6, true)
		var beard: int = look.get("beard", 0) if has_beard else 0
		if beard > 0: draw_colored_polygon(_round([Vector2(-14, 31), Vector2(-6, 41), Vector2(6, 41), Vector2(14, 31), Vector2(10, 47), Vector2(0, 47 + beard * 5), Vector2(-10, 47)]), HAIR)
	var hair: int = look.get("hair", 0)
	var length := 15.0 + hair * 7.0 + (18.0 if rear else 0.0)
	draw_colored_polygon(_round([Vector2(-17, length), Vector2(-18, 8), Vector2(-8, 3), Vector2(7, 3), Vector2(18, 9), Vector2(17, length), Vector2(10, length if rear else 14), Vector2(-12, length if rear else 19)]), HAIR)
	if gear and worn.has("head"): draw_arc(Vector2(0, 21), 18, PI, TAU, 28, UI.COLD, 5.0, true)

func _label(k: String) -> void:
	var rect := _tag(k)
	var m := middle(k)
	var lit := k == part or k == over
	var c := UI.INK if lit else color_of(k) if state.has(k) or gear else UI.QUIET
	var right := rect.position.x > size.x * 0.5
	var point := rect.get_center() + Vector2(-31 if right else 31, 0)
	draw_line(m, point, Color(c, 0.82 if lit else 0.34), 1.0, true)
	draw_circle(m, 3.2, SHADE, true, -1, true)
	draw_circle(m, 2.0, c, true, -1, true)
	if lit: draw_rect(rect, UI.MOSS)
	draw_string(UILook.font(600), rect.position + Vector2(0, 15), Medical.PART_NAMES[k].capitalize(), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, c)

func _mark(k: String) -> void:
	var s: Dictionary = state.get(k, {})
	var m := middle(k)
	if s.get("scar", false):
		for n in 3: draw_line(m + Vector2(-7 + n * 3, 8), m + Vector2(-1 + n * 3, 14), SHADE, 1.5, true)
	if s.get("splint", false):
		for dx: int in [-5, 5]: draw_line(m + Vector2(dx, -21), m + Vector2(dx, 21), UI.FIRE, 3.5, true)
	if s.get("dress", false):
		for dy: int in [-5, 0, 5]: draw_line(m + Vector2(-10, dy + 2), m + Vector2(10, dy - 2), BONE, 4.0, true)
	if s.get("germs", 0.0) >= Medical.STAGE_AT[0]: draw_arc(m, 12.0, 0.0, TAU, 30, UI.WARN, 2.0, true)
	if s.get("bleed", false):
		var drop := m + Vector2(5, 5)
		draw_circle(drop, 5.5, UI.BAD.darkened(0.42), true, -1, true)
		draw_colored_polygon([drop + Vector2(-5, -2), drop + Vector2(0, -11), drop + Vector2(5, -2)], UI.BAD.darkened(0.42))
		draw_circle(drop + Vector2(-1.5, 1.5), 1.5, UI.BAD)
