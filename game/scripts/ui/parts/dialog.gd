class_name UIDialog extends ColorRect
## A question over everything else.

var content: VBoxContainer

func _init(question: String, yes: String, act: Callable, detail := "", style := "danger", no := "Cancel") -> void:
	color = Color(0.02, 0.03, 0.03, 0.55)
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := UI.button(no, queue_free, "quiet")
	var go := UI.button(yes, func() -> void:
		queue_free()
		act.call(), style)
	for b: Button in [back, go]: b.custom_minimum_size.x = 110
	var kids: Array = [UI.text(question, "heading")]
	if detail != "": kids.append(UI.prose(detail, UI.QUIET, 280.0))
	var buttons := UI.row([back, go], 10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	kids.append(buttons)
	content = UI.column(kids, 16)
	var p := UI.card(content, "PanelContainer")
	p.custom_minimum_size.x = 300
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(p)
	add_child(c)
	ready.connect(func() -> void:
		back.grab_focus()
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UILook.FAST))

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
