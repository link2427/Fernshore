class_name BagScreen extends RefCounted
## The bag: what you wear, what you carry, and an open chest beside it.

const COLUMNS := 7
var craft: Craft
var picked := ""
var was := ""
var worn: VBoxContainer
var grid: GridContainer
var foot: VBoxContainer
var side: VBoxContainer

func build() -> Control:
	was = ""
	worn = UI.column([], 6)
	grid = UI.grid([], COLUMNS)
	foot = UI.column([], 6)
	side = UI.column([], 8)
	MakingPanel.wide(side, 300)
	var middle := UI.column([MakingPanel.wide(UI.scroll(grid, 380.0), COLUMNS * 53.0 + 14.0, 380.0), foot], 10)
	return UI.row([worn, middle, side], 18)

func refresh(_c: Control) -> void:
	var main := craft.main
	var me: Actor = main.me
	var f: Dictionary = craft.of(me)
	var chest: Dictionary = main.mod.objects.all.get(craft.opened, {})
	if not chest.has("data") or not chest.data.has("bag"): chest = {}
	var ages := {}
	for k: String in f.age: ages[k] = int(f.age[k] * 20.0)
	var now := str([me.bag, me.hold, f.worn, f.facts, ages, picked, chest.get("data", {}).get("bag", {}), me.traits.get("pull", 0)])
	if now == was: return
	was = now
	if not me.bag.has(picked): picked = ""
	var list := []
	for s: String in Catalogue.SLOTS:
		var i: String = f.worn.get(s, "")
		if i != "": list.append(MakingPanel.slot(i, 1, func() -> void: main.ask("craft_off", s)))
		else:
			var b := UI.slot("slot_" + s, 1)
			b.tooltip_text = Catalogue.SLOTS[s]
			list.append(MakingPanel.faint(b, true))
	MakingPanel.fill(worn, list)
	list = []
	for k: String in Items.ORDER:
		if me.bag.get(k, 0) <= 0: continue
		list.append(MakingPanel.slot(k, me.bag[k], func() -> void:
			if not chest.is_empty(): main.ask("craft_put", [chest.id, k, 1 if Input.is_key_pressed(KEY_SHIFT) else me.bag.get(k, 0)])
			else:
				picked = k
				refresh(null), k == picked or k == me.hold, f.facts.get(k, {}), f.age.get(k, 0.0)))
	if list.is_empty(): list.append(UI.text("Bag is empty", "body", UI.QUIET))
	MakingPanel.fill(grid, list)
	var most := craft.can_carry(me)
	var kg := craft.load_of(me)
	var room := Craft.fill_of(me.bag)
	MakingPanel.fill(foot, [_load("Weight", kg, most.x, "kg"), _load("Room", room, most.y, "l")])
	MakingPanel.fill(side, _chest(chest) if not chest.is_empty() else _detail(f))

func _load(label: String, n: float, most: float, unit: String) -> Control:
	return UI.row([MakingPanel.wide(UI.text(label, "body", UI.QUIET), 60), MakingPanel.wide(UI.bar(n, most, UI.GOOD if n < most * 0.75 else UI.WARN if n < most else UI.BAD), 200, 10), UI.text("%s / %d %s" % [String.num(n, 1), most, unit])])

func _chest(o: Dictionary) -> Array:
	var main := craft.main
	var b: Dictionary = Buildings.KINDS.get(o.kind, {})
	var slots := []
	for k: String in Items.ORDER:
		if o.data.bag.get(k, 0) > 0:
			slots.append(MakingPanel.slot(k, o.data.bag[k], func() -> void: main.ask("craft_take", [o.id, k, 1 if Input.is_key_pressed(KEY_SHIFT) else o.data.bag.get(k, 0)]), false, {}, o.data.get("age", {}).get(k, 0.0)))
	var list := [UI.text(b.get("name", ""), "heading"), UI.scroll(UI.grid(slots, 5) if not slots.is_empty() else UI.text("Empty", "body", UI.QUIET), 330.0), _load("Room", Craft.fill_of(o.data.bag), b.get("holds", 1.0), "l")]
	if o.kind == "sledge": list.append(UI.button("Let go" if main.me.traits.get("pull", 0) == o.id else "Pull", func() -> void: main.ask("build_pull", o.id), "main"))
	return list

func _detail(f: Dictionary) -> Array:
	if picked == "": return []
	var main := craft.main
	var me: Actor = main.me
	var k := picked
	var d: Dictionary = Items.DATA.get(k, {})
	var about: Dictionary = f.facts.get(k, {})
	var list := [UI.row([UI.slot(k, me.bag[k]), UI.text(Items.NAMES[k], "heading")], 10)]
	var kilos: float = about.get("kg", Items.weight(k))
	list.append(MakingPanel.fact("Weight", "%s kg" % String.num(kilos * me.bag[k], 2)))
	if Items.FOOD.has(k):
		var v: Array = Items.FOOD[k]
		if v[0] > 0.0: list.append(MakingPanel.fact("Energy", "%d kcal" % v[0]))
		if v[1] > 0.0: list.append(MakingPanel.fact("Protein", "%d g" % v[1]))
		if d.has("nutrition"):
			for n: Array in [["carbs", "Carbs"], ["fat", "Fat"], ["fibre", "Fibre"]]:
				if d.nutrition[n[0]] > 0.0: list.append(MakingPanel.fact(n[1], "%d g" % d.nutrition[n[0]]))
		if d.has("spoil"): list.append(MakingPanel.meter("Fresh", 1.0 - f.age.get(k, 0.0)))
	if d.has("ranged"): list.append(MakingPanel.fact("Damage", str(roundi(d.ranged.damage * about.get("dmg", 1.0)))))
	elif Items.TOOLS.has(k): list.append(MakingPanel.fact("Damage", str(roundi(Items.TOOLS[k][0] * about.get("dmg", 1.0)))))
	if Items.TOOLS.has(k): list.append(MakingPanel.meter("Condition", 1.0 - about.get("wear", 0.0)))
	if about.has("of") and not about.of.is_empty(): list.append(UI.row(about.of.map(func(i: String) -> Control: return UI.slot(i, 1)), 4))
	if d.has("clothes"):
		list.append(MakingPanel.fact("Warmth", "%s °C" % String.num(d.clothes.warm, 1)))
		list.append(MakingPanel.fact("Keeps rain off", "%d%%" % (d.clothes.dry * 100)))
		list.append(MakingPanel.fact("Armour", "%d%%" % (d.clothes.armour * 100)))
	var acts := []
	if Items.FOOD.has(k): acts.append(UI.button("Drink" if Items.FOOD[k][0] <= 0.0 and Items.FOOD[k][2] > 0.0 else "Eat", func() -> void: main.ask("use_item", k), "main"))
	elif Items.TOOLS.has(k): acts.append(UI.button("Put away" if me.hold == k else "Hold", func() -> void:
		main.hold("" if me.hold == k else k)
		refresh(null), "main"))
	elif d.has("clothes"): acts.append(UI.button("Wear", func() -> void: main.ask("craft_wear", k), "main"))
	elif d.has("medicine") or d.has("use"): acts.append(UI.button(d.get("use", "Use") if d.get("use", "Use") is String else "Use", func() -> void: main.ask("use_item", k), "main"))
	elif k == "waterskin" and main.island.can_drink(me.position): acts.append(UI.button("Fill", func() -> void: main.ask("use_item", k), "main"))
	var fix := craft.can_repair(me, k)
	if fix != "": acts.append(UI.button("Repair", func() -> void: main.ask("craft_repair", k), "normal", fix))
	if not acts.is_empty(): list.append(UI.row(acts))
	var n: int = me.bag[k]
	var drop := [UI.button("Drop", func() -> void: main.ask("craft_drop", [k, 1]), "quiet")]
	if n > 3: drop.append(UI.button("Drop %d" % (n / 2), func() -> void: main.ask("craft_drop", [k, n / 2]), "quiet"))
	if n > 1: drop.append(UI.button("Drop all", func() -> void: main.ask("craft_drop", [k, n]), "quiet"))
	list.append(UI.row(drop))
	return list
