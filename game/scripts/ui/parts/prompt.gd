class_name UIPrompt extends PanelContainer
## A key and what it does, for next to the thing it is about.

var words: Label
var cap: PanelContainer
var fill := -1.0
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

func progress(part: float) -> void:
	if part == fill: return
	fill = part
	queue_redraw()

func _draw() -> void:
	if fill < 0: return
	draw_rect(Rect2(6, size.y - 4, size.x - 12, 2), Color(UI.FIRE, 0.22))
	draw_rect(Rect2(6, size.y - 4, (size.x - 12) * fill, 2), UI.FIRE)

func say(what: String, key_name := "", pointed := false) -> void:
	var key: Label = cap.get_child(0)
	if words.text == what and click.visible == pointed and (key_name == "" or key.text == key_name): return
	if key_name != "": key.text = key_name
	click.visible = pointed
	cap.visible = not pointed
	words.text = what
	reset_size()
