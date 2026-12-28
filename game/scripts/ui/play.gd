class_name HudPlay extends Control
## What is on the screen while playing. Only what matters now is shown: meters that are fine fade away.

const EDGE := 20.0
const QUICK := 9
const FOODS := 3                        # the first places are for food, the others for tools
const FAR := 25.0                       # metres; from here on friends off the screen get an arrow

var hud: Hud
var main: Node2D
var window := CenterContainer.new()
var toasts := UIToasts.new()
var dial := UIDial.new()
var gauges := HBoxContainer.new()
var meters := {}                        # name -> {"gauge", "value", "fine", "shown"}
var effects := HFlowContainer.new()
var bar := HBoxContainer.new()
var slots: Array[UISlot] = []
var places: Array[String] = []          # what is in the quick bar
var pinned := {}                        # place -> item, chosen by dragging
var prompt := UIPrompt.new("E", "")
var signs := Control.new()              # names and arrows
var over := VBoxContainer.new()         # dead or down
var over_title: Label
var over_bar: ProgressBar
var wheel: UIRadial
var shown := ""
var slow := 0.0

func _init(h: Hud) -> void:
	hud = h
	main = h.main
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func _ready() -> void:
	for c: Control in [signs, window]:
		c.set_anchors_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
	signs.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	signs.draw.connect(_draw_signs)
	add_child(signs)
	add_child(prompt)
	prompt.hide()

	dial.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, int(EDGE))
	dial.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(dial)

	var left := UI.column([effects, gauges], 10)
	left.alignment = BoxContainer.ALIGNMENT_END
	left.mouse_filter = MOUSE_FILTER_IGNORE
	for c: Control in [effects, gauges]: c.mouse_filter = MOUSE_FILTER_IGNORE
	left.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, int(EDGE))
	left.grow_vertical = GROW_DIRECTION_BEGIN
	left.custom_minimum_size.x = 260
	add_child(left)
	var b := func() -> Body: return main.me.body
	add_meter("Health", "health", Color.TRANSPARENT, func() -> float: return main.me.hp / 100.0, 0.985)
	add_meter("Stamina", "stamina", Color.TRANSPARENT, func() -> float: return main.me.wind / main.most_breath(main.me), 0.985)
	add_meter("Energy", "energy", Color.TRANSPARENT, func() -> float: return b.call().energy / Body.STORE_ABOVE, 0.55)
	add_meter("Water", "water", Color.TRANSPARENT, func() -> float: return b.call().water / 100.0, 0.65)
	add_meter("Protein", "protein", Color.TRANSPARENT, func() -> float: return b.call().protein / Body.PROTEIN_MAX, 0.30)

	bar.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 14)
	bar.grow_horizontal = GROW_DIRECTION_BOTH
	bar.grow_vertical = GROW_DIRECTION_BEGIN
	bar.add_theme_constant_override("separation", 5)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	places.resize(QUICK)
	for i in QUICK:
		var s := UISlot.new("", 1, quick.bind(i))
		s.focus_mode = FOCUS_NONE
		s.key_name = str(i + 1)
		s.drag = func() -> Variant: return {"item": places[i], "quick": i}
		s.may_drop = func(d: Variant) -> bool: return d is Dictionary and d.has("item") and can_use(d.item)
		s.drop = pin.bind(i)
		s.other = func() -> void:
			pinned.erase(i)
			_keep()
		bar.add_child(s)
		slots.append(s)
		if i == FOODS - 1: bar.add_child(UI.spacer(6))
	pinned = hud.settings.get_value("quick", "pinned", {})

	toasts.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT, PRESET_MODE_MINSIZE, int(EDGE))
	toasts.grow_horizontal = GROW_DIRECTION_BEGIN
	toasts.grow_vertical = GROW_DIRECTION_BOTH
	add_child(toasts)
	add_child(window)

	over_title = UI.text("", "huge")
	over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_bar = UI.bar(0.0, 1.0, UI.BAD)
	over_bar.custom_minimum_size.x = 220
	over_bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	over.add_child(over_title)
	over.add_child(over_bar)
	over.set_anchors_and_offsets_preset(PRESET_CENTER)
	over.anchor_top = 0.3
	over.anchor_bottom = 0.3
	over.grow_horizontal = GROW_DIRECTION_BOTH
	over.grow_vertical = GROW_DIRECTION_BOTH
	over.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(over)
	over.hide()

func start() -> void:
	shown = ""
	toasts.clear()
	places.fill("")
	for m: Dictionary in meters.values(): m.shown = 0.0
	slow = 0.0

func add_meter(name_of: String, sign_of: String, color: Color, value: Callable, fine: float) -> void:
	if meters.has(name_of): meters[name_of].gauge.queue_free()
	var g := UIGauge.new(sign_of, color, 58.0 if name_of == "Health" else 44.0)
	g.hide()
	gauges.add_child(g)
	meters[name_of] = {"gauge": g, "value": value, "fine": fine, "shown": 0.0}

# ------------------------------------------------------------ quick bar
func can_use(item: String) -> bool: return Items.FOOD.has(item) or Items.TOOLS.has(item) or Items.DATA.get(item, {}).has("medicine")

func pin(d: Dictionary, place: int) -> void:
	if d.has("quick"):      # changing places
		var from: int = d.quick
		if places[place] != "": pinned[from] = places[place]
		else: pinned.erase(from)
	for k: int in pinned.keys(): if pinned[k] == d.item: pinned.erase(k)
	pinned[place] = d.item
	_keep()

func _keep() -> void:
	hud.keep("quick", "pinned", pinned)
	places.fill("")
	shown = ""
	refresh()

## Pinned things keep their place. The rest keeps the place it has, and new things take the first free one of their sort
func _arrange(have: Dictionary) -> void:
	var here := {}
	for i in QUICK:
		if pinned.has(i): places[i] = pinned[i]
		elif have.get(places[i], 0) <= 0 or pinned.values().has(places[i]): places[i] = ""
		if places[i] != "": here[places[i]] = true
	for k: String in ["berries", "cooked_meat", "raw_meat"] + Items.ORDER:
		if here.has(k) or have.get(k, 0) <= 0: continue
		var food := Items.FOOD.has(k)
		if not food and not Items.TOOLS.has(k): continue
		var mine: Array = range(FOODS) if food else range(FOODS, QUICK)
		if k in ["berries", "cooked_meat", "raw_meat"]: mine.push_front(["berries", "cooked_meat", "raw_meat"].find(k))
		for i: int in mine:
			if places[i] == "" and not pinned.has(i):
				places[i] = k
				here[k] = true
				break

func refresh() -> void:
	var have: Dictionary = main.me.bag
	var now: String = str(have) + main.me.hold + hud.open
	if now == shown: return
	shown = now
	_arrange(have)
	var craft: Object = main.mod.get("craft")
	for i in QUICK:
		var k := places[i]
		var n: int = have.get(k, 0)
		var wear: float = craft.wear_of(k) if craft and craft.has_method("wear_of") and k != "" and Items.TOOLS.has(k) else -1.0
		slots[i].put(k, n if not Items.TOOLS.has(k) else 1, k != "" and main.me.hold == k, wear)
		slots[i].disabled = k != "" and n <= 0
	var all := hud.open in ["bag", "craft"]
	for i in QUICK: slots[i].visible = all or places[i] != ""

func quick(i: int) -> void:
	if i < 0 or i >= QUICK or places[i] == "" or main.me.dead: return
	use_item(places[i])

## Eats food, takes a tool in the hand or puts it away, opens the health screen for medicine
func use_item(k: String) -> void:
	if main.me.bag.get(k, 0) <= 0: return
	if Items.FOOD.has(k): main.ask("eat", k)
	elif Items.TOOLS.has(k): main.hold("" if main.me.hold == k else k)
	elif Items.DATA.get(k, {}).has("medicine") and hud.open != "health": hud.toggle_screen("health")

func tool_wheel() -> void:
	if is_instance_valid(wheel): return
	var list := [{"icon": "hand", "name": "Empty hands", "act": func() -> void: main.hold("")}]
	var at := 0
	for k: String in Items.ORDER:
		if not Items.TOOLS.has(k) or main.me.bag.get(k, 0) <= 0 or list.size() > 11: continue
		if main.me.hold == k: at = list.size()
		list.append({"icon": k, "name": UI.item_name(k), "act": func() -> void: main.hold(k)})
	if list.size() > 1: wheel = UI.radial(list, at)

# ------------------------------------------------------------ every frame
func _process(dt: float) -> void:
	if main.me == null or not main.playing: return
	if is_instance_valid(wheel) and not Input.is_physical_key_pressed(KEY_TAB) and DisplayServer.get_name() != "headless": wheel.pick()
	var all := hud.open == "health" or is_instance_valid(wheel)
	for k: String in meters:
		var m: Dictionary = meters[k]
		var v: float = m.value.call()
		var g: UIGauge = m.gauge
		g.put(v)
		m.shown = move_toward(m.shown, 1.0 if all or v < m.fine and not main.me.dead else 0.0, dt * (5.0 if v < m.fine else 0.7))
		g.visible = m.shown > 0.0
		g.modulate.a = minf(1.0, m.shown * 1.4)
	_show_prompt()
	_show_end(dt)
	signs.queue_redraw()
	slow -= dt
	if slow > 0.0: return
	slow = 0.25
	for k: String in meters: meters[k].gauge.tooltip_text = "%s  %d%%" % [k, roundi(meters[k].gauge.part * 100.0)]
	var sky: Object = main.mod.sky
	var falls := "storm" if sky.storm > 0.5 else "snow" if sky.snow > 0.15 else "rain" if sky.rain > 0.15 else "fog" if sky.fog > 0.4 else ""
	dial.put(main.clock, main.days, sky.season, sky.year_part, falls, sky.temperature(main.me.position))
	_show_effects()
	refresh()

func on_screen(p: Vector2) -> Vector2: return get_viewport().get_canvas_transform() * p / hud.scale.x

func place_of(r: Dictionary) -> Vector2:
	if r.has("pos"): return r.pos
	if r.has("id"):
		var id: Variant = r.id
		match r.do:
			"gather": if main.island.things.has(id): return main.island.things[id].pos
			"cook", "fuel": if main.fires.has(id): return main.fires[id].position
			"object": if main.mod.objects.all.has(id): return main.mod.objects.all[id].pos
		if main.actors.has(id): return main.actors[id].position
	return main.me.position

func _show_prompt() -> void:
	var r := hud.target
	var on: bool = main.hint != "" and hud.open == "" and not main.me.dead and not hud.pause.visible
	prompt.visible = on
	if not on: return
	prompt.say(main.hint, r.get("pointed", false))
	var point := place_of(r)
	var at := on_screen(point + Vector2.UP * 34.0)
	# Keep the prompt clear of the head when facing down the screen.
	var head := on_screen(main.me.position + Vector2.UP * 43.0)
	if absf(at.x - head.x) < prompt.size.x * 0.5 + 26.0: at.y = minf(at.y, head.y - 14.0)
	var p := at - prompt.size * Vector2(0.5, 1.0)
	prompt.position = p.clamp(Vector2(8, 8), size - prompt.size - Vector2(8, 90)).round()

func _show_end(dt: float) -> void:
	var a: Actor = main.me
	var down := a.much("down") > 0.0 and not a.dead
	over.visible = a.dead or down
	if not over.visible:
		over.modulate.a = 0.0
		return
	over.modulate.a = move_toward(over.modulate.a, 1.0, dt * 1.2)
	over_title.text = "You died" if a.dead else "You are down"
	var left: Variant = a.traits.get("down", 0.0)
	over_bar.visible = down and left is float
	if over_bar.visible: over_bar.value = left

## What is wrong with the player: from what everybody can see, the body, and any module with  effects() -> [{"icon", "name", "bad": 0..1, "tip": [[sign, words]], "about", "good"}]
func _show_effects() -> void:
	var list := []
	var names := {}
	var add := func(e: Dictionary) -> void:
		if names.has(e.name): return
		names[e.name] = true
		list.append(e)
	for m: Module in main.mod.values():
		if m.has_method("effects"): for e: Dictionary in m.effects(): add.call(e)
	var a: Actor = main.me
	if not main.mod.medical.has_method("effects"):
		var hurt := Actor.parts_of(a.traits.get("wounds"))
		if not hurt.is_empty(): add.call({"icon": "bleeding", "name": "Wounded", "bad": hurt.values().max(), "tip": hurt.keys().map(func(p: String) -> Array: return ["pain", p.replace("_", " ").capitalize()])})
		for e: Array in [["limp", "broken_bone", "Limping"], ["wet", "wet", "Wet"], ["cold", "cold", "Cold"], ["burnt", "heat", "Sunburnt"], ["faint", "dizzy", "Faint"], ["pale", "blood", "Blood loss"]]:
			if a.much(e[0]) > 0.2: add.call({"icon": e[1], "name": e[2], "bad": a.much(e[0])})
		if a.body.starving(): add.call({"icon": "stomach", "name": "Starving", "bad": 1.0})
	while effects.get_child_count() < list.size(): effects.add_child(UIEffect.new("", 34.0))
	for i in effects.get_child_count():
		var c: UIEffect = effects.get_child(i)
		c.visible = i < list.size()
		if i < list.size(): c.put(list[i].icon, list[i].name, list[i].get("bad", 0.5), list[i].get("tip", []), list[i].get("about", ""), list[i].get("good", false))

## Names over friends; arrows at the edge towards those who are off the screen, and towards the last campfire
func _draw_signs() -> void:
	if main.me == null: return
	var f := UILook.font(600)
	var inner := Rect2(Vector2(40, 40), size - Vector2(80, 80))
	var goals := []
	for a: Actor in main.players():
		if a == main.me: continue
		var p := on_screen(a.position + Vector2(0, -52))
		var c := UI.BAD if a.dead or a.much("down") > 0.0 else UI.INK
		if Rect2(Vector2.ZERO, size).has_point(p):
			var w := f.get_string_size(a.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			signs.draw_string_outline(f, p - Vector2(w * 0.5, 0), a.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(0.03, 0.05, 0.05, 0.7))
			signs.draw_string(f, p - Vector2(w * 0.5, 0), a.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c)
			if a.hp < 99.0:
				signs.draw_rect(Rect2(p + Vector2(-19, 4), Vector2(38, 4)), Color(0.04, 0.06, 0.06, 0.7))
				signs.draw_rect(Rect2(p + Vector2(-18, 5), Vector2(36.0 * a.hp / 100.0, 2)), UILook.METER.health)
		else: goals.append([a.position, "friend", a.title, c])
	var fire: Thing = null
	for t: Thing in main.fires.values(): if fire == null or t.position.distance_to(main.me.position) < fire.position.distance_to(main.me.position): fire = t
	if fire and fire.position.distance_to(main.me.position) > FAR * Art.M: goals.append([fire.position, "fire", "", Color(UILook.FIRE.lightened(0.25), 0.9)])
	for g: Array in goals:
		var p := on_screen(g[0])
		if inner.has_point(p): continue
		var mid := size * 0.5
		var d := p - mid
		var k := minf((inner.size.x * 0.5) / maxf(absf(d.x), 0.01), (inner.size.y * 0.5) / maxf(absf(d.y), 0.01))
		var at := mid + d * k
		if at.y > size.y - 90.0 and absf(at.x - mid.x) < 290.0: at.y = size.y - 92.0
		signs.draw_circle(at, 16.0, Color(0.045, 0.068, 0.07, 0.78), true, -1.0, true)
		signs.draw_texture_rect(UI.icon(g[1]), Rect2(at - Vector2(9, 9), Vector2(18, 18)), false, g[3])
		signs.draw_set_transform(at + d.normalized() * 21.0, d.angle())
		signs.draw_colored_polygon(PackedVector2Array([Vector2(6, 0), Vector2(-2, -5), Vector2(-2, 5)]), g[3])
		signs.draw_set_transform(Vector2.ZERO)
		var m: float = g[0].distance_to(main.me.position) / Art.M
		var says: String = (g[2] + "  " if g[2] != "" else "") + ("%d m" % (roundi(m / 5.0) * 5) if m < 1000.0 else "%.1f km" % (m / 1000.0))
		var w := f.get_string_size(says, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var x := clampf(at.x - w * 0.5, 6.0, size.x - w - 6.0)
		var y := at.y - 24.0 if at.y > mid.y else at.y + 34.0
		signs.draw_string_outline(f, Vector2(x, y), says, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color(0.03, 0.05, 0.05, 0.7))
		signs.draw_string(f, Vector2(x, y), says, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.INK)
