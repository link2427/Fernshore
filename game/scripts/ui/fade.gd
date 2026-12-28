class_name Fade extends CanvasLayer
## Black over everything but the menus, for moving between places. dark goes from 0 to 1.

var cover := ColorRect.new()
var dark := 0.0:
	set(n):
		dark = n
		cover.color.a = n
		cover.visible = n > 0.0

func _init() -> void:
	layer = 0
	cover.color = Color(0, 0, 0, 0)
	cover.visible = false
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
