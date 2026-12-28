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

static func fact(label: String, value: String) -> Control: return UI.field(label, UI.text(value))
static func meter(label: String, value: float, most := 1.0, color := UI.GOOD) -> Control:
	return UI.field(label, UI.bar(value, most, UI.BAD if color == UI.GOOD and value < most * 0.2 else color))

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

static func slot(item: String, n: int, act := Callable(), chosen := false, facts := {}, age := 0.0) -> Button:
	var b := UI.slot(item, n, act, chosen)
	b.tooltip_text = tip(item, facts, age)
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
		var picked: String = used.get(k, choice.get(k, can[0] if not can.is_empty() else Items.with_tag(k.substr(1))[0]))
		var slots := []
		for i: String in can.slice(0, 6):
			slots.append(slot(i, a.bag[i], func() -> void:
				choice[k] = i
				again.call(), i == picked))
		if slots.is_empty(): slots.append(faint(slot(picked, 1), true))
		rows.append(_need(k, a.bag.get(picked, 0), need[k], slots))
	return rows

static func _need(k: String, have: int, want: int, slots: Array) -> Control:
	var label := UI.text(Items.NAMES.get(k, k.capitalize()), "body", UI.QUIET)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.row([label] + [UI.row(slots, 4), wide(UI.text("%d / %d" % [have, want], "body", UI.INK if have >= want else UI.BAD), 52)])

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
			var unload := power == 0.0 and not q.is_empty()
			var n := mini(Build.MILL_BATCH, main.me.bag.get("grain", 0))
			var label := "Unload grain" if unload else "Mill %d grain" % n if n > 0 else "Mill grain"
			var mill := UI.button(label, func() -> void: main.ask("build_unload" if unload else "build_mill", o.id))
			mill.disabled = not unload and (power == 0.0 or n == 0 or q.size() >= Buildings.LINE)
			if unload: mill.tooltip_text = "Recover grain from the idle mill."
			elif power == 0.0: mill.tooltip_text = "Needs a turning waterwheel within 6 m."
			elif q.size() >= Buildings.LINE: mill.tooltip_text = "Mill full"
			elif n == 0: mill.tooltip_text = "Needs grain"
			else: mill.tooltip_text = "%d flour · %d s" % [n, ceili(Build.mill_time(n) / power)]
			list.append(UI.field("%s  %d%%" % [name, roundi(power * 100.0)], mill))
		else:
			list.append(fact(name, "+%d%% speed" % roundi(power * 100.0) if power > 0.0 else "Hand powered"))
	if b.has("burn"):
		var left: float = maxf(0.0, o.data.get("burn", 0.0) - build.now())
		var add := UI.button("Add fuel", func() -> void: main.ask("build_fuel", o.id), "normal", build.fuel_for(main.me))
		add.disabled = build.fuel_for(main.me) == ""
		list.append(UI.row([wide(UI.text("Fuel", "body", UI.QUIET), 44), UI.bar(left, b.burn, UI.WARN), add]))
	var line := []
	for w: Dictionary in o.data.get("q", []):
		var left := Build.remaining(w, build.now())
		line.append(UI.column([slot(w.what, w.make.get(w.what, 1)), wide(UI.bar(w["for"] - left, w["for"]), 48, 6)], 3))
	if not line.is_empty(): list.append(UI.row(line, 6))
	var out: Dictionary = o.data.get("out", {})
	if not out.is_empty():
		var ready := []
		for k: String in out: ready.append(slot(k, out[k], func() -> void: main.ask("build_out", o.id)))
		ready.append(UI.button("Take", func() -> void: main.ask("build_out", o.id), "main"))
		list.append(UI.row(ready, 6))
	return list
