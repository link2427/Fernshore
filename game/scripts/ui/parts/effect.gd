class_name UIEffect extends Control
## Something that is wrong (or right) with you: a small square sign, redder the worse it is.

var picture := ""
var bad := 0.5
var tip_of := []               # [name, rows, about]
var good := false

func _init(sign_of := "", wide := 32.0) -> void:
	picture = sign_of
	custom_minimum_size = Vector2(wide, wide)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func put(sign_of: String, name_of: String, how_bad := 0.5, rows := [], about := "", nice := false) -> void:
	var same := picture == sign_of and absf(bad - how_bad) < 0.02 and good == nice
	picture = sign_of
	bad = how_bad
	good = nice
	tip_of = [name_of, rows, about]
	tooltip_text = name_of
	if not same: queue_redraw()

func _draw() -> void:
	var c := UI.GOOD if good else UI.WARN.lerp(UI.BAD, clampf(bad * 1.4 - 0.3, 0.0, 1.0))
	draw_style_box(UILook.box(Color(0.045, 0.068, 0.07, 0.82), 0, 7, Color(c, 0.85)), Rect2(Vector2.ZERO, size))
	var s := size.x * 0.62
	draw_texture_rect(UI.icon(picture), Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), false, c.lightened(0.25))

func _make_custom_tooltip(_t: String) -> Object: return UI.tip(tip_of[0], tip_of[1], tip_of[2])
