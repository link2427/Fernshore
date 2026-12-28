class_name UIFrame extends PanelContainer
## A window. It never gets bigger than the screen: what is inside scrolls instead.

var body := MarginContainer.new()

func _init(title: String, inside: Control, close := Callable(), sign_of := "") -> void:
	theme = UI.theme()
	var name_of := UI.text(title, "title")
	name_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UI.row([name_of], 10)
	if sign_of != "":
		head.add_child(UI.picture(sign_of, 24, UILook.FIRE.lightened(0.2)))
		head.move_child(head.get_child(1), 0)
	if close.is_valid():
		var x := UI.icon_button("close", close, "", 30)
		x.focus_mode = Control.FOCUS_NONE
		head.add_child(x)
	body.add_child(inside)
	add_child(UI.column([head, body], 14))
