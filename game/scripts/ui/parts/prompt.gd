class_name UIPrompt extends PanelContainer
## A key and what it does, for next to the thing it is about.

var words: Label
var cap: PanelContainer
var click: PanelContainer

func _init(key_name: String, says: String) -> void:
	theme_type_variation = "Glass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	words = UI.text(says)
	cap = UI.key(key_name)
	click = UI.key("Click")
	click.hide()
	var line := UI.row([cap, click, words])
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

func say(what: String, pointed := false) -> void:
	if words.text == what and click.visible == pointed: return
	click.visible = pointed
	cap.visible = not pointed
	words.text = what
	reset_size()
