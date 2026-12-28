class_name Hud extends CanvasLayer
## Menus, bars, the bag and crafting.

const INK := Color(0.95, 0.93, 0.86)
const PAPER := Color(0.09, 0.12, 0.12, 0.84)

const SLOTS := ["axe", "spear", "torch", "berries", "cooked_meat", "raw_meat"]      # keys 1 to 6
const STUFF := ["stick", "wood", "stone", "fibre"]
const GOLD := Color(0.96, 0.70, 0.32)
const ABOUT := {
	"axe": "Hold it at a tree to get wood", "spear": "Hits hard and reaches far", "torch": "Light at night",
	"berries": "A little energy, no protein", "cooked_meat": "Energy and protein", "raw_meat": "Cook it at a campfire first, raw it hurts you",
	"stick": "For tools and campfires, and burns", "wood": "Burns long in a campfire", "stone": "For tools and campfires", "fibre": "Ties tools together",
}

var main: Node2D
var menu := CenterContainer.new()
var game := Control.new()
var craft := PanelContainer.new()
var body := PanelContainer.new()
var body_text := Label.new()
var body_news := Label.new()
var pause := CenterContainer.new()
var name_box := LineEdit.new()
var address := LineEdit.new()
var status := Label.new()
var where := Label.new()
var time := Label.new()
var prompt := PanelContainer.new()
var rows := []                 # the two lines of the prompt: [row, key, words, note]
var card := PanelContainer.new()     # what the mouse points at: an animal or a plant, and how it is doing
var card_title := Label.new()
var card_note := Label.new()
var card_bars := []
var pops := 0
var last_pop := 0
var ways := Label.new()
var big := Label.new()
var notes := VBoxContainer.new()
var bag := HBoxContainer.new()
var bars := {}
var recipes := {}
var slots := {}
var craft_key: Button
var shown := ""
var kept := VBoxContainer.new()
var pause_note := Label.new()
var settings := ConfigFile.new()

func _ready() -> void:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", box(PAPER, 14))
	theme.set_stylebox("panel", "TooltipPanel", box(Color(0.06, 0.08, 0.08, 0.95), 8))
	for s: Array in [["normal", Color(0.23, 0.36, 0.33)], ["hover", Color(0.30, 0.47, 0.42)], ["pressed", Color(0.17, 0.28, 0.26)], ["disabled", Color(0.16, 0.19, 0.19, 0.8)]]:
		theme.set_stylebox(s[0], "Button", box(s[1], 8))
	for c: Control in [menu, game, pause]:
		c.theme = theme
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_menu()
	_build_game()
	_build_pause()
	show_menu()

func box(c: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(6)
	s.set_content_margin_all(pad)
	return s

func words(text: String, size := 16, to: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if to: to.add_child(l)
	return l

func button(text: String, act: Callable, to: Node) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(act)
	to.add_child(b)
	return b

func _build_menu() -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 400
	menu.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	words("Fernshore", 40, v)
	words("Your name", 14, v)
	name_box.max_length = 16
	name_box.text = "Player"
	v.add_child(name_box)
	settings.load(Saves.dir + "/settings.cfg")      # nothing there the first time, and that is fine
	name_box.text = settings.get_value("player", "name", "Player")
	address.text = settings.get_value("player", "address", "")
	var scroll := ScrollContainer.new()
	scroll.name = "Kept"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	kept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(kept)
	button("Host a new island", func() -> void: _host(0), v)
	words("Or type the address your friend sees in their game", 14, v)
	address.placeholder_text = "192.168.1.20"
	v.add_child(address)
	address.text_submitted.connect(func(_t: String) -> void: _join())
	button("Join a friend", _join, v)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)

func _host(saved: int) -> void:
	status.text = "Making the island..." if saved == 0 else "Going back to island %d..." % saved
	remember()
	await get_tree().process_frame
	await get_tree().process_frame
	main.host_game(who(), 0, saved)

## Keeps the name and address for next time. A friend's things are found again by their name.
func remember() -> void:
	settings.set_value("player", "name", who())
	settings.set_value("player", "address", address.text.strip_edges())
	DirAccess.make_dir_recursive_absolute(Saves.dir)
	settings.save(Saves.dir + "/settings.cfg")

func ago(at: int) -> String:
	var m := int(Time.get_unix_time_from_system() - at) / 60
	if m < 1: return "just now"
	if m < 60: return "%d min ago" % m
	if m < 60 * 24: return "%d h ago" % (m / 60)
	return "%d days ago" % (m / 1440) if m >= 2880 else "yesterday"

func list_islands() -> void:
	for n in kept.get_children():
		kept.remove_child(n)
		n.queue_free()
	var all := Saves.all()
	kept.get_parent().visible = not all.is_empty()
	kept.get_parent().custom_minimum_size.y = minf(3.0, all.size()) * 46.0
	for i in all:
		var row := HBoxContainer.new()
		kept.add_child(row)
		var with := "" if i.friends.is_empty() else ", with " + ", ".join(PackedStringArray(i.friends))
		var b := button("Island %d   day %d%s   %s" % [i.n, i.days, with, ago(i.at)], func() -> void: _host(i.n), row)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_stylebox_override("normal", box(Color(0.62, 0.42, 0.20), 8))
		var x := Button.new()
		x.text = "Delete"
		x.focus_mode = Control.FOCUS_NONE
		row.add_child(x)
		x.pressed.connect(func() -> void:
			if x.text == "Delete": x.text = "Sure?"
			else:
				Saves.erase(i.n)
				list_islands())

func who() -> String:
	var n := name_box.text.strip_edges()
	return n if n != "" else "Player"

func _join() -> void:
	var a := address.text.strip_edges()
	if a == "":
		status.text = "Type your friend's address first."
		return
	status.text = "Connecting..."
	remember()
	main.join_game(who(), a)

func _build_game() -> void:
	var left := PanelContainer.new()
	left.position = Vector2(14, 14)
	game.add_child(left)
	var v := VBoxContainer.new()
	left.add_child(v)
	for b: Array in [["Health", Color(0.80, 0.30, 0.27)], ["Stamina", Color(0.55, 0.72, 0.36)], ["Energy", Color(0.85, 0.62, 0.27)], ["Protein", Color(0.72, 0.48, 0.66)], ["Water", Color(0.32, 0.60, 0.80)]]:
		var row := HBoxContainer.new()
		v.add_child(row)
		words(b[0], 14, row).custom_minimum_size.x = 62
		var p := ProgressBar.new()
		p.custom_minimum_size = Vector2(170, 14)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.show_percentage = false
		p.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.45), 0))
		p.add_theme_stylebox_override("fill", box(b[1], 0))
		row.add_child(p)
		bars[b[0]] = p
	v.add_child(time)
	v.add_child(ways)
	ways.add_theme_font_size_override("font_size", 13)
	v.add_child(where)
	where.add_theme_font_size_override("font_size", 13)

	craft.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	craft.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	craft.grow_vertical = Control.GROW_DIRECTION_BOTH
	game.add_child(craft)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	craft.add_child(cv)
	words("Make something", 20, cv)
	for r: String in Items.RECIPES: _recipe(r, cv)
	craft.hide()

	body.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	body.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	body.grow_vertical = Control.GROW_DIRECTION_BOTH
	body.custom_minimum_size.x = 300
	game.add_child(body)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	body.add_child(bv)
	words("Your body", 20, bv)
	bv.add_child(body_text)
	body_news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_news.add_theme_color_override("font_color", Color(0.98, 0.80, 0.48))
	bv.add_child(body_news)
	body.hide()

	var low := VBoxContainer.new()
	low.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	low.grow_horizontal = Control.GROW_DIRECTION_BOTH
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(low)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(big)
	bag.alignment = BoxContainer.ALIGNMENT_CENTER
	bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag.add_theme_constant_override("separation", 5)
	low.add_child(bag)
	for i in SLOTS.size(): _slot(SLOTS[i], str(i + 1))
	var gap := Control.new()
	gap.custom_minimum_size.x = 10
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag.add_child(gap)
	for k: String in STUFF: _slot(k, "")

	var side := HBoxContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.add_theme_constant_override("separation", 6)
	game.add_child(side)
	craft_key = _corner("C", "Craft", toggle_craft, side)
	_corner("B", "Body", toggle_body, side)
	_corner("Esc", "Menu", toggle_pause, side)

	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_stylebox_override("panel", box(Color(0.07, 0.09, 0.09, 0.80), 6))
	game.add_child(prompt)
	game.move_child(prompt, 0)      # panels go over it
	var pv := VBoxContainer.new()
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_theme_constant_override("separation", 5)
	prompt.add_child(pv)
	for k: String in ["E", "F"]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		pv.add_child(row)
		var key := Keycap.make(k)
		row.add_child(key)
		var text := words("", 16, row)
		var more := words("", 13, row)
		more.modulate.a = 0.65
		rows.append([row, key, text, more])
	prompt.hide()

	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 14)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	game.add_child(card)
	var cb := VBoxContainer.new()
	cb.add_theme_constant_override("separation", 4)
	card.add_child(cb)
	cb.add_child(card_title)
	card_note.add_theme_font_size_override("font_size", 13)
	card_note.modulate.a = 0.75
	cb.add_child(card_note)
	for i in 4:
		var row := HBoxContainer.new()
		cb.add_child(row)
		var l := words("", 13, row)
		l.custom_minimum_size.x = 58
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(120, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.45), 0))
		row.add_child(bar)
		card_bars.append([row, l, bar, ""])
	card.hide()

	big.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	big.add_theme_font_size_override("font_size", 34)
	game.add_child(big)
	notes.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 18)
	notes.grow_horizontal = Control.GROW_DIRECTION_BOTH
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(notes)

func outline(l: Label, n := 6) -> void:
	l.add_theme_constant_override("outline_size", n)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))

func framed(c: Color, edge: Color, wide: int, pad := 0) -> StyleBoxFlat:
	var s := box(c, pad)
	s.border_color = edge
	s.set_border_width_all(wide)
	return s

func _slot(k: String, key: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(56, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "%s\n%s" % [Items.NAMES[k], ABOUT[k]]
	b.pressed.connect(func() -> void: if key != "": main.use_item(k))
	bag.add_child(b)
	var i := Icon.make(k, 40)
	b.add_child(i)
	i.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	i.position = Vector2(8, 7)
	var n := words("", 15, b)
	n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	n.grow_vertical = Control.GROW_DIRECTION_BEGIN
	n.position -= Vector2(5, 1)
	outline(n, 5)
	if key != "":
		var l := words(key, 12, b)
		l.position = Vector2(5, 1)
		l.modulate.a = 0.7
		outline(l, 4)
	slots[k] = [b, i, n]

func _corner(key: String, text: String, act: Callable, to: Node) -> Button:
	var b := button("", act, to)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(8, 6)
	b.add_child(row)
	row.add_child(Keycap.make(key, 22.0))
	words(text, 14, row)
	b.custom_minimum_size = row.get_combined_minimum_size() + Vector2(18, 12)
	for s: String in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, box(PAPER if s == "normal" else Color(0.23, 0.36, 0.33, 0.95), 8))
	return b

func _recipe(r: String, to: Node) -> void:
	var b := button("", func() -> void: main.ask("make", r), to)
	b.custom_minimum_size = Vector2(330, 66)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	row.position = Vector2(10, 7)
	b.add_child(row)
	row.add_child(Icon.make(r, 46))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	row.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	words(r.capitalize(), 17, top)
	b.tooltip_text = Items.RECIPE_NOTE[r]
	var need := HBoxContainer.new()
	need.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(need)
	var counts := {}
	for k: String in Items.RECIPES[r]:
		need.add_child(Icon.make(k, 24))
		counts[k] = words("", 14, need)
		counts[k].custom_minimum_size.x = 40
	var state := words("", 13, top)
	state.add_theme_color_override("font_color", GOLD)
	recipes[r] = [b, counts, state, row]

func _build_pause() -> void:
	var p := PanelContainer.new()
	pause.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	words("Menu", 24, v)
	pause_note.add_theme_font_size_override("font_size", 14)
	v.add_child(pause_note)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 5)
	v.add_child(grid)
	for k: Array in [["WASD", "walk"], ["Shift", "run"], ["E", "use what is ringed"], ["F", "the other choice"], ["Click", "use it, or hit"], ["Space", "hit"], ["1 to 6", "tools and food"], ["Wheel", "closer or further"], ["C", "craft"], ["B", "your body"]]:
		var row := HBoxContainer.new()
		row.add_child(Keycap.make(k[0], 24.0))
		grid.add_child(row)
		words(k[1], 14, grid)
	button("Keep playing", toggle_pause, v)
	button("Leave the island", func() -> void: main.stop(), v)
	button("Quit", func() -> void:
		main.save()
		get_tree().quit(), v)

func show_menu(why := "") -> void:
	menu.show()
	game.hide()
	pause.hide()
	status.text = why
	list_islands()

func show_game() -> void:
	menu.hide()
	pause.hide()
	craft.hide()
	body.hide()
	game.show()
	shown = ""
	for n in notes.get_children(): n.queue_free()
	var mine := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.split(".").size() == 4 and int(a.split(".")[1]) in range(16, 32)): mine.append(a)
	where.text = "Friend joins at: " + (" or ".join(mine) if not mine.is_empty() else "no network found") if main.hosting else ""
	where.visible = main.hosting
	pause_note.text = "The game keeps running while this is open.\n" + ("The island saves by itself every minute and when you leave." if main.hosting else "Your things are kept on the host's computer.")
	refresh()
	if main.hosting and main.days == 1 and main.me.bag.is_empty(): note("Walk with WASD. Go up to a tree, bush or rock and press E.", 9.0)

func typing() -> bool:
	return pause.visible

## The mouse is over a button or a panel, not over the world
func busy() -> bool:
	if pause.visible: return true
	var c := get_viewport().gui_get_hovered_control()
	return c != null and c.mouse_filter == Control.MOUSE_FILTER_STOP

func toggle_craft() -> void:
	craft.visible = not craft.visible
	body.hide()

func toggle_body() -> void:
	body.visible = not body.visible
	craft.hide()

func show_body() -> void:
	var b: Body = main.me.body
	body_text.text = "Weight   %.1f kg\nFat   %.1f kg\nMuscle   %.1f kg\nStomach   %d%% full\n\nHits   %d%%\nSpeed   %d%%\nStamina   %d%%" % [
		b.weight(), b.fat, b.muscle, roundi(b.full), roundi(b.strength() * 100.0), roundi(b.speed() * 100.0), roundi(b.stamina())]
	body_news.text = "\n".join(b.news())

func toggle_pause() -> void:
	if (craft.visible or body.visible) and not pause.visible:
		craft.hide()
		body.hide()
	else: pause.visible = not pause.visible

func note(text: String, secs := 3.0) -> void:
	var l := words(text, 17, notes)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	if notes.get_child_count() > 7: notes.get_child(0).queue_free()
	var t := l.create_tween()
	t.tween_interval(secs)
	t.tween_property(l, "modulate:a", 0.0, 0.8)
	t.tween_callback(l.queue_free)

func pop(at: Vector2, text: String, c: Color) -> void:
	var l := words(text, 18)
	l.position = at + Vector2(-8, -70)
	l.z_index = 50
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	main.entities.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 28.0, 0.8)
	t.tween_callback(l.queue_free)

## Something new in the bag: it floats up from you, and its slot lights up
func got(item: String, n: int) -> void:
	var now := Time.get_ticks_msec()
	pops = pops + 1 if now - last_pop < 300 else 0
	last_pop = now
	pop(main.me.position + Vector2(0, -pops * 20.0), "+%d %s" % [n, Items.NAMES[item]], Color(1.0, 0.92, 0.66))
	var i: Icon = slots[item][1]
	i.pivot_offset = i.size * 0.5
	var t := i.create_tween()
	t.tween_property(i, "scale", Vector2(1.35, 1.35), 0.08)
	t.tween_property(i, "scale", Vector2.ONE, 0.25)

func refresh() -> void:
	if main.me == null: return
	var have: Dictionary = main.me.bag
	var now: String = str(have) + main.me.hold
	if now == shown: return
	shown = now
	var any := false
	for r: String in recipes:
		var can := Items.can_make(r, have)
		var owned: bool = Items.TOOLS.has(r) and have.get(r, 0) > 0
		any = any or can
		recipes[r][0].disabled = not can
		recipes[r][3].modulate.a = 1.0 if can else 0.72
		recipes[r][2].text = "  you have one" if owned else ""
		for k: String in recipes[r][1]:
			var l: Label = recipes[r][1][k]
			l.text = "%d/%d" % [have.get(k, 0), Items.RECIPES[r][k]]
			l.add_theme_color_override("font_color", Color(0.70, 0.90, 0.58) if have.get(k, 0) >= Items.RECIPES[r][k] else Color(1.0, 0.58, 0.48))
	craft_key.add_theme_stylebox_override("normal", framed(PAPER, GOLD, 2, 8) if any else box(PAPER, 8))
	for k: String in slots:
		var n: int = have.get(k, 0)
		var b: Button = slots[k][0]
		b.visible = SLOTS.has(k) or n > 0
		slots[k][1].modulate = Color.WHITE if n > 0 else Color(0.5, 0.5, 0.5, 0.35)
		slots[k][2].text = str(n) if n > 0 and not Items.TOOLS.has(k) else ""
		var on: bool = main.me.hold == k
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, framed(Color(0.34, 0.25, 0.13, 0.92) if on else Color(0.09, 0.12, 0.12, 0.78 if st == "normal" else 0.95), GOLD if on else Color(1, 1, 1, 0.14 if st == "normal" else 0.4), 2))

const TONES := {"Food": Color(0.85, 0.62, 0.27), "Water": Color(0.32, 0.60, 0.80), "Rest": Color(0.62, 0.55, 0.80), "Stamina": Color(0.55, 0.72, 0.36), "Sun": Color(0.95, 0.82, 0.36), "Soil": Color(0.62, 0.45, 0.30)}

func _fill_card(title: String, about: String, values: Array) -> void:
	card.show()
	card_title.text = title
	card_note.text = about
	for i in 4:
		var c: Array = card_bars[i]
		c[0].visible = i < values.size()
		if i >= values.size(): continue
		if c[3] != values[i][0]:
			c[3] = values[i][0]
			c[1].text = c[3]
			c[2].add_theme_stylebox_override("fill", box(TONES[c[3]], 0))
		c[2].value = values[i][1]
	card.reset_size()
	card.position = Vector2(14, game.size.y - card.size.y - 14)

func _show_card() -> void:
	card.hide()
	if main.me.dead or busy(): return
	var at: Vector2 = main.get_global_mouse_position()
	var a: Actor = main.creature(at)
	if a:
		var n: PackedByteArray = main.needs_of(a)
		var about := "Asleep" if a.doing == 2 else "Eating or drinking" if a.doing == 1 else "Out of breath" if n[3] < 15 else "Thirsty" if n[1] < 35 else "Hungry" if n[0] < 45 else "Tired" if n[2] < 20 else "Content"
		_fill_card(("Young " if a.size < 0.95 else "") + (a.kind if a.size < 0.95 else a.kind.capitalize()), about, [["Food", n[0]], ["Water", n[1]], ["Rest", n[2]], ["Stamina", n[3]]])
		return
	var h: Dictionary = main.hover
	if h.is_empty() or h.do != "gather" or not main.island.things.has(h.id): return
	var t: Dictionary = main.island.things[h.id]
	if t.kind == "rock": return
	var s: Array = main.soil_at(t.pos)
	var sun := Nature.light(main.dark(), main.rain) * (1.0 if t.kind == "tree" else 1.0 - Nature.shade(main.island, main.island.cell_of(t.pos)))
	var most: int = Items.THINGS[t.kind].left
	var about := "Withering, it needs rain" if s[0] < Nature.DRY and t.kind != "tree" else "Full-grown" if t.left >= most else "Resting until morning" if sun < 0.1 else "Growing slowly, too dry" if s[0] < Nature.WET * 0.7 else "Growing slowly, poor soil" if s[1] < Nature.RICH * 0.7 else "Growing slowly, too shady" if sun < 0.45 else "Growing"
	_fill_card({"tree": "Tree", "bush": "Berry bush", "tuft": "Fibre plant"}[t.kind], about, [["Sun", sun * 100.0], ["Water", s[0] * 100.0], ["Soil", s[1] * 100.0]])

## The prompt stands beside the thing, on the side away from you
func _show_prompt() -> void:
	var t: Dictionary = main.target
	var far: Dictionary = main.hover if main.errand.is_empty() else main.errand
	var away: bool = not far.is_empty() and not (not t.is_empty() and far.id == t.id)
	var c := far if away else t
	prompt.visible = not c.is_empty() and not main.me.dead and not pause.visible
	if not prompt.visible: return
	var lines := [c, {} if away else main.second]
	for i in 2:
		var l: Dictionary = lines[i]
		rows[i][0].visible = not l.is_empty()
		if l.is_empty(): continue
		rows[i][1].visible = not away      # further off you click, and walk there
		rows[i][1].fill(clampf(1.0 - main.use_wait / main.USE_WAIT, 0.0, 1.0) if i == 0 else 1.0)
		rows[i][2].text = l.say
		rows[i][3].text = "click to go there" if away else l.note
	prompt.reset_size()
	var at: Vector2 = main.get_viewport().get_canvas_transform() * c.pos
	var gap: float = 34.0 * main.camera.zoom.x
	var left: bool = c.pos.x < main.me.position.x - 2.0 and c.do != "drink"
	if at.x + gap + prompt.size.x > (craft.position.x if craft.visible else game.size.x) - 8.0: left = true      # keep clear of the open panel
	var p := at + Vector2(-gap - prompt.size.x if left else gap, -prompt.size.y * 0.5 - 10.0)
	prompt.position = p.clamp(Vector2(8, 8), game.size - prompt.size - Vector2(8, 90))

func _process(_dt: float) -> void:
	if main.me == null or not main.playing: return
	bars["Health"].value = main.me.hp
	var b: Body = main.me.body
	bars["Stamina"].max_value = b.stamina()
	bars["Stamina"].value = main.me.wind
	bars["Energy"].value = b.energy / Body.STORE_ABOVE * 100.0
	bars["Protein"].value = b.protein
	bars["Water"].value = b.water
	if body.visible: show_body()
	var minutes := int(main.clock * 1440.0)
	time.text = "Day %d   %02d:%02d%s" % [main.days, minutes / 60, minutes % 60, "   Rain" if main.rain > 0.3 else ""]
	_show_prompt()
	_show_card()
	ways.text = main.ways()
	ways.visible = ways.text != ""
	big.text = "You died. You wake up in a moment, where you last made a campfire." if main.me.dead else ""
	refresh()
