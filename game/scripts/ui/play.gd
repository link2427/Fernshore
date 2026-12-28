class_name HudPlay extends Control
## What is on the screen while playing. Only what matters now is shown: meters that are fine fade away.

const Workshop := preload("res://scripts/making/workshop.gd")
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
var veil := ColorRect.new()
var left := VBoxContainer.new()
var offhand := UISlot.new()
var strapped := UIPrompt.new("B", "")
var guide_title := UI.text("", "tiny", UI.FIRE)
var guide_task := UI.text("")
var guide_detail := UI.text("", "small", UI.QUIET)
var guide: PanelContainer
var ready_for := UI.text("", "small")
var selected := UI.text("", "small", UI.FIRE)
var gear: PanelContainer
var recharge := UI.bar(0, 1)
var day_words := UI.text("", "world")
var season_words := UI.text("", "world", UI.QUIET)
var urgent := UI.text("", "world", UI.BAD.lightened(0.25))
var rescue_words := UI.text("", "world")
var aided := UI.bar(0, 1)
var combat := false
var threat_angle := 0.0
var threat := 0.0
var immersed := false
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
	add_child(strapped)
	strapped.hide()

	guide = UI.card(UI.column([guide_title, guide_task, guide_detail], 2), "Glass")
	guide.add_theme_stylebox_override("panel", UILook.wide(UILook.box(UILook.GLASS, 8, 4, UILook.EDGE), 14, 10))
	guide.position = Vector2(EDGE, EDGE)
	add_child(guide)
	guide.hide()
	for c: Label in [day_words, season_words]:
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c.add_theme_font_size_override("font_size", 16 if c == day_words else 13)
		add_child(c)
	urgent.add_theme_font_size_override("font_size", 15)
	add_child(urgent)
	urgent.hide()

	dial.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, int(EDGE))
	dial.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(dial)

	left.add_child(effects)
	left.add_child(gauges)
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
		s.key_name = hud.key_name(KEY_1 + i)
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
	offhand.bare = "hand"
	offhand.focus_mode = FOCUS_NONE
	offhand.pressed.connect(func() -> void: main.ask("hands_cycle"))
	bar.add_child(offhand)
	for l: Label in [ready_for, selected]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	recharge.custom_minimum_size = Vector2(98, 4)
	gear = UI.card(UI.column([selected, ready_for, recharge], 1), "Glass")
	gear.hide()
	add_child(gear)
	veil.color = Color("030b0ac2")
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_STOP
	veil.hide()
	add_child(veil)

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
	rescue_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over.add_child(rescue_words)
	aided.custom_minimum_size = Vector2(220, 6)
	aided.size_flags_horizontal = SIZE_SHRINK_CENTER
	over.add_child(aided)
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
	threat = 0.0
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
	var equipped: String = main.me.traits.get("offhand", "")
	var now: String = str(have) + main.me.hold + equipped + hud.open
	if now != shown:
		shown = now
		_arrange(have)
	var craft: Object = main.mod.get("craft")
	for i in QUICK:
		var k := places[i]
		var n: int = have.get(k, 0)
		var wear: float = craft.wear_of(k) if craft and craft.has_method("wear_of") and k != "" and Items.TOOLS.has(k) else -1.0
		slots[i].put(k, n if not Items.TOOLS.has(k) else 1, k != "" and main.me.hold == k, wear)
		if craft and k != "": slots[i].facts = craft.facts(main.me, k)
		slots[i].disabled = k != "" and n <= 0
	for i in QUICK:
		slots[i].visible = places[i] != "" and places[i] != equipped
		slots[i].key_name = hud.key_name(KEY_1 + i)
	offhand.visible = equipped != "" or ["torch", "basket", "shield"].any(func(k: String) -> bool: return have.get(k, 0) > 0)
	if offhand.visible:
		offhand.key_name = hud.key_name(KEY_G)
		offhand.put(equipped, 1, false, craft.wear_of(equipped) if craft and equipped != "" else -1.0)
		if equipped.is_empty(): offhand.tooltip_text = "Cycle left hand"
		else: offhand.facts = craft.facts(main.me, equipped)
	bar.get_child(FOODS).visible = places.slice(0, FOODS).any(func(k: String) -> bool: return k != "") and places.slice(FOODS).any(func(k: String) -> bool: return k != "")
	var side := 42 if size.x < 1120 else UILook.SLOT
	for s: UISlot in slots + [offhand]: s.custom_minimum_size = Vector2(side, side)
	bar.reset_size()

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
	if is_instance_valid(wheel) and not Input.is_physical_key_pressed(main.bindings.physical(KEY_TAB)) and DisplayServer.get_name() != "headless": wheel.pick()
	immersed = Prefs.get_it("immersive")
	var all := hud.open == "health" or is_instance_valid(wheel)
	var quiet := immersed or hud.open != "" or hud.pause.visible
	dial.visible = not quiet
	day_words.visible = not quiet
	season_words.visible = not quiet
	left.visible = not quiet
	bar.visible = not quiet and not main.me.dead
	toasts.visible = not hud.pause.visible and hud.open == ""
	threat = move_toward(threat, 0.0, dt * 1.3)
	_held(quiet)
	urgent.visible = urgent.text != "" and hud.open == "" and not hud.pause.visible
	for k: String in meters:
		var m: Dictionary = meters[k]
		var v: float = m.value.call()
		var g: UIGauge = m.gauge
		g.put(v)
		m.shown = move_toward(m.shown, 1.0 if all or (v < m.fine or k in ["Health", "Stamina"]) and not main.me.dead else 0.0, dt * (5.0 if v < m.fine else 0.7))
		g.visible = m.shown > 0.0
		g.modulate.a = minf(1.0, m.shown * 1.4)
	_show_prompt()
	_show_end(dt)
	signs.queue_redraw()
	slow -= dt
	if slow > 0.0: return
	slow = 0.25
	for k: String in meters: meters[k].gauge.tooltip_text = "%s  %d%%" % [k, roundi(meters[k].gauge.part * 100.0)]
	combat = main.mod.hunt.danger_near(main.me.position) > 0.7
	var sky: Object = main.mod.sky
	var falls := "storm" if sky.storm > 0.5 else "snow" if sky.snow > 0.15 else "rain" if sky.rain > 0.15 else "fog" if sky.fog > 0.4 else ""
	dial.put(main.clock, main.days, sky.season, sky.year_part, falls, sky.temperature(main.me.position))
	var minutes := int(main.clock * 1440.0)
	day_words.text = "Day %d   ·   %02d:%02d" % [main.days, minutes / 60, minutes % 60]
	season_words.text = "%s   ·   %d °C" % [["Spring", "Summer", "Autumn", "Winter"][sky.season], dial.degrees]
	for label: Label in [day_words, season_words]:
		label.reset_size()
		label.position = Vector2(size.x - EDGE - 86 - label.size.x, EDGE + (14 if label == day_words else 38))
	_show_effects()
	_guide(quiet)
	refresh()

func on_screen(p: Vector2, up := 0.0) -> Vector2:
	if main.me and p == main.me.position: up += main.mod.build.feet(main.me)
	return main.screen_point(p, up) / hud.scale.x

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
	var free: bool = hud.open.is_empty() and not main.me.dead and main.me.much("down") <= 0.0 and not hud.pause.visible
	var fighting: bool = combat or main.mod.hunt.draw >= 0 or main.mod.hunt.brace or threat > 0.0 or (main.me.swing > 0 and main.use_wait <= 0)
	var can: String = main.mod.hands.hint(main.me) if free and not fighting and not immersed else ""
	prompt.visible = free and main.hint != "" and (not fighting or r.get("do") == "coop_help" or main.engaged)
	strapped.visible = free and can != ""
	if not prompt.visible and not strapped.visible: return
	var p := place_of(r)
	var lift := 2.1 if p == main.me.position else 1.1
	if r.get("do") == "object" and p != main.me.position:
		var obj: Dictionary = main.mod.objects.all.get(r.get("id"), {})
		var level: int = obj.get("data", {}).get("level", 0)
		if obj.get("kind") == "stairs": level = main.mod.build.storey(main.me)
		lift += Build.STOREY * level
	elif r.get("do") == "coop_help" and p != main.me.position:
		var ally: Actor = main.actors.get(r.get("id"))
		if ally: lift += main.mod.build.feet(ally)
	var at := on_screen(p, lift)
	if prompt.visible:
		prompt.say(main.hint, hud.key_name(KEY_E))
		var repeat: float = 1.0 - clampf(main.use_wait / main.USE_WAIT, 0.0, 1.0)
		var id: Variant = r.get("id")
		var friend: Actor = main.actors.get(id) if id is int and r.get("do") == "coop_help" else null
		if friend and friend.much("down") > 0.0:
			prompt.say("Hold to revive  ·  %d s" % ceili(90 * friend.much("down")), hud.key_name(KEY_E))
			prompt.progress(friend.much("rescue"))
		else: prompt.progress(repeat if repeat < 1 and not main.repeat_target.is_empty() else -1.0)
		# Keep the character's silhouette and hands clear, even at the closest zoom.
		var feet := on_screen(main.me.position)
		var head := on_screen(main.me.position, 2.1)
		var safe := Rect2(head - Vector2(52, 14), Vector2(104, maxf(42, feet.y - head.y) + 36))
		var start := at - prompt.size * Vector2(0.5, 1)
		if safe.intersects(Rect2(start, prompt.size)):
			if at.y > feet.y: start.y = safe.end.y
			elif absf(at.x - head.x) > 48:
				start.x = safe.end.x if at.x > head.x else safe.position.x - prompt.size.x
			else: start.y = safe.position.y - prompt.size.y
		prompt.position = start.clamp(Vector2(8, 52), size - prompt.size - Vector2(8, 100)).round()
	if strapped.visible:
		strapped.say(can, hud.key_name(KEY_B))
		var above := gear.position.y - 5 if gear.visible else size.y - EDGE
		strapped.position = Vector2(size.x - EDGE - strapped.size.x, above - strapped.size.y).round()

func _show_end(dt: float) -> void:
	var a: Actor = main.me
	var down := a.much("down") > 0.0 and not a.dead
	over.visible = a.dead or down
	if not over.visible:
		over.modulate.a = 0.0
		return
	over.modulate.a = move_toward(over.modulate.a, 1.0, dt * 1.2)
	over_title.text = "You died" if a.dead else "You are down"
	over_bar.visible = down
	if down: over_bar.value = a.much("down")
	rescue_words.visible = down
	rescue_words.text = "Help needed   ·   %d s   ·   %d%% revived" % [ceili(a.much("down") * 90), roundi(a.much("rescue") * 100)]
	aided.visible = down and a.much("rescue") > 0.0
	aided.value = a.much("rescue")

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
	var alarm := ""
	for e: Dictionary in list:
		if e.get("bad", 0.0) > 0.5 and not e.get("good", false):
			alarm = e.name
			break
	if a.body.water < 12: alarm = "Dehydrated"
	if a.body.starving(): alarm = "Starving"
	if a.hp < 20: alarm = "Critical condition"
	urgent.text = "%s   ·   %s  Health" % [alarm, hud.key_name(KEY_H)] if alarm != "" and not a.dead else ""
	urgent.position = Vector2(EDGE, size.y - 35 - left.size.y - EDGE)
	while effects.get_child_count() < list.size(): effects.add_child(UIEffect.new("", 34.0))
	for i in effects.get_child_count():
		var c: UIEffect = effects.get_child(i)
		c.visible = i < list.size()
		if i < list.size(): c.put(list[i].icon, list[i].name, list[i].get("bad", 0.5), list[i].get("tip", []), list[i].get("about", ""), list[i].get("good", false))

## Names over friends; arrows at the edge towards those who are off the screen, and towards the last campfire
func _draw_signs() -> void:
	if main.me == null: return
	if threat > 0.0: _impact()
	if immersed or hud.open != "" or hud.pause.visible: return
	_compass()
	var f := UILook.font(600)
	var inner := Rect2(Vector2(40, 40), size - Vector2(80, 80))
	var goals := []
	for a: Actor in main.players():
		if a == main.me: continue
		var p := on_screen(a.position, 2.15 + main.mod.build.feet(a))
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
	if fire and fire.position.distance_to(main.me.position) > FAR * Art.M and main.mod.map.seen(fire.position): goals.append([fire.position, "fire", "", Color(UILook.FIRE.lightened(0.25), 0.9)])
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


func _held(quiet: bool) -> void:
	gear.visible = false
	if bar.visible and (size.x - bar.size.x) * 0.5 < gauges.size.x + EDGE:
		left.position.y = size.y - EDGE - bar.size.y - 8 - left.size.y
	else: left.position.y = size.y - EDGE - left.size.y
	if quiet or main.me.dead or main.me.much("down") > 0.0: return
	var a: Actor = main.me
	var r: Dictionary = main.mod.hunt.readout()
	var detail: String = r.action
	var part: float = r.draw if r.draw >= 0.0 else r.recovery
	var title: String = UI.item_name(a.hold) if a.hold != "" else ""
	if r.ammo >= 0: title += "   ·   %d left" % r.ammo
	if a.traits.has("carrying") or a.traits.has("hauling"):
		var other: Actor = main.actors.get(a.traits.get("carrying", 0))
		title = "Carrying " + other.title if is_instance_valid(other) else "Hauling log"
		detail = "%s   Put down" % hud.key_name(KEY_X)
	elif a.traits.has("carry"):
		var what: Variant = a.traits.carry
		title = "Carrying " + UI.item_name(what) if what is String else "Carrying"
		detail = "%s   Put down" % hud.key_name(KEY_B)
	elif r.roll < 1.0 and detail == "" and r.roll > 0.0:
		detail = "Recovering dodge"
		part = r.roll
	elif detail == "" and a.winded: detail = "Winded"
	elif detail == "" and a.traits.has("crawl"): detail = "Crawling"
	elif detail == "" and a.traits.has("crouch"): detail = "Crouched"
	elif detail == "" and title != "": detail = "%s   Change tool" % hud.key_name(KEY_Q)
	if detail == "" and title == "": return
	gear.show()
	ready_for.text = detail
	ready_for.visible = detail != ""
	selected.text = title
	selected.visible = title != ""
	recharge.visible = r.draw >= 0.0 or part < 1.0
	recharge.value = clampf(part, 0.0, 1.0)
	gear.reset_size()
	var shift := 0.0 if not bar.visible or (size.x - bar.size.x) * 0.5 > gear.size.x + EDGE + 8 else bar.size.y + 8
	gear.position = size - gear.size - Vector2(EDGE, EDGE + shift)


func _guide(quiet: bool) -> void:
	var a: Actor = main.me
	var craft: Object = main.mod.craft
	var task: String = craft.tracking()
	var heading := ""
	var detail := ""
	if task != "":
		heading = "TRACKED RECIPE     ·     %s  CRAFT" % hud.key_name(KEY_C)
		detail = task.get_slice("·", 1).strip_edges()
		task = task.get_slice("·", 0).strip_edges()
	elif Prefs.get_it("guide"):
		heading = "FIRST CAMP     ·     %s  CONTROLS" % hud.key_name(KEY_F1)
		var seen: Dictionary = craft.of(a).seen
		var recipe := "axe" if not seen.has("axe") and not a.bag.has("axe") else "campfire"
		var goal := "Make an axe" if recipe == "axe" else "Light a campfire"
		if main.days <= 2 and main.fires.is_empty():
			var list := PackedStringArray()
			var ready := true
			var cost: Dictionary = Workshop.costs(recipe, Workshop.parts(recipe, a.bag, {}))
			for key: String in cost:
				var n: int = cost[key]
				var have: int = a.bag.get(key, 0)
				ready = ready and have >= n
				list.append("%s %d/%d" % [UI.item_name(key), mini(have, n), n])
			task = "%s   ·   %s" % [hud.key_name(KEY_C), goal] if ready else goal
			detail = "Choose the recipe in Craft" if ready else "   ".join(list)
			if not ready and a.bag.is_empty():
				task = "%s   Move     %s   Gather" % ["".join([hud.key_name(KEY_W), hud.key_name(KEY_A), hud.key_name(KEY_S), hud.key_name(KEY_D)]), hud.key_name(KEY_E)]
				detail = "Look for sticks, stones and fibre"
		elif main.days == 1:
			heading = "AT CAMP     ·     %s  CONTROLS" % hud.key_name(KEY_F1)
			task = "%s   Cook    %s   Build    %s   Rest" % [hud.key_name(KEY_U), hud.key_name(KEY_V), hud.key_name(KEY_Z)]
			detail = "%s   Bag     %s   Health     %s   Journal" % [hud.key_name(KEY_I), hud.key_name(KEY_H), hud.key_name(KEY_J)]
	guide.visible = not quiet and not a.dead and task != "" and a.much("down") == 0.0
	if not guide.visible: return
	guide_title.text = heading
	guide_task.text = task
	var width := clampf(size.x * 0.215, 208, 288)
	guide_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_detail.custom_minimum_size.x = width
	guide_detail.text = detail
	guide_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_task.custom_minimum_size.x = width
	guide.reset_size()

func struck(from: Vector2) -> void:
	if main.me == null or not from.is_finite(): return
	var projected := on_screen(from) - on_screen(main.me.position)
	if projected.length() < 1.0: return
	threat_angle = projected.angle()
	threat = 1.0

func _impact() -> void:
	var at := on_screen(main.me.position, 0.9)
	var r := 82.0 + 15.0 * threat
	var ink := Color(UI.BAD, minf(threat * 2, 1))
	signs.draw_arc(at, r, threat_angle - 0.39, threat_angle + 0.39, 24, Color(UILook.PAPER, 0.66 * threat), 10, true)
	signs.draw_arc(at, r, threat_angle - 0.36, threat_angle + 0.36, 24, ink, 5, true)
	var d := Vector2.from_angle(threat_angle)
	var p := at + d * (r + 5)
	signs.draw_colored_polygon(PackedVector2Array([p + d * 11, p + d.orthogonal() * 7, p - d.orthogonal() * 7]), ink)

## Bearings use the same island north as the chart. Only known features get labels.
func _compass() -> void:
	var centre := Vector2(size.x * 0.5, 39)
	var step := clampf(size.x * 0.063, 51, 85)
	var bearing: float = main.me.ahead().angle() + PI * 0.5
	var f := UILook.font(600)
	var directions := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	for k in 32:
		var x := wrapf(k - bearing * 32.0 / TAU, -16, 16) * step * 0.25
		if absf(x) > step * 2.15: continue
		var c := Color(UI.FIRE if k == 0 else UI.INK, 1 - smoothstep(step * 1.56, step * 2.15, absf(x)))
		var p := centre + Vector2(x, 0)
		signs.draw_line(p, p + Vector2.DOWN * (9 if k % 4 == 0 else 4), Color(UILook.PAPER, c.a * 0.75), 3)
		signs.draw_line(p, p + Vector2.DOWN * (9 if k % 4 == 0 else 4), c, 1)
		if k % 4 != 0: continue
		var label: String = directions[k / 4]
		signs.draw_string_outline(f, p - Vector2(17, 4), label, HORIZONTAL_ALIGNMENT_CENTER, 34, 14, 5, Color(UILook.PAPER, c.a * 0.80))
		signs.draw_string(f, p - Vector2(17, 4), label, HORIZONTAL_ALIGNMENT_CENTER, 34, 14, c)
	signs.draw_colored_polygon(PackedVector2Array([centre + Vector2(-4, -25), centre + Vector2(4, -25), centre + Vector2(0, -19)]), UI.FIRE)
	if main.me.position.x > 199000: return
	var atlas: Atlas = main.mod.map
	var focus: Array = []
	var nearest := INF
	for mark: Array in atlas.mine.marks:
		var title: String = mark[2] if mark.size() > 2 else Atlas.SIGNS[mark[1]]
		var distance: float = main.me.position.distance_to(mark[0])
		if distance < nearest:
			focus = [mark[0], title]
			nearest = distance
	if main.island is World3:
		for m: Dictionary in main.island.marks:
			if not atlas.seen(m.pos): continue
			var distance: float = main.me.position.distance_to(m.pos)
			if distance < nearest:
				nearest = distance
				focus = [m.pos, m.name]
	if atlas.focused.is_finite():
		focus = [atlas.focused, atlas.route_name]
		nearest = main.me.position.distance_to(atlas.focused)
	if focus.is_empty(): return
	var delta: Vector2 = focus[0] - main.me.position
	var turn := wrapf(delta.angle() + PI * 0.5 - bearing, -PI, PI)
	var tag := "%s   ·   %d m" % [focus[1], roundi(nearest / Art.M)]
	if absf(turn) > PI * 0.46: tag = "‹   " + tag if turn < 0 else tag + "   ›"
	var x := clampf(turn / (PI * 0.25), -1.8, 1.8) * step
	var pin := centre + Vector2(x, 11)
	signs.draw_colored_polygon(PackedVector2Array([pin + Vector2.UP * 4, pin + Vector2.RIGHT * 4, pin + Vector2.DOWN * 4, pin + Vector2.LEFT * 4]), UI.FIRE)
	signs.draw_string_outline(f, centre + Vector2(-140, 31), tag, HORIZONTAL_ALIGNMENT_CENTER, 280, 13, 5, UILook.GLASS)
	signs.draw_string(f, centre + Vector2(-140, 31), tag, HORIZONTAL_ALIGNMENT_CENTER, 280, 13, UI.INK)

func controls() -> Control:
	var panels := []
	var move := " ".join([hud.key_name(KEY_W), hud.key_name(KEY_A), hud.key_name(KEY_S), hud.key_name(KEY_D)])
	for chapter: Array in [
		["Movement", [[move, "Move"], [KEY_SHIFT, "Sprint"], [KEY_CTRL, "Crouch or dive"], [hud.key_name(KEY_SHIFT) + " + " + hud.key_name(KEY_CTRL), "Crawl"], [KEY_ALT, "Dodge"], [hud.key_name(KEY_EQUAL) + " / " + hud.key_name(KEY_MINUS), "Zoom"]]],
		["Hands", [[KEY_E, "Use or hold to repeat"], [KEY_B, "Lift, pass or put down"], [hud.key_name(KEY_SHIFT) + " + " + hud.key_name(KEY_B), "Toss"], [KEY_G, "Change left hand"], [KEY_TAB, "Hold for tool wheel"], [KEY_Q, "Next tool"]]],
		["Combat", [["Click / " + hud.key_name(KEY_SPACE), "Strike or draw"], [hud.key_name(KEY_F) + " / RMB", "Guard or brace"], [hud.key_name(KEY_F) + " + Click", "Heavy strike"], [KEY_R, "Throw spear or bash"], [hud.key_name(KEY_1) + " – " + hud.key_name(KEY_9), "Use quick slot"], [KEY_H, "Check wounds"]]],
		["Camp", [[KEY_I, "Open bag"], [KEY_C, "Craft and track"], [KEY_U, "Cook by a fire"], [KEY_V, "Build"], [KEY_R, "Rotate or use boat"], [KEY_Z, "Sleep"]]],
		["Fieldwork", [[KEY_J, "Journal and notes"], [KEY_M, "Bark map"], [KEY_T, "Tamed animals"], [KEY_X, "Carry or put down"], [hud.key_name(KEY_SHIFT) + " + " + hud.key_name(KEY_X), "Treat ally"], [KEY_E, "Hold to revive"], [KEY_L, "Appearance"]]],
		["Interface", [[KEY_F1, "Field controls"], [KEY_F2, "Immersive view"], ["Esc", "Close or pause"], ["Drag item", "Pin to quick slot"], ["Right click", "Unpin quick slot"]]]]:
		var lines := [UI.text(chapter[0], "heading", UI.FIRE)]
		for pair: Array in chapter[1]:
			var cap := UI.key(hud.key_name(pair[0]) if pair[0] is int else pair[0])
			lines.append(UI.row([cap, UI.text(pair[1], "small")]))
		panels.append(UI.card(UI.column(lines, 5)))
	return UI.column([UI.grid(panels, 3), UI.row([UI.text("Change bindings in Settings", "small", UI.QUIET), UI.spacer(), UI.text("First camp guide", "small"), UI.toggle(Prefs.get_it("guide"), func(on: bool) -> void: Prefs.set_it("guide", on))])])
