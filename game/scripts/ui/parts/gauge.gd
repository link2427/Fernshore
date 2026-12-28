class_name UIGauge extends Control
## A round meter with a sign in the middle. It beats when it is nearly empty.

var picture := ""
var color := Color.WHITE
var part := 1.0
var shown := 1.0
var low := 0.25
var words := ""                # tooltip
var trail := 1.0               # what was just lost, in white
var time := 0.0

func _init(sign_of: String, c := Color.TRANSPARENT, wide := 44.0) -> void:
	picture = sign_of
	color = c if c.a > 0.0 else UILook.METER.get(sign_of, UI.GOOD)
	custom_minimum_size = Vector2(wide, wide)
	size_flags_vertical = Control.SIZE_SHRINK_END
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func put(value: float, says := "") -> void:
	part = clampf(value, 0.0, 1.0)
	if says != "": tooltip_text = says

func _process(dt: float) -> void:
	var before := shown + trail
	shown = lerpf(shown, part, 1.0 - exp(-10.0 * dt))
	trail = maxf(shown, move_toward(trail, part, dt * 0.35))
	if part < low:
		time += dt * (5.0 + 5.0 * (1.0 - part / low))
		queue_redraw()
	elif absf(shown + trail - before) > 0.0004: queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(c.x, c.y) - 3.5
	var beat := maxf(0.0, sin(time)) if part < low else 0.0
	draw_circle(c, r + 3.5, Color(0.045, 0.068, 0.07, 0.80), true, -1.0, true)
	if beat > 0.0: draw_circle(c, r + 3.0, Color(color, 0.30 * beat), true, -1.0, true)
	var w := maxf(3.0, r * 0.16)
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.10), w, true)
	if trail > shown + 0.01: draw_arc(c, r, -PI / 2.0 + TAU * shown, -PI / 2.0 + TAU * trail, 32, Color(1, 1, 1, 0.65), w, true)
	if shown > 0.004: draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * shown, 48, color, w, true)
	var s := r * (1.05 + 0.10 * beat)
	draw_texture_rect(UI.icon(picture), Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, UI.INK.lerp(color.lightened(0.25), 0.25 if part >= low else 0.8))
