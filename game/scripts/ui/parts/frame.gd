class_name UIFrame extends PanelContainer
## A window. It never gets bigger than the screen: what is inside scrolls instead.

var body := MarginContainer.new()
var notice := UI.text("", "small", UI.WARN)
var fade: Tween
var rule := Control.new()

func _init(title: String, inside: Control, close := Callable(), sign_of := "") -> void:
	theme = UI.theme()
	var name_of := UI.text(title, "title")
	name_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UI.row([name_of], 10)
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		var w := rule.size.x
		rule.draw_line(Vector2(0, 1), Vector2(w, 1), UILook.EDGE, 1)
		rule.draw_line(Vector2(0, 1), Vector2(minf(w, 47), 1), UI.FIRE, 2)
		if w > 480 and not notice.visible:
			UILook.fern(rule, Vector2(w - 207, 0), Vector2(w - 56, -26), -4, Color(UI.FIRE, 0.39), 13))
	if sign_of != "":
		head.add_child(UI.picture(sign_of, 24, UILook.FIRE.lightened(0.2)))
		head.move_child(head.get_child(1), 0)
	else:
		var seal := Control.new()
		seal.custom_minimum_size = Vector2(24, 24)
		seal.draw.connect(func() -> void: UILook.rose(seal, seal.size * 0.5, 12, UI.FIRE))
		head.add_child(seal)
		head.move_child(seal, 0)
	notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice.size_flags_stretch_ratio = 4.0
	notice.hide()
	head.add_child(notice)
	if close.is_valid():
		var x := UI.icon_button("close", close, "Close  ·  Esc", 32)
		x.focus_mode = Control.FOCUS_NONE
		head.add_child(x)
	body.add_child(inside)
	add_child(UI.column([head, rule, body], 9))

## Keep feedback visible for actions taken inside a window, without obscuring the page.
func announce(text: String) -> void:
	if fade: fade.kill()
	notice.text = text.replace("\n", "   ")
	notice.modulate.a = 1.0
	notice.show()
	rule.queue_redraw()
	fade = create_tween()
	fade.tween_interval(3.0)
	fade.tween_property(notice, "modulate:a", 0.0, 0.3)
	fade.tween_callback(func() -> void:
		notice.hide()
		rule.queue_redraw())
