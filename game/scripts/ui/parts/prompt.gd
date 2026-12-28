class_name UIPrompt extends PanelContainer
## A key and what it does, for next to the thing it is about.

var words: Label

func _init(key_name: String, says: String) -> void:
	theme_type_variation = "Glass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	words = UI.text(says)
	var line := UI.row([UI.key(key_name), words])
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

func say(what: String) -> void:
	if words.text == what: return
	words.text = what
	reset_size()
