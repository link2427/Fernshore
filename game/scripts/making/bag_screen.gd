class_name BagScreen extends RefCounted
## The left pane always shows what you carry. The right pane inspects a stack
## or trades with a nearby container. Equipment stays between them.
const Bench := preload("res://scripts/making/workshop.gd")
const STORES := {"pockets": "Pockets", "back": "Backpack", "belt": "Belt", "basket": "Basket", "sledge": "Sledge"}
const SORT := ["Type", "Name", "Weight", "Count", "Freshness", "Favourites"]
const OFFHAND := ["shield", "basket", "torch"]
var craft: Craft
var picked := ""
var selected := ""
var sort_by := 0
var words := ""
var was := ""
var stack := 1
var container := 0
var bins := {}
var rooms := {}
var left: VBoxContainer
var figure: VBoxContainer
var side: VBoxContainer
var foot: VBoxContainer
var quick: HBoxContainer
var portrait_w := 145.0
var portrait_h := 252.0
var height := 430.0
var wide := 300.0

func build() -> Control:
	was = ""
	words = ""
	selected = ""
	container = craft.opened
	var size := MakingPanel.size_for(craft.main)
	var middle := floorf(size.x * 0.315)
	wide = floorf((size.x - middle - 28) * 0.5)
	height = size.y - 70
	portrait_w = middle - 128
	portrait_h = clampf(height - 194, 226, 316)
	left = UI.column([], 11)
	figure = UI.column([], 10)
	side = UI.column([], 9)
	foot = UI.column([], 5)
	quick = UI.row([], 6)
	var search := UI.entry("", "Search bag")
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(t: String) -> void:
		words = t
		refresh(null))
	var sort := UI.choice(SORT, sort_by, func(i: int) -> void:
		sort_by = i
		refresh(null))
	var pocket := UI.column([UI.row([search, sort]), MakingPanel.pane(left, wide, height - 133), foot])
	var body := UI.row([pocket, MakingPanel.pane(figure, middle, height), MakingPanel.pane(side, wide, height)], 14)
	return UI.column([body, UI.line(), quick], 8)

func _select(item: String, place := "") -> void:
	picked = item
	selected = place
	stack = 1
	container = 0
	refresh(null)

func _store(id: int) -> void:
	container = id
	refresh(null)

func refresh(_c: Control) -> void:
	var main := craft.main
	var me: Actor = main.me
	var f := craft.of(me)
	var nearby := craft.nearby(me)
	var current := craft.chest(me, container)
	if current.is_empty(): container = 0
	var ages := {}
	for k: String in f.age: ages[k] = int(f.age[k] * 20.0)
	var now := str([me.bag, me.hold, f.worn, f.facts, f.stars, f.stowed, ages, picked, selected, sort_by, words, container, nearby.map(func(o: Dictionary) -> int: return o.id), current.get("data", {}).get("bag", {}), me.traits.get("pull", 0), me.traits.get("offhand", ""), me.traits.get("carry", ""), main.hud.game.places, main.hud.game.pinned, me.body.water >= 99.5])
	if now == was: return
	was = now
	bins = craft.storage(me)
	rooms = craft.rooms(me)
	if not me.bag.has(picked): picked = me.hold if me.bag.has(me.hold) else (me.bag.keys()[0] if not me.bag.is_empty() else "")
	if not bins.get(selected, {}).has(picked):
		selected = ""
		for slot: String in bins:
			if bins[slot].has(picked):
				selected = slot
				break
	stack = clampi(stack, 1, maxi(1, bins.get(selected, {}).get(picked, 0)))
	var items := []
	for slot: String in bins:
		var contents: Dictionary = bins[slot]
		var list := []
		var kilos := Craft.weigh(contents, f.facts)
		var litres := Craft.fill_of(contents)
		var label := MakingPanel.caption(STORES[slot], UI.FIRE if selected == slot else UI.QUIET)
		var summary := UI.text("%.1f / %d L" % [litres, rooms[slot]], "small", UI.WARN if litres > rooms[slot] else UI.QUIET)
		var line := UI.row([label, UI.spacer(), summary])
		line.tooltip_text = "%.2f kg" % kilos
		items.append(line)
		for k: String in _sorted(contents, f):
			var n: int = contents[k]
			var b := MakingPanel.slot(k, n, _item_click.bind(k, slot), k == picked and slot == selected, f.facts.get(k, {}), f.age.get(k, 0.0))
			if f.stars.has(k): b.key_name = "★"
			b.drag = func() -> Dictionary: return {"item": k, "bin": slot, "n": _quantity(k, slot)}
			b.other = _shortcut.bind(k, slot, nearby)
			_drop_at(b, slot)
			list.append(b)
		var target := UI.slot("", 1)
		target.bare = "plus"
		target.tooltip_text = "Move items to " + STORES[slot].to_lower()
		_drop_at(target, slot)
		list.append(target)
		items.append(UI.flow(list))
	if me.bag.is_empty(): items.append(UI.prose("Gather sticks, stone and fibre to make your first tools.", UI.QUIET))
	MakingPanel.fill(left, items)
	MakingPanel.fill(figure, _equipment(me, f))
	MakingPanel.fill(quick, _quick_slots(me, f))
	var most := craft.can_carry(me)
	MakingPanel.fill(foot, [UI.line(), _load("Weight", craft.load_of(me), most.x, "kg"), _load("Space", Craft.fill_of(me.bag), most.y, "L")])
	var details := []
	if not nearby.is_empty():
		var choices := ["Inspect item"]
		var ids := [0]
		for o: Dictionary in nearby:
			choices.append("%s  ·  %.1f m" % [Buildings.name_of(o.kind), me.position.distance_to(o.pos) / Art.M])
			ids.append(o.id)
		details.append(UI.choice(choices, maxi(0, ids.find(container)), func(i: int) -> void: _store(ids[i])))
		if container == 0:
			var o: Dictionary = nearby[0]
			var target := UI.slot("", 1, _store.bind(o.id))
			target.bare = o.kind
			target.tooltip_text = "Open " + Buildings.name_of(o.kind)
			_chest_target(target, o.id)
			details.append(UI.row([target, UI.prose("Drop here or right-click to store in " + Buildings.name_of(o.kind).to_lower() + ".", UI.QUIET, wide - 86)]))
	if not current.is_empty(): details.append_array(_chest(current))
	else: details.append_array(_detail(me, f, nearby))
	MakingPanel.fill(side, details)

func _quick_slots(a: Actor, f: Dictionary) -> Array:
	var game: Control = craft.main.hud.game
	var compact := game.size.x < 1000
	var list := [MakingPanel.caption("Quick slots", UI.FIRE), UI.spacer()]
	for i: int in game.places.size():
		var k: String = game.places[i]
		var b := MakingPanel.slot(k, a.bag.get(k, 0), func() -> void:
			if k != "" and a.bag.has(k): _select(k)
			elif game.can_use(picked): game.pin({"item": picked}, i)
			refresh(null), k != "" and k == a.hold, f.facts.get(k, {}), f.age.get(k, 0.0))
		b.key_name = str(i + 1)
		if compact: b.custom_minimum_size = Vector2(42, 42)
		if game.pinned.has(i): b.key_name += "★"
		b.drag = func() -> Dictionary: return {"item": k, "quick": i}
		b.may_drop = func(d: Variant) -> bool: return d is Dictionary and (d.has("bin") or d.has("quick")) and game.can_use(d.item)
		b.drop = func(d: Dictionary) -> void:
			game.pin(d, i)
			refresh(null)
		b.other = func() -> void:
			game.pinned.erase(i)
			game._keep()
			refresh(null)
		list.append(MakingPanel.faint(b, k != "" and not a.bag.has(k)))
	list.append(UI.spacer())
	list.append(UI.text("Drag to pin\nRight-click to unpin" if not compact else "Drag to pin\nRMB to unpin", "small", UI.QUIET))
	return list

func _quantity(k: String, slot: String) -> int:
	var n: int = bins.get(slot, {}).get(k, 0)
	if Input.is_key_pressed(KEY_SHIFT): return 1
	if Input.is_key_pressed(KEY_CTRL): return ceili(n * 0.5)
	return n

func _sorted(bag: Dictionary, f: Dictionary) -> Array:
	var list := []
	for k: String in Items.ORDER:
		if bag.get(k, 0) <= 0 or words != "" and not words.to_lower() in UI.item_name(k).to_lower(): continue
		if sort_by == 5 and not f.stars.has(k): continue
		list.append(k)
	if sort_by == 0: return list
	list.sort_custom(func(x: String, y: String) -> bool:
		match sort_by:
			2: return bag[x] * f.facts.get(x, {}).get("kg", Items.weight(x)) > bag[y] * f.facts.get(y, {}).get("kg", Items.weight(y))
			3: return bag[x] > bag[y]
			4: return f.age.get(x, 0.0) > f.age.get(y, 0.0)
		return UI.item_name(x) < UI.item_name(y))
	return list

func _item_click(k: String, slot: String) -> void:
	if container != 0:
		craft.main.ask("craft_put", [container, k, _quantity(k, slot), slot])
	else: _select(k, slot)

func _shortcut(k: String, slot: String, nearby: Array) -> void:
	var main := craft.main
	if container != 0 or not nearby.is_empty():
		main.ask("craft_put", [container if container != 0 else nearby[0].id, k, _quantity(k, slot), slot])
	elif k in OFFHAND: main.ask("hands_left", k)
	elif Items.TOOLS.has(k): main.hold(k if main.me.hold != k else "")
	elif Items.DATA.get(k, {}).has("clothes"): main.ask("craft_wear", k)
	else: main.ask("craft_star", k)

func _drop_at(b: UISlot, slot: String) -> void:
	b.may_drop = func(d: Variant) -> bool: return d is Dictionary and (d.has("chest") or d.has("worn") or d.has("bin") and d.bin != slot)
	b.drop = func(d: Dictionary) -> void:
		if d.has("chest"): craft.main.ask("craft_take", [d.chest, d.item, d.n, slot])
		elif d.has("worn"): craft.main.ask("craft_off", d.worn)
		else: craft.main.ask("craft_stow", [d.bin, slot, d.item, d.n])

func _equipment(a: Actor, f: Dictionary) -> Array:
	var picture := UI.picture("bag")
	var tex: Texture2D = craft.main.portrait()
	if tex: picture.texture = tex
	picture.custom_minimum_size = Vector2(portrait_w, portrait_h)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var columns := []
	for set_of: Array in [["head", "body", "legs", "feet"], ["cloak", "back", "hands", "belt"]]:
		var rows := []
		for slot: String in set_of:
			var item: String = f.worn.get(slot, "")
			var b := MakingPanel.slot(item, 1, func() -> void:
				if item != "": craft.main.ask("craft_off", slot)
				elif Items.DATA.get(picked, {}).get("clothes", {}).get("slot", "") == slot: craft.main.ask("craft_wear", picked))
			if item == "":
				b.bare = "slot_" + slot
				b.tooltip_text = Catalogue.SLOTS[slot]
			else:
				b.drag = func() -> Dictionary: return {"item": item, "worn": slot}
				b.tip_more.append(["bag", "Click to take off"])
			b.may_drop = func(d: Variant) -> bool: return d is Dictionary and d.has("bin") and Items.DATA.get(d.item, {}).get("clothes", {}).get("slot", "") == slot
			b.drop = func(d: Dictionary) -> void: craft.main.ask("craft_wear", d.item)
			rows.append(b)
		var column := UI.column(rows, 8)
		column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		columns.append(column)
	var row := UI.row([columns[0], picture, columns[1]], 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var hands := UI.row([_hand(a, false), _hand(a, true)], 16)
	hands.alignment = BoxContainer.ALIGNMENT_CENTER
	var stats := UI.row([UI.picture("warmth", 16), UI.text("%+.1f°C" % craft.warm(a)), UI.spacer(),
		UI.picture("water", 16), UI.text("%d%%" % roundi(craft.dry(a) * 100)), UI.spacer(),
		UI.picture("shield", 16), UI.text("%d%%" % roundi(craft.armour(a) * 100))], 5)
	stats.tooltip_text = "Warmth, rain protection and armour"
	return [MakingPanel.caption("Equipment", UI.FIRE), row, hands, UI.line(), stats]

func _hand(a: Actor, off: bool) -> Control:
	var item: String = a.traits.get("offhand", "") if off else a.hold
	var carrying: String = a.traits.get("carry", "")
	if carrying != "": item = carrying
	var b := MakingPanel.slot(item, 1, func() -> void:
		if carrying != "": craft.main.ask("hands_cycle")
		elif off: craft.main.ask("hands_left", "")
		else: craft.main.hold("")
		refresh(null), false, craft.facts(a, item))
	b.bare = "slot_hands"
	b.may_drop = func(d: Variant) -> bool: return d is Dictionary and d.has("bin") and (not off or d.item in OFFHAND)
	b.drop = func(d: Dictionary) -> void:
		if off: craft.main.ask("hands_left", d.item)
		elif Items.TOOLS.has(d.item): craft.main.hold(d.item)
		else: craft.main.ask("hands_lift", d.item)
		refresh(null)
	var label := MakingPanel.caption("Off hand" if off else "Main hand")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return UI.column([label, b], 4)

func _load(label: String, n: float, most: float, unit: String) -> Control:
	var bar := UI.bar(n, most, UI.GOOD if n < most * 0.75 else UI.WARN if n < most else UI.BAD)
	bar.custom_minimum_size.x = 48
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.row([MakingPanel.wide(UI.text(label, "small", UI.QUIET), 48), bar, UI.text("%.1f / %d %s" % [n, most, unit], "small")])

func _chest_target(slot: UISlot, id: int) -> void:
	slot.may_drop = func(d: Variant) -> bool: return d is Dictionary and d.has("bin")
	slot.drop = func(d: Dictionary) -> void: craft.main.ask("craft_put", [id, d.item, d.n, d.bin])

func _chest(o: Dictionary) -> Array:
	var main := craft.main
	var b: Dictionary = Buildings.KINDS.get(o.kind, {})
	var slots := []
	for k: String in o.data.bag:
		var n: int = o.data.bag[k]
		if n <= 0: continue
		var take := func() -> int: return 1 if Input.is_key_pressed(KEY_SHIFT) else ceili(n * 0.5) if Input.is_key_pressed(KEY_CTRL) else n
		var about: Dictionary = o.data.get("about", {}).get(k, [{}])[0]
		var s := MakingPanel.slot(k, n, func() -> void: main.ask("craft_take", [o.id, k, take.call()]), false, about, o.data.get("age", {}).get(k, 0.0))
		s.drag = func() -> Dictionary: return {"item": k, "n": take.call(), "chest": o.id}
		s.other = func() -> void: main.ask("craft_take", [o.id, k, 1])
		_chest_target(s, o.id)
		slots.append(s)
	var target := UI.slot("", 1)
	target.bare = "plus"
	target.tooltip_text = "Store here"
	_chest_target(target, o.id)
	slots.append(target)
	var list := [_load("Space", Craft.fill_of(o.data.bag), b.get("holds", 1.0), "L"), UI.flow(slots), UI.prose("Click or drag a stack to transfer. Shift moves one. Ctrl moves half.", UI.QUIET)]
	if not o.data.bag.is_empty(): list.append(UI.button("Take all", func() -> void: main.ask("craft_empty", o.id), "main"))
	if o.kind == "sledge": list.append(UI.button("Let go" if main.me.traits.get("pull", 0) == o.id else "Pull", func() -> void: main.ask("build_pull", o.id)))
	list.append(UI.button("Inspect items", _store.bind(0), "quiet"))
	return list

func _detail(me: Actor, f: Dictionary, nearby: Array) -> Array:
	if picked == "": return [UI.empty("Bag is empty", "bag")]
	var main := craft.main
	var k := picked
	var d: Dictionary = Items.DATA.get(k, {})
	var about: Dictionary = f.facts.get(k, {})
	var n: int = bins.get(selected, {}).get(k, me.bag[k])
	var star := UI.button("★" if f.stars.has(k) else "☆", func() -> void: main.ask("craft_star", k), "quiet")
	star.tooltip_text = "Remove favourite" if f.stars.has(k) else "Mark favourite"
	var list := [UI.row([MakingPanel.slot(k, n, Callable(), false, about), MakingPanel.heading(UI.item_name(k)), star], 6)]
	var kg: float = about.get("kg", Items.weight(k))
	list.append(UI.field("Stack", UI.text("%.2f kg   %.1f L" % [kg * n, Items.bulk(k) * n])))
	if d.has("about"): list.append(UI.prose(d.about, UI.QUIET))
	if Items.FOOD.has(k):
		var food: Array = Items.FOOD[k]
		list.append(MakingPanel.fact("Energy", "%d kcal" % food[0]))
		if food[2] != 0: list.append(MakingPanel.fact("Water", "%+d%%" % food[2]))
		if food[1] > 0.0: list.append(MakingPanel.fact("Protein", "%d g" % food[1]))
		for field: String in ["carbs", "fat", "fibre"]:
			var g: float = d.get("nutrition", {}).get(field, 0.0)
			if g > 0.0: list.append(MakingPanel.fact(field.capitalize(), "%d g" % g))
		if d.has("spoil"): list.append(MakingPanel.meter("Freshness", 1.0 - f.age.get(k, 0.0)))
		if k != "waterskin_full" and (d.get("raw", 0.0) > 0.0 or food[4] < 0.0): list.append(UI.prose("Eating this may make you ill.", UI.WARN))
	if Items.TOOLS.has(k):
		list.append(MakingPanel.fact("Power", "%.1f" % Bench.damage(k, about)))
		if d.has("ranged"): list.append(MakingPanel.fact("Ammo", "%s  × %d" % [UI.item_name(d.ranged.ammo), me.bag.get(d.ranged.ammo, 0)]))
		else: list.append(MakingPanel.fact("Reach", "%.1f m" % (Items.TOOLS[k][1] / Art.M)))
		if Items.one_only(k):
			list.append(MakingPanel.fact("Uses left", str(Bench.life(k, about))))
			list.append(MakingPanel.meter("Condition", 1.0 - about.get("wear", 0.0)))
		if about.has("of") and not about.of.is_empty(): list.append(UI.flow(about.of.map(func(i: String) -> Control: return UI.slot(i))))
	if d.has("clothes"):
		var current: String = f.worn.get(d.clothes.slot, "")
		var old: Dictionary = Items.DATA.get(current, {}).get("clothes", {})
		if current != "": list.append(UI.prose("Compared with " + UI.item_name(current).to_lower(), UI.QUIET))
		for stat: String in ["warm", "dry", "armour"]:
			var ratio := 1 if stat == "warm" else 100
			var amount: float = d.clothes[stat] * ratio
			var difference: float = amount - old.get(stat, 0.0) * ratio
			var right := [UI.text("%.1f°C" % amount if ratio == 1 else "%d%%" % amount)]
			if current != "": right.append(UI.text("%+.1f" % difference, "small", UI.GOOD if difference >= 0 else UI.BAD))
			list.append(UI.field({"warm": "Warmth", "dry": "Rain", "armour": "Armour"}[stat], UI.row(right)))
	if d.has("carry"): list.append(MakingPanel.fact("Capacity", "+%d kg   +%d L" % d.carry))
	if Items.FUEL.has(k): list.append(MakingPanel.fact("Burns for", "%d s" % Items.FUEL[k]))
	if d.has("mat"):
		list.append(MakingPanel.fact("Power", "%+d%%" % roundi((d.mat[0] - 1.0) * 100)))
		list.append(MakingPanel.fact("Tool life", "%+d%%" % roundi((d.mat[1] - 1.0) * 100)))
	var acts := []
	if Items.FOOD.has(k):
		var label := "Drink untreated" if k == "waterskin_full" else "Drink" if Items.FOOD[k][0] <= 0 and Items.FOOD[k][2] > 0 else "Eat"
		var full: bool = k in ["waterskin_clean", "waterskin_full"] and me.body.water >= 99.5
		var use := UI.button("Hydrated" if full else label, func() -> void: main.ask("use_item", k), "main")
		use.disabled = full
		acts.append(use)
	elif Items.TOOLS.has(k): acts.append(UI.button("Put away" if me.hold == k else "Hold", func() -> void:
		main.hold("" if me.hold == k else k)
		refresh(null), "main"))
	elif d.has("clothes"): acts.append(UI.button("Wear", func() -> void: main.ask("craft_wear", k), "main"))
	elif d.has("medicine") or d.has("use") or k == "waterskin" and main.island.can_drink(me.position):
		acts.append(UI.button("Fill" if k == "waterskin" else d.use if d.get("use") is String else "Use", func() -> void: main.ask("use_item", k), "main"))
	if k in OFFHAND: acts.append(UI.button("Off hand", func() -> void: main.ask("hands_left", k)))
	if main.mod.food.can_cook(k): acts.append(UI.button("Cook", func() -> void: main.hud.toggle_screen("cook")))
	var fix := craft.can_repair(me, k)
	if fix != "": acts.append(UI.button("Repair", func() -> void: main.ask("craft_repair", k), "normal", fix))
	if about.has("parts"): acts.append(UI.button("Refit", craft.craft_screen.focus_recipe.bind(k)))
	if not acts.is_empty(): list.append(UI.flow(acts))
	list.append(UI.line())
	if n > 1:
		list.append(UI.field("Split stack", UI.stepper(stack, 1, n, func(count: int) -> void: stack = count)))
		list.append(UI.flow([UI.button("Half", _amount.bind(ceili(n * 0.5)), "quiet"), UI.button("All", _amount.bind(n), "quiet")]))
	var moves := [UI.button("Drop", func() -> void: main.ask("craft_drop", [k, stack, selected]), "quiet")]
	for slot: String in bins:
		if slot == selected: continue
		moves.append(UI.button("To " + STORES[slot].to_lower(), func() -> void: main.ask("craft_stow", [selected, slot, k, stack]), "quiet"))
	if not nearby.is_empty(): moves.append(UI.button("Store", func() -> void: main.ask("craft_put", [nearby[0].id, k, stack, selected])))
	list.append(UI.flow(moves))
	return list

func _amount(n: int) -> void:
	stack = n
	was = ""
	refresh(null)
