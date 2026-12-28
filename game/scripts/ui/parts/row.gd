class_name UIRow extends Button
## A line in a list.

var inner := MarginContainer.new()
var title := Label.new()
var under: Label
var picture: TextureRect

func _init(icon_of: String, name_of: String, small: String, act: Callable, right: Control = null, chosen := false) -> void:
	UI._pressed(self, act)
	title = UI.text(name_of)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	under = UI.text(small, "small", UI.QUIET)
	under.visible = small != ""
	under.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var names := UI.column([title, under], 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := UI.row([names], 10)
	if icon_of != "":
		picture = UI.picture(icon_of, 30 if small != "" else 24)
		line.add_child(picture)
		line.move_child(picture, 0)
	if right:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(right)
	inner.add_child(line)
	for s: Array in [["left", 10], ["right", 10], ["top", 6], ["bottom", 6]]: inner.add_theme_constant_override("margin_" + s[0], s[1])
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_let_through(inner)
	add_child(inner)
	inner.minimum_size_changed.connect(_fit)
	_fit()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choose(chosen)

func _let_through(c: Control) -> void:
	if not c is BaseButton and not c is Range: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else: return
	for k in c.get_children(): if k is Control: _let_through(k)

func choose(on: bool) -> void: theme_type_variation = "RowOn" if on else "Row"
func _fit() -> void: custom_minimum_size = Vector2(120, inner.get_combined_minimum_size().y)
func _notification(what: int) -> void: if what == NOTIFICATION_DRAW and inner: inner.modulate.a = 0.45 if disabled else 1.0
