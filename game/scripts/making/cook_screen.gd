class_name CookScreen extends RefCounted
## Select fuel and heat source, mix up to six ingredients, then record dishes.
const Bench := preload("res://scripts/making/workshop.gd")
const METHODS := {"fire": "Fire", "pot": "Pot", "oven": "Oven"}
const BASICS := ["cooked_meat", "cooked_fish", "roast_mushroom", "waterskin_clean", "meat_stew", "bread"]
var food: Food
var way := ""
var things := {}
var was := ""
var fire: VBoxContainer
var bag: VBoxContainer
var pot: VBoxContainer
var book: VBoxContainer
var station_id := 0
var fuel_only := false

func build() -> Control:
	was = ""
	way = ""
	things = {}
	station_id = food.main.mod.craft.opened
	var size := MakingPanel.size_for(food.main)
	var side := floorf(size.x * 0.31)
	fire = UI.column([], 8)
	var place: Dictionary = food.main.mod.objects.all.get(station_id, {})
	var kind: Dictionary = Buildings.KINDS.get(place.get("kind", ""), {})
	fuel_only = kind.has("burn") and not kind.has("at")
	if fuel_only: return MakingPanel.pane(fire, 320, minf(size.y, 260))
	bag = UI.column([], 6)
	pot = UI.column([], 9)
	book = UI.column([], 6)
	return UI.row([MakingPanel.pane(UI.column([fire, UI.line(), bag], 10), side, size.y),
		MakingPanel.pane(pot, size.x - 2 * side - 28, size.y), MakingPanel.pane(book, side, size.y)], 14)

func _count() -> int:
	var n := 0
	for k: String in things: n += things[k]
	return n

func _amount(item: String, n: int) -> void:
	if n > 0 and (_count() >= Food.MOST or things.get(item, 0) >= food.main.me.bag.get(item, 0)): return
	things[item] = things.get(item, 0) + n
	if things[item] <= 0: things.erase(item)
	refresh(null)

func _clear() -> void:
	things = {}
	refresh(null)

func _cook() -> void:
	food.main.ask("food_cook", [way, things.duplicate()])
	_clear()

func _load(method: String, parts: Dictionary) -> void:
	way = method
	things = parts.duplicate()
	refresh(null)

func _home(me: Actor) -> Control:
	var destination := "Starting beach"
	if me.camp.is_finite():
		var distance := me.position.distance_to(me.camp) / Art.M
		if distance < 3.0: destination = "Here"
		else:
			var angle := (me.camp - me.position).angle()
			var side: String = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"][posmod(roundi(angle * 4.0 / PI), 8)]
			destination = "%d m %s" % [roundi(distance), side]
	var explain := "Use a bed to set home. Press %s to rest." % food.main.hud.key_name(KEY_Z)
	return UI.column([MakingPanel.fact("Respawn", destination), UI.prose(explain, UI.QUIET)], 4)

func refresh(_c: Control) -> void:
	var main := food.main
	var me: Actor = main.me
	var can := food.ways(me)
	var near := food.fire_for(me)
	var place: Dictionary = main.mod.objects.all.get(station_id, {})
	if place.is_empty() or not place.data.get("done", false) or place.pos.distance_to(me.position) >= Craft.FAR or place.data.get("level", 0) != me.traits.get("storey", 0): place = {}
	if fuel_only:
		MakingPanel.fill(fire, MakingPanel.station(main, place) if not place.is_empty() else [UI.text("Out of reach", "body", UI.QUIET)])
		return
	if not place.is_empty() and not Buildings.KINDS.get(place.kind, {}).get("at", []).any(func(k: String) -> bool: return k in ["oven", "campfire"]): place = {}
	if place.is_empty():
		for o: Dictionary in main.mod.objects.near(me.position, 90.0):
			if o.data.get("level", 0) != me.traits.get("storey", 0) or not o.data.get("done", false): continue
			if not Buildings.KINDS.get(o.kind, {}).get("at", []).any(func(k: String) -> bool: return k in ["oven", "campfire"]): continue
			place = o
			break
	var source := MakingPanel.station(main, place)
	if not near.is_empty():
		source.append(UI.row([UI.picture("campfire", 30), MakingPanel.caption("Campfire", UI.FIRE)]))
		source.append_array(MakingPanel.fuel_menu(main, near.id, near.fuel, Items.FIRE_MAX, true))
	elif place.is_empty():
		source.append(UI.prose("Build a campfire or approach a hearth to cook.", UI.WARN))
		source.append(UI.button("Campfire recipe", main.mod.craft.craft_screen.focus_recipe.bind("campfire")))
	source.append(_home(me))
	MakingPanel.fill(fire, source)
	if way == "": way = can[0] if not can.is_empty() else "fire"
	for k: String in things.keys():
		if me.bag.get(k, 0) < things[k]: things.erase(k)
	var data: Dictionary = main.mod.craft.of(me)
	var now := str([me.bag, way, can, things, data.book, near.get("id")])
	if now == was: return
	was = now
	var items := [MakingPanel.caption("Ingredients")]
	for k: String in Items.ORDER:
		var left: int = me.bag.get(k, 0) - things.get(k, 0)
		if left <= 0 or not food.can_cook(k): continue
		var note := "%d available" % left
		if Items.DATA.get(k, {}).has("spoil"): note += "   ·   %d%% fresh" % roundi(100.0 * (1.0 - data.age.get(k, 0.0)))
		var b := UI.row_button(k, UI.item_name(k), note, _amount.bind(k, 1), UI.picture("plus", 15))
		b.disabled = _count() >= Food.MOST
		items.append(b)
	if items.size() == 1: items.append(UI.prose("No more ingredients in your bag.", UI.QUIET))
	MakingPanel.fill(bag, items)
	MakingPanel.fill(pot, _dish(can, data.book))
	MakingPanel.fill(book, _recipes(me, can, data.book))

func _dish(can: Array, known: Dictionary) -> Array:
	var options := []
	for method: String in METHODS:
		options.append(UI.button(METHODS[method], func() -> void:
			way = method
			refresh(null), "main" if method == way else "quiet"))
	var out := [MakingPanel.caption("Cooking method", UI.FIRE), UI.flow(options)]
	if not way in can: out.append(UI.prose({"fire": "Needs a lit fire.", "pot": "Needs a lit fire and a clay or copper pot.", "oven": "Needs a lit oven."}[way], UI.WARN))
	var contents := []
	for k: String in things:
		contents.append(MakingPanel.slot(k, things[k], _amount.bind(k, -1)))
	if contents.is_empty(): contents.append(MakingPanel.faint(UI.slot("clay_pot" if way == "pot" else "campfire" if way == "fire" else "oven"), true))
	out.append(UI.field("Mixture", UI.text("%d / %d" % [_count(), Food.MOST])))
	out.append(UI.card(UI.flow(contents), "Well"))
	if things.is_empty(): out.append(UI.prose("Choose ingredients or select a recipe. Combine ingredients to discover new dishes.", UI.QUIET))
	else:
		out.append(UI.button("Clear mixture", _clear, "quiet"))
		var makes := food.dish(way, things)
		var safe := not makes in ["odd_stew", "burnt_food"]
		var reveal: bool = known.has(makes) or makes in BASICS
		if not safe: out.append(UI.prose("This mixture will spoil. Try a different method or remove an ingredient.", UI.WARN))
		elif reveal:
			out.append(UI.row([MakingPanel.slot(makes, 1), MakingPanel.heading(UI.item_name(makes))]))
			var v: Array = Items.FOOD.get(makes, [0, 0, 0])
			out.append(UI.prose("%d kcal  ·  %d g protein  ·  %+d water" % [v[0], v[1], v[2]], UI.GOOD))
		else: out.append(UI.prose("New combination. Cook it to record the recipe.", UI.GOOD))
	var button := UI.button("Cook", _cook, "main")
	button.disabled = things.is_empty() or not way in can
	out.append(button)
	return out

func _recipes(me: Actor, can: Array, known: Dictionary) -> Array:
	var list := []
	var all := {}
	for d: Array in Food.DISHES: all[d[2]] = true
	var found := 0
	for k: String in all:
		if known.has(k): found += 1
		if not known.has(k) and not k in BASICS: continue
		var method := ""
		var needs := {}
		var parts := {}
		if not things.is_empty() and food.dish(way, things) == k:
			method = way
			parts = things.duplicate()
		elif known.has(k):
			method = known[k][0]
			needs = known[k][1]
			parts = needs
		if parts.is_empty() or Items.pick(parts, me.bag).has("") or not method in can:
			# Keep a learned recipe when possible, otherwise show an equivalent
			# version using ingredients and a heat source the player has.
			for dish: Array in Food.DISHES:
				if dish[2] != k: continue
				if method == "":
					method = dish[0]
					needs = dish[1]
				var chosen := Items.pick(dish[1], me.bag)
				if chosen.has(""): continue
				method = dish[0]
				needs = dish[1]
				parts = {}
				for role: String in chosen: parts[chosen[role]] = parts.get(chosen[role], 0) + needs[role]
				if method in can: break
		var ready := not parts.is_empty() and not Items.pick(parts, me.bag).has("")
		var line: String = METHODS[method] + "  ·  " + Bench.describe(parts if not parts.is_empty() else needs)
		var b := UI.row_button(k, UI.item_name(k), line, _load.bind(method, parts), null, ready and method == way and parts == things)
		b.tooltip_text = line
		b.disabled = not ready
		if not method in can: b.under.add_theme_color_override("font_color", UI.WARN)
		list.append(b)
	list.push_front(UI.field("Cookbook", UI.text("%d / %d" % [found, all.size()], "body", UI.FIRE)))
	return list
