class_name Hud extends CanvasLayer
## Everything between the player and the game: the start and pause menus, the windows the modules put up, and the signs while playing (ui/play.gd).

const INK := UI.INK
const PAPER := UI.PAPER

var main: Node2D
var menu: GameMenu                      # the start menu (ui/menu.gd)
var game: HudPlay
var pause: GameMenu                     # the same, over the game
var status: Label
var name_box: LineEdit
var settings: ConfigFile:               # everything kept on this computer; see ui/prefs.gd
	get: return Prefs.file
var top := Control.new()                # dialogs, menus and wheels
var ui_scale := 1.0                     # chosen in the settings; the size of the screen is taken care of apart from this
var target := {}                        # what E would do now, from main.in_reach

func _ready() -> void:
	layer = 10
	Prefs.load_all()
	ui_scale = clampf(Prefs.get_it("scale"), 0.7, 1.5)
	Prefs.rescale = set_ui_scale
	Prefs.apply()
	game = HudPlay.new(self)
	menu = GameMenu.new(main)
	pause = GameMenu.new(main, true)
	status = menu.status
	name_box = menu.name_box
	for c: Control in [game, menu, pause, top]:
		c.theme = UI.theme()
		add_child(c)
	menu.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.above = top
	get_viewport().size_changed.connect(_fit)
	_fit()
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
	_fit()

## Remembers a setting on this computer
func keep(group: String, key: String, value: Variant) -> void:
	Prefs.store(group, key, value)

func box(c: Color, pad: int) -> StyleBoxFlat: return UI.box(c, pad)

func words(text: String, size := 16, to: Node = null) -> Label:
	var l := UI.text(text, "huge" if size >= 36 else "title" if size >= 22 else "heading" if size >= 18 else "body" if size >= 15 else "small")
	if to: to.add_child(l)
	return l

func button(text: String, act: Callable, to: Node) -> Button:
	var b := UI.button(text, act)
	to.add_child(b)
	return b

func who() -> String: return menu.who()
func say(words: String) -> void: menu.status.text = words


func show_menu(why := "") -> void:
	menu.show()
	game.hide()
	pause.hide()
	menu.open("home")
	status.text = why

func show_game() -> void:
	menu.hide()
	pause.hide()
	close_screen(false)
	for n in top.get_children(): n.queue_free()
	UIBasic.fill_in(self)
	game.start()
	game.show()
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
	close_screen(was == name or not screens.has(name))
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

func close_screen(audible := true) -> void:
	if open == "": return
	if audible: UI.sound("close")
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
		UI.sound("open" if pause.visible else "close")
		if pause.visible: pause.open("pause")
		else: get_viewport().gui_release_focus()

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
