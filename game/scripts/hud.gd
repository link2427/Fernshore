class_name Hud extends CanvasLayer
## Everything between the player and the game: the start and pause menus, the windows the modules put up, and the signs while playing (ui/play.gd).

const INK := UI.INK
const PAPER := UI.PAPER

var main: Node2D
var menu := CenterContainer.new()
var game: HudPlay
var pause := CenterContainer.new()
var name_box := LineEdit.new()
var address := LineEdit.new()
var status := Label.new()
var kept := VBoxContainer.new()
var pause_note := Label.new()
var settings := ConfigFile.new()
var top := Control.new()                # dialogs, menus and wheels
var ui_scale := 1.0                     # chosen in the settings; the size of the screen is taken care of apart from this
var target := {}                        # what E would do now, from main.in_reach

func _ready() -> void:
	layer = 10
	settings.load(Saves.dir + "/settings.cfg")
	ui_scale = settings.get_value("look", "scale", 1.0)
	game = HudPlay.new(self)
	for c: Control in [game, menu, pause, top]:
		c.theme = UI.theme()
		add_child(c)
	menu.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.above = top
	get_viewport().size_changed.connect(_fit)
	_fit()
	_build_menu()
	_build_pause()
	show_menu()

## On a big screen everything may be somewhat smaller than on a small one, and still be easy to read
func _fit() -> void:
	var real := float(get_window().size.y) if DisplayServer.get_name() != "headless" else 720.0
	var s := clampf(ui_scale * clampf(pow(720.0 / maxf(real, 360.0), 0.32), 0.70, 1.0), 0.5, 2.0)
	scale = Vector2(s, s)
	for c: Control in [game, menu, pause, top]:
		c.position = Vector2.ZERO
		c.size = get_viewport().get_visible_rect().size / s

func set_ui_scale(s: float) -> void:
	ui_scale = clampf(s, 0.7, 1.5)
	keep("look", "scale", ui_scale)
	_fit()

## Remembers a setting on this computer
func keep(group: String, key: String, value: Variant) -> void:
	settings.set_value(group, key, value)
	DirAccess.make_dir_recursive_absolute(Saves.dir)
	settings.save(Saves.dir + "/settings.cfg")

func box(c: Color, pad: int) -> StyleBoxFlat: return UI.box(c, pad)

func words(text: String, size := 16, to: Node = null) -> Label:
	var l := UI.text(text, "huge" if size >= 36 else "title" if size >= 22 else "heading" if size >= 18 else "body" if size >= 15 else "small")
	if to: to.add_child(l)
	return l

func button(text: String, act: Callable, to: Node) -> Button:
	var b := UI.button(text, act)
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

func _build_pause() -> void:
	var p := PanelContainer.new()
	pause.add_child(p)
	p.custom_minimum_size.x = 280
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
	close_screen()
	for n in top.get_children(): n.queue_free()
	UIBasic.fill_in(self)
	game.start()
	game.show()
	var mine := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.split(".").size() == 4 and int(a.split(".")[1]) in range(16, 32)): mine.append(a)
	pause_note.text = " or ".join(mine)
	pause_note.visible = main.hosting and not mine.is_empty()
	refresh()

func typing() -> bool:
	return pause.visible or top.get_child_count() > 0 or get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit

# ------------------------------------------------------------ screens: windows the modules put up
## Registers a window, once, from begin() of your module: main.hud.add_screen(name, what).
## what: {"title": "Map", "key": KEY_M, "build": func() -> Control, "refresh": func(c: Control) -> void (optional, twice a second and on change),
##        "sign": a sign before the title (optional), "closed": func() (optional), "bare": true for no frame at all (optional)}
## Only one is open at a time. The frame, title, closing, sizes and position are done here.
var screens := {}
var open := ""
var frame: Control                      # the window that is open
var inside: Control
var again := 0.0

func add_screen(name: String, what: Dictionary) -> void: screens[name] = what

func toggle_screen(name: String) -> void:
	var was := open
	close_screen()
	if was == name or not screens.has(name): return
	var s: Dictionary = screens[name]
	open = name
	inside = s.build.call()
	if s.get("bare", false):
		frame = inside
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	else:
		var most := game.size - Vector2(80, 170)
		game.window.add_child(inside)      # its size is only known when it is filled in and has the theme of the window
		update_screen()
		var need := inside.get_combined_minimum_size()
		game.window.remove_child(inside)
		var kid := inside
		if need.y > most.y:
			kid = UI.scroll(inside, most.y)
			kid.custom_minimum_size.x = minf(need.x + 14.0, most.x)
		frame = UIFrame.new(s.title, kid, close_screen, s.get("sign", ""))
	game.window.add_child(frame)
	update_screen()
	(func() -> void: if is_instance_valid(frame): UI.appear(frame)).call_deferred()      # it may be closed again by then
	UI.sound("open")

func close_screen() -> void:
	if open == "": return
	var s: Dictionary = screens.get(open, {})
	open = ""
	inside = null
	if is_instance_valid(frame): frame.queue_free()
	frame = null
	get_viewport().gui_release_focus()
	if s.has("closed"): s.closed.call()

func update_screen() -> void:
	if open != "" and is_instance_valid(inside) and screens[open].has("refresh"): screens[open].refresh.call(inside)

func press(code: Key) -> bool:
	if code == KEY_ESCAPE and open != "":
		close_screen()
		return true
	if pause.visible: return false
	for k: String in screens:
		if screens[k].get("key", KEY_NONE) == code:
			toggle_screen(k)
			return true
	if code == KEY_TAB:
		game.tool_wheel()
		return true
	return false

func toggle_craft() -> void: toggle_screen("craft")
func toggle_body() -> void: toggle_screen("health")

func toggle_pause() -> void:
	if open != "" and not pause.visible: close_screen()
	else:
		pause.visible = not pause.visible
		get_viewport().gui_release_focus()

## A round meter beside health and water: value() gives 0 to 1; it shows while the value is under `fine`
func add_meter(name: String, sign_of: String, color: Color, value: Callable, fine := 0.6) -> void: game.add_meter(name, sign_of, color, value, fine)

func note(text: String) -> void: game.toasts.say(text)

func pop(at: Vector2, text: String, c: Color) -> void:
	if main.me and main.me.position.distance_to(at) > 1200.0: return
	var l := UI.text(text, "world", c)
	l.add_theme_font_size_override("font_size", 17)
	l.position = at + Vector2(randf_range(-14, 4), -66)
	l.z_index = 50
	main.entities.add_child(l)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(1.5, 1.5)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "scale", Vector2(0.85, 0.85), 0.16).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "position:y", l.position.y - 30.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	t.chain().tween_callback(l.queue_free)

## What the player has or knows has changed
func refresh() -> void:
	if main.me == null: return
	game.refresh()
	update_screen()

func quick(n: int) -> void: game.quick(n)

func _process(dt: float) -> void:
	if main.me == null or not main.playing: return
	again -= dt
	if again <= 0.0:
		again = 0.5
		update_screen()
