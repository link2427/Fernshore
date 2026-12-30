class_name GameMenu extends Control
## The start menu and, over the game, the pause screen. One page at a time, on the left; the island behind it.

const WIDE := 400.0

var main: Node2D
var paused := false            # over a running game: no picture behind it, other pages
var page := "home"
var picture := TextureRect.new()
var shade := TextureRect.new()
var panel := PanelContainer.new()
var area := ScrollContainer.new()
var body: VBoxContainer
var hero := Control.new()
var status := UI.text("", "small", UI.WARN)
var name_box := UI.entry("")
var making := {"name": "", "mode": "standard", "seed": "", "set": {}}
var address_open := false
var sure := 0                  # the island about to be deleted
var asked := {}                # friends who were just invited
var drift := 0.0
var return_page := "home"
var unclaimed := {}
var confirm_id := ""

func _init(m: Node2D, over := false) -> void:
	main = m
	paused = over
	theme = UI.theme()
	# Hud._fit sizes this control in scaled viewport coordinates.

func _ready() -> void:
	if not paused and ResourceLoader.exists("res://art/menu_back.webp"): picture.texture = load("res://art/menu_back.webp")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color("051611f5"), Color("061812a0"), Color(0.02, 0.035, 0.035, 0.45 if paused else 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = fade
	shade.texture = t
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for c: Control in [picture, shade]:
		c.set_anchors_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	hero.mouse_filter = MOUSE_FILTER_IGNORE
	hero.set_anchors_preset(PRESET_FULL_RECT)
	hero.draw.connect(_decoration)
	add_child(hero)
	add_child(panel)
	panel.add_child(area)
	area.follow_focus = true
	resized.connect(_layout)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 300.0
	status.hide()
	status.minimum_size_changed.connect(func() -> void: status.visible = status.text != "")
	name_box.max_length = 16
	name_box.text = Prefs.get_it("name")
	if name_box.text == "": name_box.text = main.mod.net.my_name().left(16) if main.mod.net.works() else "Player"
	name_box.text_changed.connect(func(_t: String) -> void: Prefs.set_it("name", who()))
	main.mod.net.changed.connect(func() -> void: if is_visible_in_tree() and page in ["join", "invite"]: open(page))

## Small decorative impressions, like the edge of a printed chart.
func _decoration() -> void:
	if page != "home": return
	var c := Color(UI.FIRE, 0.55)
	var x := maxf(12, size.x * 0.035)
	# Ferns in the margins, under the page rule.
	var foot := Vector2(0.0, size.y + 12)
	var spread := clampf(size.y * 0.27, 125, 265)
	UILook.fern(hero, foot, foot + Vector2(spread, -spread * 0.53), -21, Color(UI.FIRE, 0.39), 17)
	UILook.fern(hero, foot, foot + Vector2(77, -spread), -26, Color(UI.GOOD, 0.42), 15)
	UILook.fern(hero, foot + Vector2(54, 2), foot + Vector2(spread * 1.42, -42), -7, Color(UI.INK, 0.24), 15)
	hero.draw_line(Vector2(x, 0), Vector2(x, size.y), Color(c, 0.22))
	for n in ceili(size.y / 18):
		var span := 8.0 if n % 5 == 0 else 3.0
		hero.draw_line(Vector2(x - span, n * 18 + 5), Vector2(x, n * 18 + 5), c)
	var at := Vector2(size.x - 66, size.y - 66)
	UILook.rose(hero, at, 27, Color(UI.INK, 0.58))
	hero.draw_arc(at, 31, 0, TAU, 64, Color(UI.INK, 0.22), 1.0, true)

func _layout() -> void:
	if not is_instance_valid(body) or size.x < 40.0: return
	var editor := page in ["appearance","guide"]
	var inset := Vector2(clampf(size.x * 0.084, 24, 162), 20)
	if editor: inset = Vector2(12,12)
	var border := Vector2.ZERO if page == "home" or editor else Vector2(44, 44)
	var room := (size - inset * 2 - border).floor()
	var need := body.get_combined_minimum_size()
	if need.y > room.y: need.x += 12
	area.custom_minimum_size = need.min(room).ceil()
	panel.reset_size()
	panel.position = ((size-panel.size)*.5 if editor else Vector2(inset.x, (size.y - panel.size.y) * 0.5)).round()
	hero.queue_redraw()

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	status.visible = not status.text.is_empty()
	if picture.texture == null: return
	drift += dt
	picture.pivot_offset = size * 0.5
	picture.scale = Vector2.ONE * (1.07 + 0.03 * sin(drift * 0.05))
	picture.position = Vector2(cos(drift * 0.037), sin(drift * 0.029)) * 18.0

func who() -> String:
	var n := name_box.text.strip_edges()
	return n if n != "" else "Player"

func open(what: String) -> void:
	if what in ["appearance", "guide"]: return_page = "join" if page == "join" else "home"
	page = what
	for n in area.get_children():
		for keep: Control in [status, name_box]: if n.is_ancestor_of(keep): keep.get_parent().remove_child(keep)
		area.remove_child(n)
		n.queue_free()
	var editor := page in ["appearance","guide"]
	var kids: Array = []
	if editor:
		var close := _go(return_page)
		if what == "guide": kids.append(UI.frame("Cretaceous field guide", UIFieldGuide.new(main), close, "journal"))
		else: kids.append(UI.frame("Appearance", UIAppearance.new(main, close), close, "friend"))
	else:
		kids = {"home": _home, "new": _new, "islands": _islands, "join": _join, "legacy": _legacy, "settings": _settings, "pause": _pause, "invite": _invite}[what].call()
		kids.append(status)
		if page != "home": kids.insert(1, UI.line())
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if page == "home" or editor else UILook.shadowed(UILook.box(UILook.PAPER, 22, 6, UILook.EDGE)))
	body = UI.column(kids, 10)
	body.custom_minimum_size.x = WIDE
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	area.add_child(body)
	area.scroll_vertical = 0
	body.minimum_size_changed.connect(_layout)
	_layout()
	UI.appear(body, 0.99)

func _big(words: String, act: Callable, style := "quiet") -> Button:
	var b := UI.button(words, act, style)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(288 if page in ["home", "pause"] else 244, 45)
	var mark: String = {"Continue": "play", "Resume": "play", "Worlds": "map", "New world": "plus", "Join": "friends", "Invite": "friend", "Settings": "settings", "Back": "left", "Quit": "exit", "Leave": "exit", "Create": "flag"}.get(words, "")
	if mark != "": b.icon = UI.small_icon(mark, 18)
	b.add_theme_constant_override("h_separation", 14)
	b.add_theme_font_size_override("font_size", 17)
	if page == "home" and style == "quiet":
		b.add_theme_stylebox_override("normal", UILook.wide(UILook.box(Color("0a1b17c0"), 6, 4, Color(UI.INK, 0.15)), 16, 8))
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return b

func _go(what: String) -> Callable: return func() -> void:
	status.text = ""
	sure = 0
	open(what)

func _back() -> Button: return _big("Back", _go("pause" if paused else "home"))

# ------------------------------------------------------------ pages
func _home() -> Array:
	var title := UI.text("Fernshore", "huge")
	title.add_theme_font_size_override("font_size", 66)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(290, 27)
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		rule.draw_line(Vector2(0, 8), Vector2(124, 8), UI.FIRE)
		UILook.rose(rule, Vector2(144, 8), 12, UI.FIRE)
		rule.draw_line(Vector2(164, 8), Vector2(288, 8), UI.FIRE))
	var kids := [title, rule]
	var all := Saves.all()
	if not all.is_empty():
		var i: Dictionary = all[0]
		kids.append(_big("Continue", func() -> void: play(i.n), "main"))
		kids.append(UI.text("%s    ·    Day %d" % [i.name, i.days], "small", UI.INK))
	kids.append(_big("New world", _go("new"), "quiet" if not all.is_empty() else "main"))
	if not all.is_empty(): kids.append(_big("Worlds", _go("islands")))
	var books := UI.row([_big("Appearance", _go("appearance")), _big("Field guide", _go("guide"))])
	for b: Button in books.get_children(): b.custom_minimum_size.x = 126
	kids.append_array([_big("Join", _go("join")), books, _big("Settings", _go("settings")), _big("Quit", main.request_quit)])
	if not main.mod.net.invites.is_empty(): kids.insert(1, _invites())
	return kids

func _unhandled_input(e: InputEvent) -> void:
	if page in ["appearance", "guide"] and is_visible_in_tree() and e.is_action_pressed("ui_cancel"):
		open(return_page)
		get_viewport().set_input_as_handled()
	elif page == "legacy" and is_visible_in_tree() and e.is_action_pressed("ui_cancel"):
		_cancel_legacy()
		get_viewport().set_input_as_handled()

func _new() -> Array:
	var name := UI.entry(making.name, "World %d" % Saves.free_number())
	name.max_length = 24
	name.text_changed.connect(func(t: String) -> void: making.name = t)
	var seed_box := UI.entry(making.seed, "Random")
	seed_box.max_length = 12
	seed_box.text_changed.connect(func(t: String) -> void: making.seed = t)
	for e: LineEdit in [name, seed_box]: e.custom_minimum_size.x = 210.0
	var modes: Array = Rules.MODES.keys()
	var kids := [UI.text("New world", "title"), UI.field("Name", name), UI.field("Seed", seed_box),
		UI.field("Mode", UI.choice(modes.map(func(k: String) -> String: return k.capitalize()), modes.find(making.mode), func(i: int) -> void:
			making.mode = modes[i]
			making.set = Rules.MODES[modes[i]].duplicate()
			open("new")))]
	var set_to: Dictionary = making.set if making.mode == "custom" and not making.set.is_empty() else Rules.MODES[making.mode]
	for k: String in ["danger", "hunger", "injury", "weather", "growth"]:
		if making.mode == "custom":
			var n := UI.text("%d%%" % roundi(set_to[k] * 100.0), "small")
			n.custom_minimum_size.x = 44.0
			kids.append(UI.field(k.capitalize(), UI.row([UI.slider(set_to[k], 0.0, 2.0, func(v: float) -> void:
				making.set[k] = v
				n.text = "%d%%" % roundi(v * 100.0)), n])))
		else: kids.append(UI.field(k.capitalize(), UI.bar(set_to[k], 2.0, UI.GOOD if set_to[k] < 1.0 or k == "growth" else UI.WARN if set_to[k] <= 1.0 else UI.BAD)))
	if making.mode == "custom": kids.append(UI.field("One life", UI.toggle(set_to.permadeath, func(on: bool) -> void: making.set["permadeath"] = on)))
	else: kids.append(UI.field("One life", UI.text("Yes" if set_to.permadeath else "No", "body", UI.BAD if set_to.permadeath else UI.INK)))
	kids.append(UI.row([_big("Create", _create, "main"), UI.button("Back", _go("home"), "quiet")]))
	return kids

func _create() -> void:
	var s: String = making.seed.strip_edges()
	var n := 0 if s == "" else s.to_int() if s.is_valid_int() and s.to_int() > 0 else absi(hash(s)) % 999999999 + 1
	_start("Making the world", n, 0, {"name": making.name.strip_edges(), "mode": making.mode, "set": making.set})
	making = {"name": "", "mode": "standard", "seed": "", "set": {}}

func play(n: int) -> void: _start("Opening the world", 0, n, {})

func _start(words: String, seed_of: int, saved: int, how: Dictionary) -> void:
	status.text = words
	Prefs.set_it("name", who())
	await get_tree().process_frame
	await get_tree().process_frame
	main.host_game(who(), seed_of, saved, how)

static func ago(at: int) -> String:
	var m := int(Time.get_unix_time_from_system() - at) / 60
	if m < 1: return "just now"
	if m < 60: return "%d min ago" % m
	if m < 60 * 24: return "%d h ago" % (m / 60)
	return "%d days ago" % (m / 1440) if m >= 2880 else "yesterday"

func _islands() -> Array:
	var rows := []
	for i in Saves.all():
		var facts := ["Day %d" % i.days, i.mode.capitalize()] + Array(i.friends) + [ago(i.at)]
		var text := UI.column([UI.text(i.name, "heading"), UI.text("   ".join(PackedStringArray(facts)), "small", UI.QUIET)], 2)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		var kids := [text]
		if sure == i.n:
			kids.append(UI.button("Delete for good", func() -> void:
				Saves.erase(i.n)
				sure = 0
				open("islands" if not Saves.all().is_empty() else "home"), "danger"))
			kids.append(UI.button("Keep", func() -> void:
				sure = 0
				open("islands"), "quiet"))
		else:
			kids.append(UI.button("Play", func() -> void: play(i.n), "main"))
			kids.append(UI.button("Delete", func() -> void:
				sure = i.n
				open("islands"), "quiet"))
		var line := UI.row(kids)
		for b: Control in kids.slice(1): b.size_flags_vertical = SIZE_SHRINK_CENTER
		rows.append(UI.card(line))
	var list := UI.scroll(UI.column(rows), minf(420.0, rows.size() * 74.0 + 4.0))
	list.custom_minimum_size.x = 540.0
	return [UI.text("Worlds", "title"), list, _back()]

func _invites() -> Control:
	var rows := []
	for l: int in main.mod.net.invites: rows.append(UI.card(UI.field(main.mod.net.invites[l] + " invites you", UI.button("Join", func() -> void: main.mod.net.join_lobby(l), "main"))))
	return UI.column(rows)

func _join() -> Array:
	var kids := [UI.text("Join", "title"),_survivor()]
	var net: Net = main.mod.net
	if not net.invites.is_empty(): kids.append(_invites())
	if not net.works(): kids.append(UI.text("Steam is not running", "body", UI.QUIET))
	else:
		var rows := []
		for f: Dictionary in net.friends():
			if f.lobby == 0: continue
			rows.append(UI.card(UI.field("%s   %s, day %s" % [f.name, f.island, f.day], UI.button("Join", func() -> void: net.join_lobby(f.lobby), "main"))))
		if rows.is_empty(): kids.append(UI.text("No friends playing", "body", UI.QUIET))
		else: kids.append(UI.scroll(UI.column(rows), minf(330.0, rows.size() * 64.0)))
	if address_open or not net.works():
		var box := UI.entry(Prefs.get_it("address"), "192.168.1.20")
		box.custom_minimum_size.x = 210.0
		var act := func() -> void:
			var a := box.text.strip_edges()
			if a == "": return
			Prefs.set_it("address", a)
			Prefs.set_it("name", who())
			status.text = "Connecting"
			main.join_game(who(), a)
		box.text_submitted.connect(func(_t: String) -> void: act.call())
		kids.append_array([UI.text("Local network", "heading"), UI.row([box, UI.button("Join", act)])])
	else: kids.append(_big("Local network", func() -> void:
		address_open = true
		open("join")))
	kids.append(_back())
	return kids

## Render the selected survivor with the same rig and preferences as the
## appearance editor. Changing a display name never changes the profile.
func _survivor() -> Control:
	var actor := Actor.new()
	actor.local = true
	actor.portrait = true
	actor.close_up = true
	actor.bust = true
	actor.title = who()
	actor.body = Body.new()
	actor.traits = {"look":UIAppearance.chosen(main.hud),"beard":4}
	actor.position = Vector2(96,96)
	actor.goal = actor.position
	actor.scale = Vector2.ONE * (192./55.)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(192,192)
	viewport.transparent_bg = true
	viewport.add_child(actor)
	var face := TextureRect.new()
	face.custom_minimum_size = Vector2(88,88)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.add_child(viewport)
	face.texture = viewport.get_texture()
	var labels := UI.column([UI.text("Joining as","small",UI.QUIET), UI.text(who(),"heading")],3)
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	labels.size_flags_vertical = SIZE_SHRINK_CENTER
	var edit := UI.button("Edit",_go("appearance"),"quiet")
	edit.tooltip_text = "Change name and appearance"
	edit.size_flags_vertical = SIZE_SHRINK_CENTER
	return UI.card(UI.row([face,labels,edit]))

func legacy(choices: Dictionary) -> void:
	if not main.joining: return
	unclaimed = choices.duplicate()
	confirm_id = ""
	main.characters.choosing = true
	status.text = ""
	open("legacy")

func _legacy() -> Array:
	var kids := [UI.text("Choose a survivor","title")]
	if confirm_id != "":
		var fresh: bool = confirm_id == main.characters.NEW
		var prompt := "Start as %s with no old gear or skills? The older survivors will stay available for other players. You can only choose once in this world." % who()
		if not fresh: prompt = "Keep %s’s gear, skills, animals and journal as %s? This choice is permanent in this world." % [unclaimed[confirm_id],who()]
		kids.append(UI.prose(prompt,UI.INK,WIDE-16))
		kids.append(UI.row([UI.button("Start fresh" if fresh else "Claim survivor",_confirm_legacy.bind(confirm_id),"main"),UI.button("Back",_review_legacy.bind(""),"quiet")]))
		return kids
	kids.append(UI.prose("This world has survivors from an older save. Claim your original name once or start fresh as %s." % who(), UI.INK,WIDE-16))
	var rows := []
	for id: String in unclaimed:
		rows.append(UI.card(UI.field(unclaimed[id], UI.button("Choose",_review_legacy.bind(id),"quiet"))))
	kids.append(UI.scroll(UI.column(rows), minf(244.,rows.size()*68.)))
	kids.append(UI.row([UI.button("Start fresh",_review_legacy.bind(main.characters.NEW)),UI.button("Cancel",_cancel_legacy,"quiet")]))
	return kids

func _review_legacy(id: String) -> void:
	confirm_id = id
	open("legacy")

func _confirm_legacy(id: String) -> void:
	if not main.characters.choosing or not main.joining: return
	main.characters.claim = id
	main.characters.choosing = false
	status.text = "Joining as " + who()
	main.send_profile()

func _cancel_legacy() -> void:
	main.characters.choosing = false
	main.stop()

func _settings() -> Array:
	name_box.custom_minimum_size.x = 210.0
	name_box.editable = not paused
	var kids := [UI.text("Settings", "title"), UI.field("Name", name_box)]
	for b: String in Prefs.BUSES: kids.append(UI.field(b, _slide(b, 0.0, 1.0)))
	kids.append_array([UI.field("Fullscreen", UI.toggle(Prefs.get_it("full"), func(on: bool) -> void: Prefs.set_it("full", on))),
		UI.field("Vertical sync", UI.toggle(Prefs.get_it("vsync"), func(on: bool) -> void: Prefs.set_it("vsync", on))),
		UI.field("Interface size", UI.choice(["75%", "100%", "125%", "150%"], clampi(roundi((Prefs.get_it("scale") - 0.75) * 4.0), 0, 3), func(i: int) -> void: Prefs.set_it("scale", 0.75 + i * 0.25))),
		UI.field("Screen shake", _slide("shake", 0.0, 1.0)),
		UI.field("Camera speed", _slide("turn", 0.3, 2.5)),
		UI.field("Invert camera", UI.toggle(Prefs.get_it("invert"), func(on: bool) -> void: Prefs.set_it("invert", on))),
		UI.field("Fog of war", UI.toggle(Prefs.get_it("fog"), func(on: bool) -> void: Prefs.set_it("fog", on))),
		UI.field("First camp guide", UI.toggle(Prefs.get_it("guide"), func(on: bool) -> void: Prefs.set_it("guide", on))),
		UI.field("Immersive view  ·  %s" % main.bindings.label(KEY_F2), UI.toggle(Prefs.get_it("immersive"), func(on: bool) -> void: Prefs.set_it("immersive", on))),
		UI.row([_back(), UI.button("Controls", func() -> void: main.bindings.open(), "main")])])
	return kids

func _slide(what: String, least: float, most: float) -> HSlider: return UI.slider(Prefs.get_it(what), least, most, func(v: float) -> void: Prefs.set_it(what, v))

func _pause() -> Array:
	var state := "Paused" if main.paused() else "Time is passing in co-op"
	var kids := [UI.text(main.island_name if main.island_name != "" else "Fernshore", "title"),
		UI.text("%s   ·   Day %d" % [state, main.days], "small", UI.FIRE),
		_big("Resume", func() -> void: main.hud.toggle_pause(), "main"), _big("Invite", _go("invite")), _big("Settings", _go("settings")),
		_big("Leave", func() -> void: main.stop()), _big("Quit", main.request_quit)]
	return kids

func _invite() -> Array:
	var net: Net = main.mod.net
	var kids := [UI.text("Invite", "title")]
	if net.works() and net.lobby != 0:
		var rows := []
		for f: Dictionary in net.friends():
			if f.lobby == net.lobby: continue
			var b := UI.button("Invited" if asked.has(f.id) else "Invite", func() -> void:
				if net.invite(f.id): asked[f.id] = true
				open("invite"))
			b.disabled = asked.has(f.id)
			rows.append(UI.field(f.name, b))
		if rows.is_empty(): kids.append(UI.text("No friends online", "body", UI.QUIET))
		else: kids.append(UI.scroll(UI.column(rows), minf(330.0, rows.size() * 46.0)))
		if net.overlay(): kids.append(_big("Open Steam", net.invite_in_steam))
	elif not net.works(): kids.append(UI.text("Steam is not running", "body", UI.QUIET))
	if main.hosting:
		kids.append(UI.text("Local network", "heading"))
		for a in net.addresses(): kids.append(UI.text(a, "body"))
		if net.addresses().is_empty(): kids.append(UI.text("No network", "body", UI.QUIET))
	kids.append(_back())
	return kids

func _exit_tree() -> void:
	for c: Control in [name_box, status]: if c.get_parent() == null: c.queue_free()      # not on the open page
