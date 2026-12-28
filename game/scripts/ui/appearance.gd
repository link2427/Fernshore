class_name UIAppearance extends HBoxContainer
## The same editor before you set sail and on the island. Changes take effect immediately.

const PAGES := {
	"Body": ["frame", "height", "skin"],
	"Face": ["face", "brow", "nose", "lips", "detail", "eyes"],
	"Hair": ["hair", "tone", "whiskers"],
	"Outfit": ["outfit", "cloth", "trousers", "trim"],
	"Accents": ["earrings", "pendant", "paint", "dye"],
}
const TITLES := {"frame": "Build", "face": "Face shape", "brow": "Eyebrows", "detail": "Complexion", "eyes": "Eye colour",
	"tone": "Hair colour", "whiskers": "Facial hair", "cloth": "Fabric", "paint": "Face paint", "dye": "Pigment"}
const COLUMNS := {"frame": 3, "height": 3, "hair": 4, "outfit": 4}

var main: Node2D
var doll := Actor.new()
var look := {}
var history: Array[Dictionary] = []
var controls := {}
var tabs: TabContainer
var saved := UI.column([], 10)
var zoom: Button
var shadow := TextureRect.new()
var undo: Button
var reset: Button
var shave: Button
var done: Callable

static func chosen(hud: Hud) -> Dictionary: return Survivor.clean(hud.settings.get_value("player", "look", {}))

func _init(m: Node2D, close := Callable()) -> void:
	main = m
	done = close if close.is_valid() else m.hud.close_screen
	doll.title = main.hud.who()
	var current: Dictionary = m.me.looks() if m.me else chosen(m.hud)
	look = Survivor.complete(current if not current.is_empty() else doll.looks())
	add_theme_constant_override("separation", 18)

func _ready() -> void:
	var room: Vector2 = main.hud.game.size
	custom_minimum_size.y = clampf(room.y - 174.0, 290.0, 462.0)
	var left := _preview()
	left.custom_minimum_size.x = clampf(room.x - 560.0, 222.0, 316.0)
	add_child(left)
	var pages := []
	for title: String in PAGES:
		var list := UI.column([], 10 if title == "Face" else 16)
		if title == "Body" and not main.me:
			var player: LineEdit = main.hud.name_box
			player.custom_minimum_size.x = 208.0
			player.text_changed.connect(_renamed)
			list.add_child(UI.field("Name", player))
		for key: String in PAGES[title]: list.add_child(_field(key))
		if title == "Hair" and main.me:
			shave = UI.button("Shave", _shave, "quiet")
			shave.tooltip_text = "Facial hair grows back over time."
			shave.size_flags_horizontal = SIZE_SHRINK_END
			list.add_child(shave)
		pages.append([title, UI.scroll(list, 0.0)])
	pages.append(["Saved", UI.scroll(saved, 0.0)])
	tabs = UI.tabs(pages)
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	tabs.tab_changed.connect(_page)
	undo = UI.button("Undo", _undo, "quiet")
	reset = UI.button("Reset", func() -> void: _change(Survivor.complete({})), "quiet")
	var tools := UI.row([UI.button("Randomise", _randomise), undo, reset, UI.spacer(), UI.button("Done", done, "main", "check")])
	var right := UI.column([tabs, UI.line(), tools], 12)
	right.custom_minimum_size.x = 444.0
	add_child(right)
	_slots()
	_refresh()

func _renamed(_text: String) -> void:
	# Without a saved choice, the game derives a first look from the name.
	if chosen(main.hud).is_empty(): main.hud.keep("player", "look", look)

func _preview() -> Control:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	doll.body = main.me.body if main.me else Body.new()
	doll.traits = {"look": look, "beard": main.me.traits.get("beard", 0) if main.me else 4}
	doll.local = true
	doll.portrait = true
	view.add_child(doll)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size_flags_vertical = SIZE_EXPAND_FILL
	image.mouse_default_cursor_shape = CURSOR_DRAG
	image.mouse_filter = MOUSE_FILTER_STOP
	image.add_child(view)
	image.texture = view.get_texture()
	image.resized.connect(func() -> void:
		view.size = Vector2i(image.size * 2.0).max(Vector2i.ONE)
		doll.scale = Vector2.ONE * view.size.y / 55.0
		doll.position = Vector2(view.size) * 0.5
		doll.goal = doll.position)
	image.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			doll.aim = wrapf(doll.aim - e.relative.x / image.size.x * TAU, -PI, PI)
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(e.button_index == MOUSE_BUTTON_WHEEL_UP)
			image.accept_event())
	var halo := GradientTexture2D.new()
	halo.gradient = Gradient.new()
	halo.gradient.colors = PackedColorArray([UI.MOSS.lightened(0.28), UI.RAISED])
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.48, 0.38)
	halo.fill_to = Vector2(0.95, 0.96)
	halo.width = 384
	halo.height = 512
	var back := TextureRect.new()
	back.texture = halo
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var pool := GradientTexture2D.new()
	pool.gradient = Gradient.new()
	pool.gradient.colors = PackedColorArray([Color(UI.PAPER, 0.75), Color(UI.PAPER, 0.0)])
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1.0, 0.5)
	shadow.texture = pool
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.anchor_left = 0.16
	shadow.anchor_right = 0.84
	shadow.anchor_top = 0.91
	shadow.anchor_bottom = 0.99
	back.add_child(shadow)
	var stage := UI.card(back, "Plain")
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_child(image)
	zoom = UI.button("Portrait", func() -> void: _zoom(not doll.close_up), "quiet")
	zoom.custom_minimum_size.x = 105
	var turns := UI.row([UI.icon_button("left", func() -> void: doll.turn += 1, "Turn left"), zoom,
		UI.icon_button("right", func() -> void: doll.turn -= 1, "Turn right")])
	turns.alignment = BoxContainer.ALIGNMENT_CENTER
	if main.me and not main.me.traits.get("clothes", {}).is_empty():
		var gear := UI.icon_button("bag", func() -> void:
			if doll.traits.has("clothes"): doll.traits.erase("clothes")
			else: doll.traits.clothes = main.me.traits.get("clothes", {}), "Show equipped gear")
		gear.toggle_mode = true
		gear.toggled.connect(func(on: bool) -> void:
			gear.theme_type_variation = "Button" if on else "ButtonIcon"
			gear.tooltip_text = "Hide equipped gear" if on else "Show equipped gear")
		turns.add_child(gear)
	return UI.card(UI.column([stage, turns]), "Well")

func _page(i: int) -> void:
	var title := tabs.get_tab_title(i)
	if title == "Saved":
		_slots()
		return
	doll.bust = title == "Accents"
	_zoom(title in ["Face", "Hair", "Accents"])

func _zoom(close: bool) -> void:
	doll.close_up = close
	shadow.visible = not close
	zoom.text = "Full body" if close else "Portrait"

func _shave() -> void:
	main.ask("fx_shave")
	doll.traits.beard = 0
	_refresh()

func _field(key: String) -> Control:
	var title: String = TITLES.get(key, key.capitalize())
	var options: Array = Survivor.OPTIONS[key]
	if options[0] is Color:
		var row := UI.flow([])
		row.add_theme_constant_override("h_separation", 3)
		row.add_theme_constant_override("v_separation", 3)
		var indices := range(options.size())
		if key in ["skin", "tone"]: indices.sort_custom(func(a: int, b: int) -> bool: return options[a].get_luminance() > options[b].get_luminance())
		for i: int in indices:
			var b := UISwatch.new(options[i], _pick.bind(key, i))
			b.custom_minimum_size = Vector2(32, 32)
			b.tooltip_text = title + "  #" + options[i].to_html(false).to_upper()
			row.add_child(b)
		controls[key] = func(n: int) -> void:
			for i in indices.size(): row.get_child(i).mark(indices[i] == n)
		return UI.section(title, row)
	if COLUMNS.has(key):
		var grid := UI.grid([], COLUMNS[key])
		for i in options.size():
			var b := UI.button(options[i], _pick.bind(key, i), "quiet")
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			grid.add_child(b)
		controls[key] = func(n: int) -> void:
			for i in options.size(): grid.get_child(i).theme_type_variation = "Button" if i == n else "ButtonQuiet"
		return UI.section(title, grid)
	var choice := UI.choice(options, look[key], func(i: int) -> void: _pick(key, i))
	choice.custom_minimum_size.x = 208
	controls[key] = choice.select
	return UI.field(title, choice)

func _refresh() -> void:
	for key: String in controls: controls[key].call(look[key])
	undo.disabled = history.is_empty()
	reset.disabled = look == Survivor.complete({})
	if shave: shave.disabled = look.whiskers == 0 or doll.traits.beard == 0

func _pick(key: String, n: int) -> void:
	var next := look.duplicate()
	next[key] = n
	_change(next)

func _randomise() -> void:
	var next := {}
	for key: String in Survivor.OPTIONS: next[key] = randi_range(0, Survivor.OPTIONS[key].size() - 1)
	_change(next)

func _undo() -> void:
	if not history.is_empty(): _change(history.pop_back(), false)

func _change(next: Dictionary, remember := true) -> void:
	if next == look: return
	if remember:
		history.append(look)
		if history.size() > 50: history.pop_front()
	if next.whiskers != look.whiskers: doll.traits.beard = 4
	look = next
	doll.traits.look = look
	_refresh()
	main.hud.keep("player", "look", look)
	if main.playing: main.ask("fx_look", look)

func _slots() -> void:
	for child in saved.get_children():
		saved.remove_child(child)
		child.queue_free()
	for i in range(1, 4):
		var key := "look_%d" % i
		var value := Survivor.clean(main.hud.settings.get_value("player", key, {}))
		var names := UI.column([UI.text("Look %d" % i, "heading")], 2)
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		var row := UI.row([names])
		if value.is_empty():
			row.add_child(UI.button("Save", _save.bind(key)))
		else:
			var copy := Survivor.complete(value)
			names.add_child(UI.text("%s · %s · %s" % [Survivor.OPTIONS.frame[copy.frame], Survivor.OPTIONS.hair[copy.hair], Survivor.OPTIONS.outfit[copy.outfit]], "small", UI.QUIET))
			var palette := UI.row([], 4)
			for part: String in ["skin", "eyes", "tone", "cloth", "trousers", "trim"]:
				var dot := UI.card(UI.spacer(12), "Plain")
				dot.add_theme_stylebox_override("panel", UI.box(Survivor.OPTIONS[part][copy[part]], 0, 6))
				palette.add_child(dot)
			names.add_child(palette)
			row.add_child(UI.button("Use", _change.bind(copy)))
			row.add_child(UI.button("Replace", func() -> void:
				UI.confirm("Replace look %d?" % i, "Replace", _save.bind(key)), "quiet"))
		saved.add_child(UI.card(row))

func _save(key: String) -> void:
	main.hud.keep("player", key, look.duplicate())
	_slots()
