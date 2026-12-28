class_name Hud extends CanvasLayer
## Menus, bars, the bag and crafting.

const INK := Color(0.95, 0.93, 0.86)
const PAPER := Color(0.09, 0.12, 0.12, 0.84)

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
var tip := Label.new()
var ways := Label.new()
var big := Label.new()
var notes := VBoxContainer.new()
var bag := HBoxContainer.new()
var bars := {}
var recipes := {}
var shown := ""
var kept := VBoxContainer.new()
var pause_note := Label.new()
var settings := ConfigFile.new()

func _ready() -> void:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", box(PAPER, 14))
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
	for r: String in Items.RECIPES:
		var need := PackedStringArray()
		for k: String in Items.RECIPES[r]: need.append("%d %s" % [Items.RECIPES[r][k], Items.NAMES[k].to_lower()])
		recipes[r] = button(r.capitalize() + "   " + ", ".join(need), func() -> void: main.ask("make", r), cv)
		recipes[r].alignment = HORIZONTAL_ALIGNMENT_LEFT
		words(Items.RECIPE_NOTE[r], 13, cv).modulate.a = 0.75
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
	tip.add_theme_font_size_override("font_size", 20)
	for l: Label in [tip, big]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	low.add_child(tip)
	bag.alignment = BoxContainer.ALIGNMENT_CENTER
	low.add_child(bag)
	var keys := words("WASD move   Shift run   E use   Click hit   Q change tool   C craft   B body   1 2 3 eat   Esc menu", 13, low)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_theme_constant_override("outline_size", 5)
	keys.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))

	frame.theme = UI.theme()
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	frame.hide()
	game.add_child(frame)
	big.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	big.add_theme_font_size_override("font_size", 34)
	game.add_child(big)
	notes.position = Vector2(18, 240)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(notes)

func _build_pause() -> void:
	var p := PanelContainer.new()
	pause.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	words("Menu", 24, v)
	pause_note.add_theme_font_size_override("font_size", 14)
	v.add_child(pause_note)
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
	close_screen()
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

func typing() -> bool:
	return pause.visible or get_viewport().gui_get_focus_owner() is LineEdit

# ------------------------------------------------------------ screens: windows the modules put up
## Registers a window, once, from begin() of your module: main.hud.add_screen(name, what).
## what: {"title": "Map", "key": KEY_M, "build": func() -> Control, "refresh": func(c: Control) -> void (optional, twice a second and on change)}
## Only one is open at a time. The frame, title, closing, sizes and position are done here.
var screens := {}
var open := ""
var frame := PanelContainer.new()
var inside: Control
var again := 0.0

func add_screen(name: String, what: Dictionary) -> void: screens[name] = what

func toggle_screen(name: String) -> void:
	var was := open
	close_screen()
	if was == name or not screens.has(name): return
	craft.hide()
	body.hide()
	open = name
	inside = screens[name].build.call()
	frame.add_child(UI.column([UI.text(screens[name].title, "title"), inside], 12))
	frame.show()
	update_screen()

func close_screen() -> void:
	open = ""
	inside = null
	frame.hide()
	for n in frame.get_children(): n.queue_free()

func update_screen() -> void:
	if open != "" and screens[open].has("refresh"): screens[open].refresh.call(inside)

func press(code: Key) -> bool:
	if code == KEY_ESCAPE and open != "":
		close_screen()
		return true
	if pause.visible: return false
	for k: String in screens:
		if screens[k].get("key", KEY_NONE) == code:
			toggle_screen(k)
			return true
	return false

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

func note(text: String) -> void:
	var l := words(text, 16, notes)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	if notes.get_child_count() > 7: notes.get_child(0).queue_free()
	var t := l.create_tween()
	t.tween_interval(3.0)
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

func refresh() -> void:
	if main.me == null: return
	var have: Dictionary = main.me.bag
	var now: String = str(have) + main.me.hold
	if now == shown: return
	shown = now
	for r: String in recipes: recipes[r].disabled = not Items.can_make(r, have)
	for n in bag.get_children(): n.queue_free()
	for k: String in Items.ORDER:
		if have.get(k, 0) <= 0: continue
		var tool := Items.TOOLS.has(k)
		var b := button(Items.NAMES[k] + ("" if tool else "  %d" % have[k]), func() -> void:
			if Items.FOOD.has(k): main.ask("eat", k)
			elif tool: main.hold("" if main.me.hold == k else k), bag)
		b.add_theme_font_size_override("font_size", 14)
		if tool and main.me.hold == k: b.add_theme_stylebox_override("normal", box(Color(0.62, 0.42, 0.20), 8))

func _process(_dt: float) -> void:
	if main.me == null or not main.playing: return
	again -= _dt
	if again <= 0.0:
		again = 0.5
		update_screen()
	bars["Health"].value = main.me.hp
	var b: Body = main.me.body
	bars["Stamina"].max_value = main.most_breath(main.me)
	bars["Stamina"].value = main.me.wind
	bars["Energy"].value = b.energy / Body.STORE_ABOVE * 100.0
	bars["Protein"].value = b.protein
	bars["Water"].value = b.water
	if body.visible: show_body()
	var minutes := int(main.clock * 1440.0)
	time.text = "Day %d   %02d:%02d" % [main.days, minutes / 60, minutes % 60]
	tip.text = "" if main.hint == "" else "E   " + main.hint
	ways.text = main.ways()
	ways.visible = ways.text != ""
	big.text = "You died. You wake up in a moment, where you last made a campfire." if main.me.dead else ""
	refresh()
