class_name Ending extends CanvasLayer
## A page over the whole screen: a goal reached, or a life that ended.

var back := ColorRect.new()
var mid := CenterContainer.new()

func _init() -> void:
	layer = 3
	back.color = Color(0.03, 0.045, 0.045, 0.92)
	for c: Control in [back, mid]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	mid.theme = UI.theme()
	hide()

## numbers: [[name, value], ...], buttons: [[text, act, style], ...]
func show_end(title: String, words: String, numbers: Array, buttons: Array) -> void:
	for n in mid.get_children(): n.queue_free()
	var text := UI.text(words)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 440.0
	var kids := [UI.text(title, "title"), text]
	for n: Array in numbers: kids.append(UI.field(n[0], UI.text(n[1])))
	kids.append(UI.row(buttons.map(func(b: Array) -> Button: return UI.button(b[0], b[1], b[2]))))
	mid.add_child(UI.column(kids, 14))
	show()
	back.modulate.a = 0.0
	mid.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(back, "modulate:a", 1.0, 1.0)
	t.tween_property(mid, "modulate:a", 1.0, 1.4)

func close() -> void: hide()
