class_name BodyFigure extends Control
## A drawn body whose parts take the colour of how they are. Click a part to look at it.

signal picked(part: String)
const LINE := Color("10181899")
const WELL := Color("6f8a6a")
const BOUND := Color("e9e2cc")
# Seen from the front, so the person's left is on your right. Outlines in a box of 200 by 340
const SHAPE := {
	"head": [Vector2(100, 34), Vector2(23, 29)],
	"chest": [Vector2(76, 72), Vector2(124, 72), Vector2(139, 82), Vector2(134, 132), Vector2(66, 132), Vector2(61, 82)],
	"belly": [Vector2(67, 135), Vector2(133, 135), Vector2(137, 178), Vector2(118, 190), Vector2(82, 190), Vector2(63, 178)],
	"left_arm": [Vector2(142, 84), Vector2(153, 94), Vector2(160, 140), Vector2(168, 180), Vector2(174, 196), Vector2(168, 210), Vector2(157, 207), Vector2(153, 190), Vector2(144, 146), Vector2(138, 118)],
	"left_leg": [Vector2(104, 192), Vector2(119, 192), Vector2(137, 182), Vector2(133, 250), Vector2(127, 310), Vector2(142, 324), Vector2(140, 334), Vector2(109, 334), Vector2(108, 256)],
}
const NECK := [Vector2(91, 60), Vector2(109, 60), Vector2(112, 71), Vector2(88, 71)]
var state := {}                # part -> {"bad": 0..1, "bleed": bool, "germs": 0..1, "dress": bool, "splint": bool, "scar": bool}
var part := ""
var over := ""
var shapes := {}

func _init() -> void:
	custom_minimum_size = Vector2(200, 340)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for k: String in SHAPE:
		if k == "head": continue
		shapes[k] = PackedVector2Array(SHAPE[k])
	for k: String in ["arm", "leg"]:
		shapes["right_" + k] = PackedVector2Array(SHAPE["left_" + k].map(func(p: Vector2) -> Vector2: return Vector2(200.0 - p.x, p.y)))
	for k: String in shapes: shapes[k] = soft(shapes[k])
	var round := PackedVector2Array()
	for i in 28: round.append(SHAPE.head[0] + Vector2(cos(i * TAU / 28.0), sin(i * TAU / 28.0)) * SHAPE.head[1])
	shapes["head"] = round
	mouse_exited.connect(func() -> void: _hover(""))

## Rounds the corners: a little smaller, then as big again
static func soft(p: PackedVector2Array) -> PackedVector2Array:
	var less := Geometry2D.offset_polygon(p, -5.5, Geometry2D.JOIN_ROUND)
	if less.is_empty(): return p
	return Geometry2D.offset_polygon(less[0], 5.5, Geometry2D.JOIN_ROUND)[0]

func show_state(s: Dictionary, chosen: String) -> void:
	state = s
	part = chosen
	queue_redraw()

func at(p: Vector2) -> String:
	for k: String in shapes:
		if Geometry2D.is_point_in_polygon(p, shapes[k]): return k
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
		picked.emit("" if k == part else k)
		accept_event()

func color_of(k: String) -> Color:
	var s: Dictionary = state.get(k, {})
	var n: float = s.get("bad", 0.0)
	if n <= 0.0: return WELL
	return WELL.lerp(UI.WARN, clampf(n * 3.0, 0.35, 1.0)) if n < 0.33 else UI.WARN.lerp(UI.BAD, clampf((n - 0.33) * 2.5, 0.0, 1.0))

func middle(k: String) -> Vector2:
	var c := Vector2.ZERO
	for p: Vector2 in shapes[k]: c += p
	return c / shapes[k].size()

func _draw() -> void:
	draw_colored_polygon(PackedVector2Array(NECK), WELL.darkened(0.18))
	for k: String in shapes:
		var c := color_of(k)
		if k == over: c = c.lightened(0.15)
		draw_colored_polygon(shapes[k], c)
		var line: PackedVector2Array = shapes[k].duplicate()
		line.append(line[0])
		draw_polyline(line, UI.INK if k == part else LINE, 2.5 if k == part else 1.5, true)
		var s: Dictionary = state.get(k, {})
		var m := middle(k)
		if s.get("dress", false):
			for d: float in [-6.0, 0.0, 6.0]: draw_line(m + Vector2(-9, d + 2), m + Vector2(9, d - 2), BOUND, 4.5, true)
		if s.get("splint", false):
			for d: float in [-6.0, 6.0]: draw_line(m + Vector2(d, -28), m + Vector2(d, 28), UI.FIRE.lightened(0.25), 3.5, true)
		if s.get("germs", 0.0) >= Medical.STAGE_AT[0]: draw_arc(m, 13.0, 0.0, TAU, 28, UI.WARN.lerp(UI.BAD, s.germs), 2.5, true)
		if s.get("bleed", false):
			draw_circle(m + Vector2(0, 15), 4.5, UI.BAD.darkened(0.3))
			draw_colored_polygon(PackedVector2Array([m + Vector2(-4, 13), m + Vector2(0, 5), m + Vector2(4, 13)]), UI.BAD.darkened(0.3))
		if s.get("scar", false): draw_line(m + Vector2(-8, 22), m + Vector2(6, 27), UI.INK.darkened(0.25), 1.5, true)
