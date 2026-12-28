class_name GameMenu extends Control
## The start menu and, over the game, the pause screen. One page at a time, on the left; the island behind it.

const WIDE := 400.0

var main: Node2D
var paused := false            # over a running game: no picture behind it, other pages
var page := "home"
var picture := TextureRect.new()
var shade := TextureRect.new()
var panel := PanelContainer.new()
var status := UI.text("", "small", UI.WARN)
var name_box := UI.entry("")
var making := {"name": "", "mode": "standard", "seed": "", "set": {}}
var address_open := false
var sure := 0                  # the island about to be deleted
var asked := {}                # friends who were just invited
var drift := 0.0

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
	fade.colors = PackedColorArray([Color(0.02, 0.035, 0.035, 0.88), Color(0.02, 0.035, 0.035, 0.45), Color(0.02, 0.035, 0.035, 0.45 if paused else 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = fade
	shade.texture = t
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for c: Control in [picture, shade]:
		c.set_anchors_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	panel.offset_left = 72.0
	panel.grow_vertical = GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(panel)
	name_box.max_length = 16
	name_box.text = Prefs.get_it("name")
	if name_box.text == "": name_box.text = main.mod.net.my_name().left(16) if main.mod.net.works() else "Player"
	name_box.text_changed.connect(func(_t: String) -> void: Prefs.set_it("name", who()))
	main.mod.net.changed.connect(func() -> void: if is_visible_in_tree() and page in ["join", "invite"]: open(page))

func _process(dt: float) -> void:
	if not is_visible_in_tree() or picture.texture == null: return
	drift += dt
	picture.pivot_offset = size * 0.5
	picture.scale = Vector2.ONE * (1.07 + 0.03 * sin(drift * 0.05))
	picture.position = Vector2(cos(drift * 0.037), sin(drift * 0.029)) * 18.0

func who() -> String:
	var n := name_box.text.strip_edges()
	return n if n != "" else "Player"

func open(what: String) -> void:
	var leaving_editor := page in ["appearance", "guide"]
	page = what
	for n in panel.get_children():
		for keep: Control in [status, name_box]: if n.is_ancestor_of(keep): keep.get_parent().remove_child(keep)
		panel.remove_child(n)
		n.queue_free()
	if what in ["appearance", "guide"]:
		panel.set_anchors_and_offsets_preset(PRESET_CENTER)
		panel.grow_horizontal = GROW_DIRECTION_BOTH
		var close := _go("home")
		if what == "guide": panel.add_child(UI.frame("Cretaceous field guide", UIFieldGuide.new(main), close, "journal"))
		else: panel.add_child(UI.frame("Appearance", UIAppearance.new(main, close), close, "friend"))
		panel.reset_size()
		return
	if leaving_editor:
		panel.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
		panel.offset_left = 72.0
		panel.grow_horizontal = GROW_DIRECTION_END
	var kids: Array = {"home": _home, "new": _new, "islands": _islands, "join": _join, "settings": _settings, "pause": _pause, "invite": _invite}[what].call()
	kids.append(status)
	var c := UI.column(kids, 10)
	c.custom_minimum_size.x = WIDE
	panel.add_child(c)
	panel.reset_size()

func _big(words: String, act: Callable, style := "quiet") -> Button:
	var b := UI.button(words, act, style)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(260, 44)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return b

func _go(what: String) -> Callable: return func() -> void:
	status.text = ""
	sure = 0
	open(what)

func _back() -> Button: return _big("Back", _go("pause" if paused else "home"))

# ------------------------------------------------------------ pages
func _home() -> Array:
	var kids := [UI.text("Fernshore", "title")]
	var all := Saves.all()
	if not all.is_empty():
		var i: Dictionary = all[0]
		kids.append(_big("Continue", func() -> void: play(i.n), "main"))
		kids.append(UI.text("%s, day %d" % [i.name, i.days], "small", UI.QUIET))
	kids.append(_big("New island", _go("new"), "quiet" if not all.is_empty() else "main"))
	if not all.is_empty(): kids.append(_big("Islands", _go("islands")))
	var books := UI.row([_big("Appearance", _go("appearance")), _big("Field guide", _go("guide"))])
	for b: Button in books.get_children(): b.custom_minimum_size.x = 126
	kids.append_array([_big("Join", _go("join")), books, _big("Settings", _go("settings")), _big("Quit", func() -> void: get_tree().quit())])
	if not main.mod.net.invites.is_empty(): kids.insert(1, _invites())
	return kids

func _unhandled_input(e: InputEvent) -> void:
	if page in ["appearance", "guide"] and is_visible_in_tree() and e.is_action_pressed("ui_cancel"):
		open("home")
		get_viewport().set_input_as_handled()

func _new() -> Array:
	var name := UI.entry(making.name, "Island %d" % Saves.free_number())
	name.max_length = 24
	name.text_changed.connect(func(t: String) -> void: making.name = t)
	var seed_box := UI.entry(making.seed, "Random")
	seed_box.max_length = 12
	seed_box.text_changed.connect(func(t: String) -> void: making.seed = t)
	for e: LineEdit in [name, seed_box]: e.custom_minimum_size.x = 210.0
	var modes: Array = Rules.MODES.keys()
	var kids := [UI.text("New island", "title"), UI.field("Name", name), UI.field("Seed", seed_box),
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
	_start("Making the island", n, 0, {"name": making.name.strip_edges(), "mode": making.mode, "set": making.set})
	making = {"name": "", "mode": "standard", "seed": "", "set": {}}

func play(n: int) -> void: _start("Opening the island", 0, n, {})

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
	return [UI.text("Islands", "title"), list, _back()]

func _invites() -> Control:
	var rows := []
	for l: int in main.mod.net.invites: rows.append(UI.card(UI.field(main.mod.net.invites[l] + " invites you", UI.button("Join", func() -> void: main.mod.net.join_lobby(l), "main"))))
	return UI.column(rows)

func _join() -> Array:
	var kids := [UI.text("Join", "title")]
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

func _settings() -> Array:
	name_box.custom_minimum_size.x = 210.0
	name_box.editable = not paused
	var kids := [UI.text("Settings", "title"), UI.field("Name", name_box)]
	for b: String in Prefs.BUSES: kids.append(UI.field(b, _slide(b, 0.0, 1.0)))
	kids.append_array([UI.field("Fullscreen", UI.toggle(Prefs.get_it("full"), func(on: bool) -> void: Prefs.set_it("full", on))),
		UI.field("Vertical sync", UI.toggle(Prefs.get_it("vsync"), func(on: bool) -> void: Prefs.set_it("vsync", on))),
		UI.field("Interface size", UI.choice(["75%", "100%", "125%", "150%"], clampi(roundi((Prefs.get_it("scale") - 0.75) * 4.0), 0, 3), func(i: int) -> void: Prefs.set_it("scale", 0.75 + i * 0.25))),
		UI.field("Screen shake", _slide("shake", 0.0, 1.0)), _back()])
	return kids

func _slide(what: String, least: float, most: float) -> HSlider: return UI.slider(Prefs.get_it(what), least, most, func(v: float) -> void: Prefs.set_it(what, v))

func _pause() -> Array:
	var kids := [UI.text(main.island_name if main.island_name != "" else "Fernshore", "title"), _big("Resume", func() -> void: hide(), "main"), _big("Invite", _go("invite")), _big("Settings", _go("settings")),
		_big("Leave", func() -> void: main.stop()), _big("Quit", func() -> void:
			main.save()
			get_tree().quit())]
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
