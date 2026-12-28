class_name UIAppearance extends HBoxContainer
## Skin, hair and clothes of your own person, with a live picture. The choice is kept on this computer and told to the host.

var main: Node2D
var doll := Actor.new()
var look := {}

static func chosen(hud: Hud) -> Dictionary: return hud.settings.get_value("player", "look", {})

func _init(m: Node2D) -> void:
	main = m
	look = m.me.looks().duplicate() if m.me else chosen(m.hud).duplicate()
	look.merge({"skin": 0, "tone": 0, "hair": 0, "beard": false})
	add_theme_constant_override("separation", 22)

func _ready() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(440, 560)
	view.transparent_bg = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	doll.body = main.me.body if main.me else Body.new()
	doll.traits = {"look": look, "clothes": main.me.traits.get("clothes", {}) if main.me else {}, "beard": main.me.traits.get("beard", 0) if main.me else 2}
	doll.position = Vector2(220, 440)
	doll.goal = doll.position
	doll.scale = Vector2.ONE * 11.0
	view.add_child(doll)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = 1
	box.custom_minimum_size = Vector2(220, 280)
	box.add_child(view)
	doll.scale = Vector2.ONE * 6.0
	doll.position = Vector2(110, 225)
	doll.goal = doll.position
	var turn := func(by: int) -> void: doll.turn = posmod(doll.turn + by, 8)
	var turns := UI.row([UI.icon_button("left", turn.bind(1)), UI.icon_button("right", turn.bind(-1))], 20)
	turns.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(UI.card(UI.column([box, turns]), "Well"))
	var right := UI.column([], 14)
	right.custom_minimum_size.x = 280
	add_child(right)
	right.add_child(UI.section("Skin", _colours("skin", Actor.LOOK.skin.map(func(c: Color) -> Color: return Color(0.55 * c.r, 0.38 * c.g, 0.30 * c.b)))))
	right.add_child(UI.section("Hair", UI.choice(["Short", "Tied back", "Long", "Knot", "Curls", "Braids"], look.hair, func(i: int) -> void: _pick("hair", i))))
	right.add_child(UI.section("Hair colour", _colours("tone", Actor.LOOK.tone)))
	right.add_child(UI.section("Tunic", _colours("cloth", Actor.LOOK.cloth)))
	right.add_child(UI.field("Beard", UI.toggle(look.beard, func(on: bool) -> void: _pick("beard", on))))
	if main.me: right.add_child(UI.button("Shave", func() -> void:
		main.ask("fx_shave")
		doll.traits.beard = 0, "quiet"))

func _colours(what: String, list: Array) -> Control:
	var f := UI.flow([])
	for i in list.size():
		var b := UISwatch.new(list[i], func() -> void: _pick(what, i))
		b.on = look.get(what, -1) == i
		b.pressed.connect(func() -> void: for o: UISwatch in f.get_children(): o.mark(o == b))
		f.add_child(b)
	return f

func _pick(what: String, v: Variant) -> void:
	look[what] = v
	doll.traits.look = look
	main.hud.keep("player", "look", look)
	if main.playing: main.ask("fx_look", look)
