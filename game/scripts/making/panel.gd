class_name MakingPanel extends RefCounted
## Small things the screens of this folder share. All of it is made of UI parts.

static func fill(box: Control, kids: Array) -> void:
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()
	for k: Variant in kids:
		if k is Control: box.add_child(k)

static func wide(c: Control, w: float, h := 0.0) -> Control:
	c.custom_minimum_size = Vector2(w, h)
	return c

static func size_for(main: Node2D) -> Vector2:
	var size: Vector2 = main.hud.game.size
	return (size - Vector2(98, 170)).clamp(Vector2(746, 336), Vector2(1080, 552))

static func pane(box: Control, width: float, height: float) -> ScrollContainer:
	var s := UI.scroll(box, height)
	s.custom_minimum_size.x = width
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s

static func caption(words: String, color := UI.QUIET) -> Label:
	return UI.text(words.to_upper(), "tiny", color)

static func heading(words: String) -> Label:
	var h := UI.text(words, "heading")
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h

static func station(main: Node2D, o: Dictionary) -> Array:
	if o.is_empty(): return []
	return [caption(Buildings.name_of(o.kind), UI.FIRE)] + place(main, o)

static func fact(label: String, value: String) -> Control: return UI.field(label, UI.text(value))
static func meter(label: String, value: float, most := 1.0, color := UI.GOOD) -> Control:
	var bar := UI.bar(value, most, UI.BAD if color == UI.GOOD and value < most * 0.2 else color)
	bar.custom_minimum_size.x = 86
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.field(label, bar)

static func faint(c: Control, yes: bool) -> Control:
	c.modulate.a = 0.45 if yes else 1.0
	return c

## Everything worth knowing about an item, for tooltips
static func tip(item: String, facts := {}, age := 0.0) -> String:
	var d: Dictionary = Items.DATA.get(item, {})
	var t := PackedStringArray([Items.NAMES.get(item, item.capitalize()), "%s kg" % String.num(facts.get("kg", Items.weight(item)), 2)])
	if Items.FOOD.has(item):
		var f: Array = Items.FOOD[item]
		if f[0] > 0.0: t.append("%d kcal   %d g protein" % [f[0], f[1]])
		if f[2] > 0.0: t.append("Water %d" % f[2])
		if d.has("spoil"): t.append("Fresh %d%%" % roundi(clampf(1.0 - age, 0.0, 1.0) * 100.0))
	if d.has("clothes"): t.append("Warmth %s   Rain %d%%   Armour %d%%" % [String.num(d.clothes.warm, 1), d.clothes.dry * 100, d.clothes.armour * 100])
	if d.has("carry"): t.append("+%d kg   +%d l" % [d.carry[0], d.carry[1]])
	if d.has("ranged"): t.append("Damage %d   %s" % [d.ranged.damage, Items.NAMES.get(d.ranged.ammo, "")])
	elif Items.TOOLS.has(item): t.append("Damage %d" % roundi(Items.TOOLS[item][0] * facts.get("dmg", 1.0)))
	if facts.has("wear"): t.append("Wear %d%%" % roundi(facts.wear * 100.0))
	return "\n".join(t)

static func slot(item: String, n: int, act := Callable(), chosen := false, facts := {}, age := 0.0) -> UISlot:
	var b := UI.slot(item, n, act, chosen)
	b.tooltip_text = tip(item, facts, age)
	b.facts = facts
	if facts.has("wear"): b.wear = 1.0 - facts.wear
	if Items.DATA.get(item, {}).has("spoil"): b.tip_more.append(["leaf", "%d%% fresh" % roundi(clampf(1.0 - age, 0.0, 1.0) * 100.0)])
	if Items.DATA.get(item, {}).has("clothes"):
		var c: Dictionary = Items.DATA[item].clothes
		b.tip_more.append(["warmth", "%+.1f°C   %d%% dry   %d%% armour" % [c.warm, c.dry * 100, c.armour * 100]])
	return b

## The row of what something takes. need: {need: how many}; choice is changed when a material is picked, then again() is called
static func needs(a: Actor, need: Dictionary, choice: Dictionary, again: Callable) -> Array:
	var used := Items.pick(need, a.bag, choice)
	var rows := []
	for k: String in need:
		if not k.begins_with("#"):
			var have: int = a.bag.get(k, 0)
			rows.append(_need(k, have, need[k], [slot(k, 1)]))
			continue
		var can: Array = Items.with_tag(k.substr(1)).filter(func(i: String) -> bool: return a.bag.get(i, 0) > 0)
		can = can.filter(func(i: String) -> bool: return a.bag[i] >= need[k]) + can.filter(func(i: String) -> bool: return a.bag[i] < need[k])
		if choice.has(k) and not choice[k] in can: choice.erase(k)
		var picked: String = used.get(k, choice.get(k, can[0] if not can.is_empty() else Items.with_tag(k.substr(1))[0]))
		var slots := []
		for i: String in can.slice(0, 6):
			slots.append(slot(i, a.bag[i], func() -> void:
				choice[k] = i
				again.call(), i == picked))
		if slots.is_empty(): slots.append(faint(slot(picked, 1), true))
		rows.append(_need(k, a.bag.get(picked, 0), need[k], slots, picked))
	return rows

static func _need(k: String, have: int, want: int, slots: Array, picked := "") -> Control:
	var words := UI.item_name(k)
	if picked != "": words += " · " + UI.item_name(picked)
	var label := UI.prose(words, UI.QUIET)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var count := wide(UI.text("%d / %d" % [have, want], "body", UI.INK if have >= want else UI.BAD), 52)
	if slots.size() == 1: return UI.row([label, slots[0], count])
	return UI.column([UI.row([label, count]), UI.flow(slots)], 4)

static func clock(seconds: float) -> String:
	var n := ceili(maxf(0.0, seconds))
	return "%d:%02d" % [n / 60, n % 60]

## The popup lives outside the refreshed station controls. A work timer tick
## must not close it or change which resource the player selected.
static func fuel_choices(main: Node2D, id: int, remaining: float, capacity: float, campfire := false) -> Array:
	var options := []
	for k: String in Items.FUEL:
		var count: int = main.me.bag.get(k, 0)
		if count <= 0: continue
		var after := minf(capacity, remaining + Items.FUEL[k])
		var preview := "%s  ×%d     +%ds  →  %s" % [UI.item_name(k), count, roundi(after - remaining), clock(after)]
		options.append([preview, func() -> void: main.ask("food_fuel" if campfire else "build_fuel", [id, k]), k])
	return options

static func fuel_menu(main: Node2D, id: int, remaining: float, capacity: float, campfire := false) -> Array:
	var list := [UI.field("Fuel left", UI.text(clock(remaining) if remaining > 0 else "Cold", "body", UI.FIRE)), UI.bar(remaining, capacity, UI.FIRE)]
	var options := fuel_choices(main, id, remaining, capacity, campfire)
	if options.is_empty():
		list.append(UI.prose("Bring wood, sticks or dry tinder for fuel.", UI.QUIET))
	else:
		var full := remaining >= capacity - 1.0
		var action := "Fuel full" if full else "Add fuel…" if remaining > 0.0 else "Light fire…"
		var add := UI.button(action, func() -> void: UI.menu(options))
		add.disabled = full
		list.append(add)
	return list

## Work going on in a place: what waits, what is ready, and the fuel
static func place(main: Node2D, o: Dictionary) -> Array:
	var build: Build = main.mod.build
	var b: Dictionary = Buildings.KINDS.get(o.kind, {})
	var list := []
	if o.kind in Build.DRIVES:
		var power := build.wheel(o)
		var name: String = Build.DRIVES[o.kind]
		if o.kind == "workbench":
			var q: Array = o.data.get("q", [])
			var unload := power == 0.0 and q.any(func(w: Dictionary) -> bool: return w.what == "flour")
			var n := mini(Build.MILL_BATCH, main.me.bag.get("grain", 0))
			var label := "Unload grain" if unload else "Mill %d grain" % n if n > 0 else "Mill grain"
			var mill := UI.button(label, func() -> void: main.ask("build_unload" if unload else "build_mill", o.id))
			mill.disabled = not unload and (power == 0.0 or n == 0 or q.size() >= Buildings.LINE)
			if unload: mill.tooltip_text = "Recover nardoo from the idle mill."
			elif power == 0.0: mill.tooltip_text = "Needs a turning waterwheel within 6 m."
			elif q.size() >= Buildings.LINE: mill.tooltip_text = "Mill full"
			elif n == 0: mill.tooltip_text = "Needs grain"
			else: mill.tooltip_text = "%d flour · %d s" % [n, ceili(Build.mill_time(n) / power)]
			list.append(UI.column([fact(name, "%d%%" % roundi(power * 100.0)), mill], 4))
		else:
			list.append(fact(name, "+%d%% speed" % roundi(power * 100.0) if power > 0.0 else "Hand powered"))
	if b.has("burn"):
		var left: float = maxf(0.0, o.data.get("burn", 0.0) - build.now())
		list.append_array(fuel_menu(main, o.id, left, b.burn))
	var line := []
	for w: Dictionary in o.data.get("q", []):
		var left := Build.remaining(w, build.now())
		var eta := clock(w.end - build.now()) if w.end > 0.0 else "Waiting"
		line.append(UI.column([slot(w.what, w.make.get(w.what, 1)), wide(UI.bar(w["for"] - left, w["for"]), 48, 6), UI.text(eta, "tiny", UI.QUIET)], 3))
	if not line.is_empty(): list.append(UI.flow(line))
	var out: Dictionary = o.data.get("out", {})
	if not out.is_empty():
		var ready := []
		for k: String in out: ready.append(slot(k, out[k], func() -> void: main.ask("build_out", o.id)))
		ready.append(UI.button("Take", func() -> void: main.ask("build_out", o.id), "main"))
		list.append(UI.flow(ready))
	return list
