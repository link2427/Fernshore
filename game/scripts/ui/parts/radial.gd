class_name UIRadial extends Control
## A wheel of choices. The mouse or a stick points; a click, or letting go of the key that opened it, picks.

const IN := 62.0
const OUT := 150.0
var list := []
var at := -1
var was := -1

func _init(options: Array, now := -1) -> void:
	list = options
	at = now
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ready.connect(func() -> void:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UILook.FAST))

func _process(_dt: float) -> void:
	var d := get_local_mouse_position() - size * 0.5
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.5: d = stick * 100.0
	if d.length() > IN * 0.6 and not list.is_empty(): at = posmod(roundi((d.angle() + PI / 2.0) / (TAU / list.size())), list.size())
	if at != was:
		was = at
		UI.sound("hover")
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouseButton or not e.pressed: return
	accept_event()
	if e.button_index == MOUSE_BUTTON_LEFT: pick()
	else: queue_free()

func pick() -> void:
	if is_queued_for_deletion(): return
	queue_free()
	if at >= 0 and at < list.size() and not list[at].get("off", false):
		UI.sound("click")
		list[at].act.call()

func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, OUT + 6.0, Color(0.05, 0.075, 0.078, 0.86), true, -1.0, true)
	draw_arc(c, OUT + 6.0, 0, TAU, 96, Color(1, 1, 1, 0.12), 1.5, true)
	var step := TAU / maxi(1, list.size())
	for i in list.size():
		var a := i * step - PI / 2.0
		var on := i == at
		if on:
			var p := PackedVector2Array()
			for k in 17: p.append(c + Vector2.from_angle(a - step * 0.48 + step * 0.96 * k / 16.0) * (OUT + 2.0))
			for k in 17: p.append(c + Vector2.from_angle(a + step * 0.48 - step * 0.96 * k / 16.0) * IN)
			draw_colored_polygon(p, Color(UILook.FIRE, 0.55))
		var s := 42.0 if on else 36.0
		var m := c + Vector2.from_angle(a) * (IN + OUT) * 0.5
		draw_texture_rect(UI.icon(list[i].icon), Rect2(m - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 0.3 if list[i].get("off", false) else 1.0))
	draw_arc(c, IN, 0, TAU, 64, Color(1, 1, 1, 0.12), 1.5, true)
	if at < 0 or at >= list.size(): return
	var f := UILook.font(600)
	draw_multiline_string(f, c + Vector2(-IN + 8, 5), list[at].name, HORIZONTAL_ALIGNMENT_CENTER, IN * 2 - 16, 15, 2, UI.INK)
