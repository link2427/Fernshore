class_name UIToasts extends VBoxContainer
## Short messages that pass by. The same thing again adds up: "+1 Stick" and "+2 Stick" become "+3 Stick".

const STAY := 3.2
var known := {}                # what it is about -> its card

func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)

func say(words: String) -> void:
	var r := RegEx.create_from_string("^([+-]\\d+)\\s+(.+)$").search(words)
	if r: add(r.get_string(2), _item(r.get_string(2)), r.get_string(1).to_int())
	else: add(words)

func _item(name_of: String) -> String:
	for k: String in Items.NAMES: if Items.NAMES[k] == name_of: return k
	return "unknown"

func add(words: String, icon_of := "", n := 0, color := UI.INK) -> void:
	var t: Dictionary = known.get(words, {})
	if not t.is_empty() and is_instance_valid(t.card):
		t.n += n
		if n != 0: t.count.text = "%+d" % t.n
		_life(t)
		var bump: Tween = t.card.create_tween()
		t.card.pivot_offset = t.card.size * Vector2(1, 0.5)
		bump.tween_property(t.card, "scale", Vector2(1.06, 1.06), 0.06)
		bump.tween_property(t.card, "scale", Vector2.ONE, 0.14)
		return
	var label := UI.text(words, "body", color)
	if words.length() > 32:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 216
	var line := UI.row([label])
	var count := UI.text("%+d" % n, "body", UI.GOOD if n >= 0 else UI.QUIET)
	if n != 0:
		line.add_child(count)
		line.move_child(count, 0)
	else: count.queue_free()
	if icon_of != "":
		var p := UI.picture(icon_of, 24)
		line.add_child(p)
		line.move_child(p, 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := UI.card(line, "Glass")
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(c)
	t = {"card": c, "n": n, "count": count, "tween": null}
	known[words] = t
	c.modulate.a = 0.0
	_life(t)
	while get_child_count() > 4: _drop(get_child(0))

func _life(t: Dictionary) -> void:
	if t.tween: t.tween.kill()
	var w: Tween = t.card.create_tween()
	t.tween = w
	w.tween_property(t.card, "modulate:a", 1.0, 0.12)
	w.tween_interval(STAY)
	w.tween_property(t.card, "modulate:a", 0.0, 0.5)
	w.tween_callback(_drop.bind(t.card))

func _drop(c: Control) -> void:
	for k: String in known.keys(): if known[k].card == c: known.erase(k)
	if c.get_parent() == self: remove_child(c)
	c.queue_free()

func clear() -> void:
	known.clear()
	for n in get_children(): _drop(n)
