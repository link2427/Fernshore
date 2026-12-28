class_name UI extends RefCounted
## The game's own set of controls. Every piece of interface is made from these, so it all looks and behaves the same.
## Colours, sizes and fonts live in UILook (ui/look.gd); nothing outside scripts/ui/ sets a colour, font size or stylebox.
## The names and arguments here are used all over the game: they may gain options, not change.
##
##   words      text  heading  badge  stat  empty  picture
##   press      button  icon_button  row_button (list row)  key  prompt
##   values     bar  meter  gauge  stepper  slider  toggle  choice  field  entry  search
##   items      slot  items (grid)  item_tip  tip
##   order      column  row  grid  card  section  split  scroll  tabs  frame  spacer  line
##   on top     confirm  menu (right click)  radial

const INK := UILook.INK
const QUIET := UILook.QUIET
const PAPER := UILook.PAPER
const RAISED := UILook.RAISED
const MOSS := UILook.MOSS
const FIRE := UILook.FIRE
const GOOD := UILook.GOOD
const WARN := UILook.WARN
const BAD := UILook.BAD
const COLD := UILook.COLD
const GAP := 8

static var heard := Callable()       # func(name): the sound module puts itself here
static var above: Control            # where dialogs and menus go; the HUD puts itself here
static var _icons := {}
static var _fills := {}

static func theme() -> Theme: return UILook.theme()
static func box(c: Color, pad := 8, round := 6) -> StyleBoxFlat: return UILook.box(c, pad, round)
static func sound(name: String) -> void: if heard.is_valid(): heard.call(name)

# ------------------------------------------------------------ order
static func column(kids := [], gap := GAP) -> VBoxContainer: return _fill(VBoxContainer.new(), kids, gap)
static func row(kids := [], gap := GAP) -> HBoxContainer: return _fill(HBoxContainer.new(), kids, gap)
static func _fill(c: BoxContainer, kids: Array, gap: int) -> BoxContainer:
	if gap != GAP: c.add_theme_constant_override("separation", gap)
	for k: Control in kids: c.add_child(k)
	return c

static func grid(kids: Array, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	for k: Control in kids: g.add_child(k)
	return g

## Goes on to the next line when there is no room
static func flow(kids: Array) -> HFlowContainer:
	var f := HFlowContainer.new()
	for k: Control in kids: f.add_child(k)
	return f

## style: "Card", "Glass" (on the world), "Well", "Chip", "Plain"
static func card(kid: Control, style := "Card") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = style
	p.add_child(kid)
	return p

## A heading with something under it
static func section(title: String, kid: Control, right: Control = null) -> VBoxContainer:
	var h := text(title.to_upper(), "tiny", QUIET)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return column([row([h, right]) if right else h, kid], 6)

## Two parts beside each other; the first takes `part` of the width
static func split(left: Control, right: Control, part := 0.5, gap := 18) -> HBoxContainer:
	for c: Array in [[left, part], [right, 1.0 - part]]:
		c[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c[0].size_flags_stretch_ratio = c[1]
	return row([left, right], gap)

static func spacer(size := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size == 0.0: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func line() -> HSeparator: return HSeparator.new()

static func scroll(kid: Control, high := 320.0) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size.y = high
	s.follow_focus = true
	kid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(kid)
	return s

## tabs: [[name, Control], ...]
static func tabs(list: Array) -> TabContainer:
	var t := TabContainer.new()
	for k: Array in list:
		k[1].name = k[0]
		t.add_child(k[1])
	t.tab_changed.connect(func(n: int) -> void:
		sound("click")
		if n >= 0 and t.is_inside_tree(): appear(t.get_child(n), 0.995))
	return t

## A window: title, optional sign, a cross to close it, and what is inside
static func frame(title: String, inside: Control, close := Callable(), sign_of := "") -> UIFrame: return UIFrame.new(title, inside, close, sign_of)

# ------------------------------------------------------------ words
## style: "body", "title", "heading", "small", "tiny", "huge", "world" (straight on the game world)
static func text(words: String, style := "body", color := INK) -> Label:
	var l := Label.new()
	l.text = words
	if style == "world": l.theme_type_variation = "OnWorld"
	elif style != "body": l.theme_type_variation = "Text" + style.capitalize()
	if color != INK: l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Text that goes on to the next line, for stories and details
static func prose(words: String, color := INK, wide := 0.0) -> Label:
	var l := text(words, "body", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if wide > 0.0: l.custom_minimum_size.x = wide
	return l

static func badge(words: String, color := QUIET, sign_of := "") -> PanelContainer:
	var kids := [text(words, "tiny", color)]
	if sign_of != "": kids.push_front(picture(sign_of, 13, color))
	return card(row(kids, 4), "Chip")

## Sign, name, value: "[heart] Pulse  72"
static func stat(sign_of: String, name: String, value: String, color := INK) -> HBoxContainer:
	var l := text(name, "body", QUIET)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := text(value, "body", color)
	v.name = "Value"
	return row([picture(sign_of, 18, QUIET), l, v] if sign_of != "" else [l, v])

static func empty(words: String, sign_of := "") -> CenterContainer:
	var kids := [text(words, "small", UILook.FAINT)]
	if sign_of != "": kids.push_front(picture(sign_of, 34, Color(UILook.FAINT, 0.6)))
	var v := column(kids)
	for k: Control in kids: k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var c := CenterContainer.new()
	c.add_child(v)
	c.custom_minimum_size = Vector2(120, 90)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

## A picture with a size and colour of its own
static func picture(name: String, size := 20.0, color := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.self_modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

# ------------------------------------------------------------ things to press
## style: "normal", "main" (one per screen), "quiet", "danger"
static func button(words: String, act: Callable, style := "normal", icon_of := "") -> Button:
	var b := Button.new()
	b.text = words
	if style == "primary": style = "main"
	if icon_of != "": b.icon = icon(icon_of)
	if style != "normal": b.theme_type_variation = "Button" + style.capitalize()
	return _pressed(b, act)

static func _pressed(b: Button, act: Callable) -> Button:
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(func() -> void: if not b.disabled: sound("hover"))
	b.pressed.connect(func() -> void: sound("click"))
	if act.is_valid(): b.pressed.connect(act)
	return b

static func icon_button(sign_of: String, act: Callable, tip_text := "", size := 34.0) -> Button:
	var b := button("", act, "icon", sign_of)
	b.custom_minimum_size = Vector2(size, size)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = true
	b.tooltip_text = tip_text
	return b

## A line in a list: picture, name, small text under it, anything on the right. Call .choose(true) to mark it
static func row_button(icon_of: String, title: String, under: String, act: Callable, right: Control = null, chosen := false) -> UIRow:
	return UIRow.new(icon_of, title, under, act, right, chosen)

static func key(name: String) -> PanelContainer:
	var l := text(name, "small", Color("1b2122"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UILook.font(700))
	l.custom_minimum_size.x = 11
	var p := card(l, "KeyCap")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

static func prompt(key_name: String, words: String) -> UIPrompt: return UIPrompt.new(key_name, words)

# ------------------------------------------------------------ values
static func fill(color: Color) -> StyleBoxFlat:
	if not _fills.has(color): _fills[color] = UILook.box(color, 0, 5)
	return _fills[color]

static func bar(value := 0.0, most := 100.0, color := GOOD) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = most
	p.step = most / 1000.0
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(150, 9)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("fill", fill(color))
	return p

## A bar with a sign before it and its value behind it. .put(value, words)
static func meter(sign_of: String, value: float, most := 100.0, color := Color.TRANSPARENT, words := "") -> UIMeter: return UIMeter.new(sign_of, value, most, color, words)

## A round meter with a sign in the middle. .put(part from 0 to 1)
static func gauge(sign_of: String, color := Color.TRANSPARENT, size := 44.0) -> UIGauge: return UIGauge.new(sign_of, color, size)

## Label on the left, any control on the right
static func field(label: String, control: Control) -> HBoxContainer:
	var l := text(label, "body", QUIET)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row([l, control])

static func toggle(on: bool, act: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.button_pressed = on
	b.toggled.connect(func(_on: bool) -> void: sound("click"))
	b.toggled.connect(act)
	return b

static func slider(value: float, least: float, most: float, act: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = least
	s.max_value = most
	s.step = (most - least) / 20.0
	s.value = value
	s.custom_minimum_size = Vector2(160, 22)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(act)
	return s

static func choice(options: Array, picked: int, act: Callable) -> OptionButton:
	var o := OptionButton.new()
	for t: String in options: o.add_item(t)
	o.selected = picked
	o.item_selected.connect(func(_n: int) -> void: sound("click"))
	o.item_selected.connect(act)
	return o

## - 3 +
static func stepper(value: int, least: int, most: int, act: Callable) -> HBoxContainer:
	var l := text(str(value))
	l.custom_minimum_size.x = 30
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var now := [value]
	var move := func(by: int) -> void:
		now[0] = clampi(now[0] + by * (10 if Input.is_key_pressed(KEY_SHIFT) else 1), least, most)
		l.text = str(now[0])
		act.call(now[0])
	return row([icon_button("minus", move.bind(-1), "", 28), l, icon_button("plus", move.bind(1), "", 28)], 2)

static func entry(value: String, hint := "") -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	return e

## A box that calls act(words) while you type
static func search(act: Callable, hint := "Search") -> LineEdit:
	var e := entry("", hint)
	e.right_icon = small_icon("search")
	e.clear_button_enabled = true
	e.text_changed.connect(act)
	e.gui_input.connect(func(k: InputEvent) -> void:
		if k is InputEventKey and k.pressed and k.keycode == KEY_ESCAPE:
			e.release_focus()
			e.accept_event())
	return e

# ------------------------------------------------------------ items
## A square with an item's picture and how many; the name is the tooltip
static func slot(item: String, n := 1, act := Callable(), chosen := false) -> UISlot: return UISlot.new(item, n, act, chosen)

## Squares for a list of items: [item, ...] or {item: how many} or [{"item", "n", "wear": 0..1, "chosen", "locked", "key"}, ...]. act(item). Use .show_items(list) to change it
static func items(list: Variant, act := Callable(), columns := 0) -> UIItemGrid: return UIItemGrid.new(list, act, columns)

static func item_name(item: String) -> String: return Items.NAMES.get(item, item.replace("_", " ").capitalize())

## What a tooltip shows about an item
static func item_tip(item: String, more := [], facts := {}) -> Control:
	var rows := []
	if Items.FOOD.has(item):
		var f: Array = Items.FOOD[item]
		for r: Array in [["energy", f[0], "%d kcal"], ["protein", f[1], "%d g protein"], ["water", f[2], "%d%% water"]]:
			if r[1] > 0.0: rows.append([r[0], r[2] % roundi(r[1])])
	if Items.TOOLS.has(item):
		var hit: float = preload("res://scripts/making/workshop.gd").damage(item, facts)
		rows.append_array([["pain", "%d base damage" % roundi(hit)], ["arrow", "%.1f m reach" % (Items.TOOLS[item][1] / Art.M)]])
	if facts.has("wear"):
		var part := clampf(1.0 - facts.wear, 0.0, 1.0)
		rows.append(["craft", "%d%% condition" % roundi(part * 100.0), GOOD if part >= 0.50 else WARN if part >= 0.2 else BAD])
	if not facts.get("of", []).is_empty():
		rows.append(["leaf", " · ".join(facts.of.map(func(i: String) -> String: return item_name(i)))])
	if Items.FUEL.has(item): rows.append(["fire", "%d s of fire" % Items.FUEL[item]])
	var d: Dictionary = Items.DATA.get(item, {})
	if d.has("weight") or facts.has("kg"): rows.append(["load", "%.2f kg" % facts.get("kg", d.get("weight", 0.0))])
	if d.has("warmth"): rows.append(["warmth", "%+d°" % roundi(d.warmth)])
	return tip(item_name(item), rows + more, d.get("about", ""))

## A tooltip: title, lines of [sign, words], small text
static func tip(title: String, rows := [], about := "") -> Control:
	var kids: Array = [text(title, "heading")]
	for r: Array in rows: kids.append(row([picture(r[0], 16, r[2] if r.size() > 2 else QUIET), text(r[1], "small")], 7))
	if about != "": kids.append(prose(about, QUIET, 210.0))
	var c := column(kids, 5)
	c.theme = theme()
	return c

## A picture for an item or a sign ("health", "water", "cold"...). Never fails: an unknown name gets a plain mark
static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var t: Texture2D
		for p: String in ["res://art/icons/preview_%s.png", "res://art/icons/%s.png", "res://art/signs/%s.png"]:
			if ResourceLoader.exists(p % name):
				t = load(p % name)
				break
		if t == null and Items.TOOLS.has(name): t = _tool_picture(name)
		_icons[name] = t if t else load("res://art/signs/unknown.png")
	return _icons[name]

static func has_icon(name: String) -> bool: return icon(name) != load("res://art/signs/unknown.png")

static func small_icon(name: String, size := 18) -> Texture2D:
	var k := "%s@%d" % [name, size]
	if not _icons.has(k):
		var im := icon(name).get_image()
		if im.is_compressed(): im.decompress()
		im.clear_mipmaps()
		im.resize(size * 2, size * 2, Image.INTERPOLATE_LANCZOS)
		var t := ImageTexture.create_from_image(im)
		t.set_size_override(Vector2i(size, size))
		_icons[k] = t
	return _icons[k]

## A tool without a picture of its own is cut from the sheet that is used in the hand
static func _tool_picture(item: String) -> Texture2D:
	var a := Actor.new()
	a.hold = item
	var file := "held_" + a.held_kind()
	a.free()
	if not Art.has(file): return null
	var t: Texture2D = load("res://art/%s.png" % file)
	var im := t.get_image()
	if im.is_compressed(): im.decompress()
	var cell := t.get_width() / 16
	var cut := im.get_region(Rect2i(15 * cell, 2 * cell, cell, cell))
	var used := cut.get_used_rect()
	if used.size.x < 4: return null
	cut = cut.get_region(used)
	var side := maxi(used.size.x, used.size.y) + 6
	var out := Image.create(side, side, false, cut.get_format())
	out.blit_rect(cut, Rect2i(Vector2i.ZERO, used.size), (Vector2i(side, side) - used.size) / 2)
	out.convert(Image.FORMAT_RGBA8)
	out.resize(96, 96, Image.INTERPOLATE_LANCZOS)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)

# ------------------------------------------------------------ on top of everything
## Asks before something that cannot be undone
static func confirm(question: String, yes: String, act: Callable, detail := "", style := "danger", no := "Cancel") -> UIDialog:
	var d := UIDialog.new(question, yes, act, detail, style, no)
	above.add_child(d)
	return d

## A small menu at the mouse. list: [[words, func, sign (optional), greyed out (optional)], ...]
static func menu(list: Array) -> PopupMenu:
	var m := PopupMenu.new()
	m.theme = theme()
	for i in list.size():
		var e: Array = list[i]
		if e.size() > 2 and e[2] != "": m.add_icon_item(small_icon(e[2]), e[0], i)
		else: m.add_item(e[0], i)
		if e.size() > 3: m.set_item_disabled(i, e[3])
	m.id_pressed.connect(func(i: int) -> void:
		sound("click")
		list[i][1].call())
	m.popup_hide.connect(m.queue_free)
	above.add_child(m)
	m.position = Vector2i(above.get_viewport().get_screen_transform() * above.get_viewport().get_mouse_position())
	m.reset_size()
	m.popup()
	return m

## A wheel of choices in the middle of the screen. list: [{"icon", "name", "act": func, "off": bool}, ...]. Point and click, or let go of the key that opened it (.pick())
static func radial(list: Array, now := -1) -> UIRadial:
	var r := UIRadial.new(list, now)
	above.add_child(r)
	return r

## Fades and grows something in
static func appear(c: Control, from := 0.96) -> void:
	c.modulate.a = 0.0
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from
	var t := c.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(c, "modulate:a", 1.0, UILook.FAST)
	t.tween_property(c, "scale", Vector2.ONE, UILook.EASY)
