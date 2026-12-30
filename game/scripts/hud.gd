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
var target := {}                        # what a click would do now, from labour.focus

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
	game.resized.connect(_measure)
	add_screen("controls", {"title": "Field controls", "key": KEY_F1, "build": func() -> Control: return game.controls(), "sign": "journal"})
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
	_measure()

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
	close_screen()
	for n in top.get_children(): n.queue_free()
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
	return open != "" or editing()

func editing() -> bool:
	var current := get_viewport().gui_get_focus_owner()
	return pause.visible or menu.visible or milestone() or top.get_child_count() > 0 or current is LineEdit or current is TextEdit

func milestone() -> bool:
	return main.mod.has("story") and is_instance_valid(main.mod.story.ending) and main.mod.story.ending.visible

func key_name(code: Key) -> String:
	return main.bindings.label(code)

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
var scroller: ScrollContainer

## Keep window chrome and close button in reach, including when a tab expands.
func _measure() -> void:
	if open.is_empty() or not is_instance_valid(scroller) or not is_instance_valid(inside): return
	var available := (game.size - Vector2(68, 118)).max(Vector2(140, 130))
	if inside.has_method("fit_book"): inside.fit_book(available)
	elif open == "map" and inside is BoxContainer:
		var atlas := inside.get_child(0) as BarkMap
		var rail := inside.get_child(1) as ScrollContainer
		atlas.custom_minimum_size = Vector2(clampf(available.x - 264, 360, 568), clampf(available.y - 2, 240, 435))
		rail.custom_minimum_size.y = atlas.custom_minimum_size.y
	var need := inside.get_combined_minimum_size()
	if need.y > available.y: need.x += 12
	if need.x > available.x: need.y += 12
	scroller.custom_minimum_size = need.min(available).ceil()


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
		scroller = ScrollContainer.new()
		scroller.follow_focus = true
		inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroller.add_child(inside)
		var sign_of: String = s.get("sign", {"bag": "bag", "craft": "craft", "health": "health", "build": "build", "map": "map", "journal": "journal", "reading": "journal"}.get(name, ""))
		frame = UIFrame.new(s.title, scroller, close_screen, sign_of)
		inside.minimum_size_changed.connect(_measure)
	game.window.add_child(frame)
	game.veil.show()
	game.toasts.hide()
	game.guide.hide()
	update_screen()
	_measure()
	(func() -> void: if is_instance_valid(frame): UI.appear(frame)).call_deferred()      # it may be closed again by then
	UI.sound("open")

func close_screen(audible := true) -> void:
	if open == "": return
	if audible: UI.sound("close")
	var s: Dictionary = screens.get(open, {})
	open = ""
	game.veil.hide()
	game.toasts.show()
	scroller = null
	if is_instance_valid(inside) and inside.minimum_size_changed.is_connected(_measure): inside.minimum_size_changed.disconnect(_measure)
	inside = null
	if is_instance_valid(frame): frame.queue_free()
	frame = null
	get_viewport().gui_release_focus()
	if s.has("closed"): s.closed.call()

func update_screen() -> void:
	if open != "" and is_instance_valid(inside) and screens[open].has("refresh"): screens[open].refresh.call(inside)
	if is_instance_valid(frame) and frame is UIFrame:
		# Announcements take precedence, then return to the live co-op status.
		if frame.fade and frame.fade.is_running(): return
		var online: bool = main.playing and main.players().size() > 1
		if online:
			frame.notice.text = "Live co-op   ·   Time is passing"
			frame.notice.modulate.a = 1.0
		if frame.notice.visible != online:
			frame.notice.visible = online
			frame.rule.queue_redraw()

func press(code: Key) -> bool:
	if code == KEY_NONE: return false
	if milestone():
		if code == KEY_ESCAPE: main.mod.story.ending.close()
		return true
	if code == KEY_ESCAPE and open != "":
		close_screen()
		return true
	if pause.visible: return false
	if code == KEY_F2:
		Prefs.set_it("immersive", not Prefs.get_it("immersive"))
		note("Immersive view  ·  %s to restore" % key_name(KEY_F2) if Prefs.get_it("immersive") else "Interface restored")
		return true
	for k: String in screens:
		if screens[k].get("key", KEY_NONE) == code:
			toggle_screen(k)
			return true
	if code == KEY_TAB and open == "":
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

func note(text: String) -> void:
	if is_instance_valid(frame) and frame is UIFrame: frame.announce(text)
	game.toasts.say(text)

func pop(at: Vector2, text: String, c: Color, height := 1.8) -> void:
	if main.me and main.me.position.distance_to(at) > 1200.0: return
	if not at.is_finite() or not game.visible: return
	var l := UI.text(text, "world", c)
	l.add_theme_font_size_override("font_size", 18)
	game.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size * 0.5
	var side := -1.0 if main.me and at.x < main.me.position.x else 1.0
	var drift := side * randf_range(14, 24)
	var float_up := func(age: float) -> void:
		if not is_instance_valid(main.me):
			l.hide()
			return
		var projected := game.on_screen(at, height) + Vector2(drift * (1.0 + age), -30.0 - 44.0 * sqrt(age))
		l.position = game.name_point(projected, l.size.x, false) - l.pivot_offset
		l.scale = Vector2.ONE * (0.95 + 0.50 * exp(-age * 14.0))
		l.modulate.a = 1.0 - smoothstep(0.48, 1.0, age)
		l.visible = open.is_empty() and not pause.visible and not Prefs.get_it("immersive")
	float_up.call(0.0)
	var t := l.create_tween()
	t.tween_method(float_up, 0.0, 1.0, 0.86)
	t.tween_callback(l.queue_free)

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
