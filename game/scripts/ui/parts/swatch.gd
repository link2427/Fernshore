class_name UISwatch extends Button
## A round colour to pick.

var color := Color.WHITE
var on := false

func _init(c: Color, act: Callable) -> void:
	color = c
	UI._pressed(self, act)
	theme_type_variation = "ButtonIcon"
	custom_minimum_size = Vector2(34, 34)

func mark(yes: bool) -> void:
	on = yes
	queue_redraw()

func _draw() -> void:
	draw_circle(size * 0.5, 11.0, color, true, -1.0, true)
	draw_arc(size * 0.5, 14.5 if on else 11.5, 0, TAU, 32, UI.INK if on else Color(1, 1, 1, 0.25), 2.0 if on else 1.0, true)
