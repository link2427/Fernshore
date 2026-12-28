class_name UIFieldGuide extends HBoxContainer
## Only the selected animal and an optional survivor are rendered, both at the same scale.

const SOURCES := {
	"WDD": "World Dinosaur Dataset v2", "Holtz": "Holtz, winter 2011 genus list",
	"Kansas": "Kansas Academy of Science (2006)", "Wikipedia": "English Wikipedia",
	"Study": "Published study", "Reference": "Published reconstruction",
}

var main: Node2D
var entries := []
var list := ItemList.new()
var search: LineEdit
var diet: OptionButton
var group: OptionButton
var seen: Button
var sightings := {}
var count := UI.text("", "small", UI.QUIET)
var blank := UI.empty("No matching species", "search")
var page := UI.column([], 10)
var title := UI.text("", "title")
var family := UI.text("", "small", UI.QUIET)
var length_label := UI.text("", "heading", UI.WARN)
var source := UI.text("", "small", UI.QUIET)
var age := UI.text("")
var finds := UI.text("")
var record := UI.text("", "small", UI.QUIET)
var stage := TextureRect.new()
var motion: OptionButton
var animal: Actor
var survivor: Actor
var compare: Button
var heading := 0.0
var pitch := 0.0
var zoom := 1.0
var pan := Vector2.ZERO
var pixels := 0.0
var flying := false
var chosen := "old_king"

func _init(m: Node2D) -> void:
	main = m
	add_theme_constant_override("separation", 18)

func _ready() -> void:
	if main.playing:
		var under: Actor = main.mod.nature.creature(main.pointer())
		if under: chosen = under.kind
		for key: String in main.mod.story.seen:
			if key.begins_with("beast:"): sightings[key.trim_prefix("beast:")] = main.mod.story.seen[key]
	var room: Vector2 = main.hud.game.size
	custom_minimum_size = Vector2(clampf(room.x - 90.0, 660.0, 1080.0), clampf(room.y - 176.0, 300.0, 660.0))
	var diets := {}
	var groups := {}
	for k: String in Species.ids:
		var s := Species.of(k)
		var food: String = s.diet.capitalize()
		var clade: String = s.clade.capitalize()
		diets[food] = true
		groups[clade] = true
		var short := "%s %s" % [s.name.left(1), s.name.get_slice(" ", 1)]
		var words := " ".join([s.name, s.family, clade, _countries(s), s.interval, short])
		entries.append([k, s.name, food, clade, words.to_lower()])
	entries.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	search = UI.search(func(_q: String) -> void: _filter(), "Species, family or place")
	search.text_submitted.connect(func(_q: String) -> void: list.grab_focus())
	diet = _filter_box("All diets", diets.keys())
	group = _filter_box("All groups", groups.keys())
	if room.x < 950.0:
		for b: OptionButton in [diet, group]: b.add_theme_font_size_override("font_size", UILook.TYPE.small)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.add_theme_constant_override("v_separation", 12)
	list.add_theme_color_override("guide_color", UILook.EDGE)
	list.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	list.resized.connect(func() -> void: list.fixed_column_width = maxi(115, int(list.size.x) - 38))
	list.item_selected.connect(_pick)
	count.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	count.size_flags_horizontal = SIZE_EXPAND_FILL
	var sounds := UI.icon_button("sound", _voice, "Calls and signals  ·  " + main.bindings.label(KEY_N) if main.playing else "Hear call")
	var foot := UI.row([count, sounds], 4)
	if main.playing:
		seen = UI.button("Seen", _filter, "quiet", "eye")
		seen.toggle_mode = true
		seen.tooltip_text = "Species found on this island"
		foot.add_child(seen)
	var left := UI.column([search, UI.row([diet, group]), list, foot])
	left.custom_minimum_size.x = clampf(custom_minimum_size.x * 0.32, 230.0, 330.0)
	add_child(left)
	_details()
	blank.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(blank)
	_filter()

func _voice() -> void:
	if not page.visible: return
	if main.playing:
		main.mod.acoustics.reading = chosen
		main.hud.toggle_screen("calls")
	else:
		main.mod.sound.play(Acoustics.cue(chosen, 0, "separation"))

func _filter_box(label: String, choices: Array) -> OptionButton:
	choices.sort()
	var b := UI.choice([label] + choices, 0, func(_i: int) -> void: _filter())
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.fit_to_longest_item = false
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.item_selected.connect(func(i: int) -> void: b.tooltip_text = b.get_item_text(i))
	return b

func _countries(s: Dictionary) -> String:
	var names := PackedStringArray()
	for code: String in s.country.split(",", false):
		var country := TranslationServer.get_country_name(code.strip_edges())
		names.append(country if country != "" else code.strip_edges())
	return ", ".join(names) if not names.is_empty() else "Unknown"

func _filter() -> void:
	list.clear()
	var q := search.text.strip_edges().to_lower().replace(".", "")
	if seen: seen.theme_type_variation = "ButtonMain" if seen.button_pressed else "ButtonQuiet"
	var pick := 0
	for e: Array in entries:
		if seen and seen.button_pressed and not sightings.has(e[0]): continue
		if diet.selected and diet.text != e[2] or group.selected and group.text != e[3]: continue
		if q != "" and q not in e[4]: continue
		var i := list.add_item(e[1])
		list.set_item_metadata(i, e[0])
		if sightings.has(e[0]):
			var sight: Array = sightings[e[0]]
			list.set_item_icon(i, UI.small_icon("eye", 15))
			list.set_item_tooltip(i, "%s · Day %d · %s" % [e[1], sight[1], sight[2]])
		if e[0] == chosen: pick = i
	blank.visible = list.item_count == 0
	page.visible = not blank.visible
	count.text = "%d species" % list.item_count if list.item_count == entries.size() else "%d of %d species" % [list.item_count, entries.size()]
	if not page.visible: return
	list.select(pick)
	list.ensure_current_is_visible()
	_pick(pick)

func _details() -> void:
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	for t: Label in [title, family, age, finds]:
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for t: Label in [title, family, age, finds, record, source, length_label]: t.mouse_filter = MOUSE_FILTER_STOP
	var names := UI.column([title, family], 2)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	length_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var size_of := UI.column([length_label, source], 2)
	size_of.size_flags_vertical = SIZE_SHRINK_CENTER
	page.add_child(UI.row([names, size_of], 12))
	var wash := Gradient.new()
	wash.colors = PackedColorArray([UI.MOSS.lightened(0.56), UI.MOSS.lightened(0.25), UI.RAISED])
	wash.offsets = PackedFloat32Array([0.0, 0.63, 1.0])
	var field := GradientTexture2D.new()
	field.fill = GradientTexture2D.FILL_RADIAL
	field.fill_from = Vector2(0.46, 0.45)
	field.fill_to = Vector2(1.08, 0.02)
	field.gradient = wash
	field.width = 768
	field.height = 512
	stage.texture = field
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.clip_contents = true
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.mouse_default_cursor_shape = CURSOR_DRAG
	stage.gui_input.connect(_drag)
	stage.draw.connect(_ruler)
	page.add_child(stage)
	motion = UI.choice(["Idle", "Walk", "Run", "Feed", "Display", "Rest"], 0, _pose)
	compare = UI.button("Compare" if custom_minimum_size.x > 720 else "", _compare, "quiet", "friend")
	compare.tooltip_text = "Compare with your survivor"
	compare.toggle_mode = true
	var reset := UI.button("Reset view", _reset, "quiet")
	reset.tooltip_text = "Drag to turn. Scroll to zoom. Right-drag to pan."
	page.add_child(UI.row([UI.icon_button("left", _turn.bind(-1), "Turn left"), UI.icon_button("right", _turn.bind(1), "Turn right"),
		motion, UI.spacer(), compare, UI.spacer(), UI.icon_button("minus", _zoom.bind(0.8), "Zoom out"), UI.icon_button("plus", _zoom.bind(1.25), "Zoom in"),
		reset], 4))
	page.add_child(UI.line())
	page.add_child(UI.split(UI.section("Fossil age", age), UI.section("Fossil sites", finds, record), 0.4))
	add_child(page)

func _pick(i: int) -> void:
	chosen = list.get_item_metadata(i)
	if animal and animal.kind == chosen: return
	if animal: animal.queue_free()
	var s := Species.of(chosen)
	title.text = s.name
	family.text = "  ·  ".join([s.family, s.clade.capitalize(), s.diet.capitalize()])
	length_label.text = "%s m" % String.num(s.length_m, 2)
	var ref: String = s.size_source
	var inferred := ref == "Inferred"
	source.text = "Inferred length" if inferred else "Estimated length"
	var unit: String = s.name if Lengths.ALL.has(s.name) else s.genus
	if inferred:
		source.tooltip_text = "Length inferred from skeletal proportions." if unit in Lengths.ALL else "Length inferred from the sizes of related dinosaurs."
	else:
		source.tooltip_text = "%s · %s" % [unit, SOURCES.get(ref, ref)]
	length_label.tooltip_text = source.tooltip_text
	age.text = s.interval
	finds.text = _countries(s)
	for t: Label in [title, finds]: t.tooltip_text = t.text
	family.tooltip_text = family.text + "\nDiet and appearance are reconstructions."
	age.tooltip_text = age.text + "\nAge of a representative fossil site."
	record.text = "PBDB %s" % s.taxon if s.taxon else ""
	record.tooltip_text = "Paleobiology Database taxon ID"
	flying = s.has("flies")
	motion.set_item_text(0, "Fly" if flying else "Idle")
	motion.set_item_text(2, "Fly fast" if flying else "Run")
	animal = Actor.new()
	animal.kind = chosen
	stage.add_child(animal)
	animal.set_process(false)
	animal._show(0.0)
	animal.shadow.z_index = 0
	_pose(motion.selected)
	_reset()

func _pose(i: int) -> void:
	animal.moving = i in [1, 2]
	animal.set_meta("alt", 10.0 if flying and i in [0, 2] else 0.0)
	animal.traits.pose = [0, 0, 0, 3, 2, 1][i]

func _compare() -> void:
	if survivor:
		survivor.queue_free()
		survivor = null
	else:
		survivor = Actor.new()
		survivor.title = main.hud.who()
		survivor.body = main.me.body if main.me else Body.new()
		survivor.traits = {"look": main.me.looks() if main.me else UIAppearance.chosen(main.hud), "beard": main.me.traits.get("beard", 0) if main.me else 4}
		survivor.heading = 2.35
		stage.add_child(survivor)
		survivor.set_process(false)
	compare.theme_type_variation = "ButtonMain" if survivor else "ButtonQuiet"
	_reset()

func _reset() -> void:
	heading = 1.24 if flying else 0.16
	pitch = 0.42 if flying else 0.16
	zoom = 1.0
	pan = Vector2.ZERO

func _turn(by: int) -> void: heading += by * PI / 6.0

func _zoom(factor: float) -> void:
	zoom = clampf(zoom * factor, 0.6, 3.0)
	if zoom <= 1.0: pan = Vector2.ZERO

func _drag(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.double_click: _reset()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.0 / 1.12)
	elif e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			heading += e.relative.x * 0.012
			pitch = clampf(pitch - e.relative.y * 0.007, 0.05, 1.25)
		elif e.button_mask & MOUSE_BUTTON_MASK_RIGHT and zoom > 1.0:
			var reach := stage.size * (zoom - 1.0) * 0.5
			pan = (pan + e.relative).clamp(-reach, reach)
	stage.accept_event()

func _process(dt: float) -> void:
	if not animal or not page.is_visible_in_tree() or stage.size.y < 2.0: return
	var f := animal.figure
	f.elevation(pitch)
	var box := AABB(f.bounds.position * f.proportions, f.bounds.size * f.proportions)
	var span := maxf(box.size.z, box.size.x)
	var depth := absf(cos(heading)) * box.size.x + absf(sin(heading)) * box.size.z
	var room := 1.4 / f.unit if survivor else 0.0
	var top := maxf(box.end.y, 2.05 / f.unit if survivor else 0.0) * cos(pitch)
	var high := top + depth * sin(pitch)
	var dots := zoom * minf(stage.size.x * 0.88 / (span + room), stage.size.y * 0.84 / high)
	var centre := Basis(Vector3.UP, PI / 2.0 - heading) * box.get_center()
	var ground := stage.size * 0.5 + pan + Vector2(-room, top) * dots * 0.5
	animal.position = ground - Vector2(centre.x, centre.z * sin(pitch)) * dots
	animal.scale = Vector2.ONE * dots / (f.unit * Art.M)
	if survivor:
		survivor.position = ground + Vector2.RIGHT * (span + room) * dots * 0.5
		survivor.scale = animal.scale
		survivor.since += dt
		survivor._person(dt)
		survivor._show(dt)
		survivor.shadow.z_index = 0
		survivor.figure.elevation(pitch)
		survivor.figure.soft.set_shader_parameter("dark", 0.32)
	if pixels != dots / f.unit:
		pixels = dots / f.unit
		stage.queue_redraw()
	animal._animal(dt)
	animal.go = move_toward(animal.go, float(animal.moving), 4.0 * dt)
	animal.run = move_toward(animal.run, float(motion.selected == 2), 4.0 * dt)
	animal.heading = heading
	animal.since += dt
	var stride := Gait.stride(f.rig)
	var pace := animal.paces()
	var rate := lerpf(pace.x, pace.y, animal.run) / (lerpf(stride[0], stride[1], animal.run) * f.unit * Art.M)
	animal.walk = fposmod(animal.walk + dt * rate, 1.0)
	animal._show(dt)
	f.soft.set_shader_parameter("dark", 0.32)

func _ruler() -> void:
	if pixels <= 0.0: return
	var metres := 0.01
	for m: float in [0.02, 0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 20.0]:
		if m * pixels > stage.size.x * 0.20: break
		metres = m
	var a := Vector2(14.0, stage.size.y - 13.0)
	var b := a + Vector2(metres * pixels, 0)
	stage.draw_polyline([a + Vector2.UP * 5.0, a, b, b + Vector2.UP * 5.0], UI.INK, 1.5)
	var label := "%d cm" % roundi(metres * 100) if metres < 1.0 else "%d m" % roundi(metres)
	stage.draw_string(UILook.font(), a - Vector2(0, 9), label, HORIZONTAL_ALIGNMENT_LEFT, -1, UILook.TYPE.small, UI.INK)
