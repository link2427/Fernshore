class_name UI extends RefCounted
## The game's own set of controls. Every piece of interface is made from these, so it all looks and behaves the same.
## Colours, sizes and fonts live in Theme (UI.theme()); nothing outside scripts/ui/ sets a colour, font size or stylebox.
## The names and arguments here are used all over the game: they may gain options, not change.

const INK := Color("f2eddb")
const QUIET := Color("aeb4a6")
const PAPER := Color("171f1fee")
const RAISED := Color("26312fff")
const MOSS := Color("3b5c54")
const FIRE := Color("9e6b33")
const GOOD := Color("8cb85c")
const WARN := Color("e0a94a")
const BAD := Color("cc4d45")
const GAP := 8

static var _theme: Theme
static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(PAPER, 16, 8))
	for s: Array in [["normal", MOSS], ["hover", MOSS.lightened(0.12)], ["pressed", MOSS.darkened(0.15)], ["disabled", Color(RAISED, 0.6)], ["focus", Color(INK, 0.0)]]:
		t.set_stylebox(s[0], "Button", box(s[1], 9, 6))
	t.set_stylebox("normal", "LineEdit", box(RAISED, 9, 6))
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.45), 0, 4))
	t.set_stylebox("fill", "ProgressBar", box(GOOD, 0, 4))
	for k in ["VBoxContainer", "HBoxContainer"]: t.set_constant("separation", k, GAP)
	_theme = t
	return t

static func box(c: Color, pad := 8, round := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(round)
	s.set_content_margin_all(pad)
	return s

static func column(kids := [], gap := GAP) -> VBoxContainer: return _fill(VBoxContainer.new(), kids, gap)
static func row(kids := [], gap := GAP) -> HBoxContainer: return _fill(HBoxContainer.new(), kids, gap)
static func _fill(c: BoxContainer, kids: Array, gap: int) -> BoxContainer:
	c.add_theme_constant_override("separation", gap)
	for k: Control in kids: c.add_child(k)
	return c

static func card(kid: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(RAISED, 10, 6))
	p.add_child(kid)
	return p

## style: "body", "title", "heading", "small"
static func text(words: String, style := "body", color := INK) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", {"title": 26, "heading": 18, "body": 15, "small": 13}[style])
	l.add_theme_color_override("font_color", color)
	return l

## style: "normal", "main" (one per screen), "quiet", "danger"
static func button(words: String, act: Callable, style := "normal", icon_of := "") -> Button:
	var b := Button.new()
	b.text = words
	if icon_of != "": b.icon = icon(icon_of)
	b.pressed.connect(act)
	var c: Color = {"normal": MOSS, "main": FIRE, "quiet": Color(RAISED, 0.8), "danger": BAD.darkened(0.25)}[style]
	b.add_theme_stylebox_override("normal", box(c, 9, 6))
	b.add_theme_stylebox_override("hover", box(c.lightened(0.12), 9, 6))
	return b

static func bar(value := 0.0, most := 100.0, color := GOOD) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = most
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(150, 10)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("fill", box(color, 0, 4))
	return p

## Label on the left, any control on the right
static func field(label: String, control: Control) -> HBoxContainer:
	var l := text(label, "body", QUIET)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row([l, control])

static func toggle(on: bool, act: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.button_pressed = on
	b.toggled.connect(act)
	return b

static func slider(value: float, least: float, most: float, act: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = least
	s.max_value = most
	s.step = (most - least) / 20.0
	s.value = value
	s.custom_minimum_size.x = 160
	s.value_changed.connect(act)
	return s

static func choice(options: Array, picked: int, act: Callable) -> OptionButton:
	var o := OptionButton.new()
	for t: String in options: o.add_item(t)
	o.selected = picked
	o.item_selected.connect(act)
	return o

static func entry(value: String, hint := "") -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	return e

static func scroll(kid: Control, high := 320.0) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size.y = high
	kid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(kid)
	return s

## tabs: [[name, Control], ...]
static func tabs(list: Array) -> TabContainer:
	var t := TabContainer.new()
	for k: Array in list:
		k[1].name = k[0]
		t.add_child(k[1])
	return t

static func grid(kids: Array, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	for k: Control in kids: g.add_child(k)
	return g

## A square with an item's picture and how many; the name is the tooltip
static func slot(item: String, n := 1, act := Callable(), chosen := false) -> Button:
	var b := button(str(n) if n > 1 else "", act if act.is_valid() else func() -> void: pass, "main" if chosen else "quiet", item)
	b.custom_minimum_size = Vector2(48, 48)
	b.tooltip_text = Items.NAMES.get(item, item.capitalize())
	return b

## A picture for an item or a sign ("health", "water", "cold"...). Never fails: an unknown name gets a plain mark
static func icon(_name: String) -> Texture2D: return null
