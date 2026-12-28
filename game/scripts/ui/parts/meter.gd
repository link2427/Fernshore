class_name UIMeter extends HBoxContainer
## Sign, bar, value.

var bar: ProgressBar
var words: Label

func _init(sign_of: String, value: float, most := 100.0, color := Color.TRANSPARENT, says := "") -> void:
	if color.a == 0.0: color = UILook.METER.get(sign_of, UI.GOOD)
	if sign_of != "": add_child(UI.picture(sign_of, 18, color))
	bar = UI.bar(value, most, color)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(bar)
	words = UI.text(says, "small", UI.QUIET)
	words.custom_minimum_size.x = 44 if says != "" else 0
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(words)

func put(value: float, says := "") -> void:
	if says != "":
		words.text = says
		words.custom_minimum_size.x = maxf(44.0, words.custom_minimum_size.x)
	if absf(bar.value - value) < bar.max_value * 0.002: return
	if not is_inside_tree(): bar.value = value
	else: create_tween().tween_property(bar, "value", value, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
