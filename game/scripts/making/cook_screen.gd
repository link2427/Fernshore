class_name CookScreen extends RefCounted
## Cooking: pick what goes in, see what comes of it, and keep what you found out.

var food: Food
var way := ""
var things := {}
var was := ""
var fire: VBoxContainer
var ways: HBoxContainer
var bag: GridContainer
var pot: HBoxContainer
var button: Button
var book: VBoxContainer

func build() -> Control:
	was = ""
	things = {}
	fire = UI.column([], 6)
	ways = UI.row([], 6)
	bag = UI.grid([], 6)
	pot = UI.row([], 6)
	book = UI.column([], 8)
	button = UI.button("Cook", func() -> void:
		food.main.ask("food_cook", [way, things.duplicate()])
		things = {}
		refresh(null), "main")
	var left := UI.column([fire, ways, MakingPanel.wide(UI.scroll(bag, 230.0), 332.0, 230.0), UI.card(pot), button], 12)
	return UI.row([left, MakingPanel.wide(book, 330)], 20)

func refresh(_c: Control) -> void:
	var main := food.main
	var me: Actor = main.me
	var place: Dictionary = main.mod.objects.all.get(main.mod.craft.opened, {})
	MakingPanel.fill(fire, MakingPanel.place(main, place) if not place.is_empty() and place.data.get("done", false) else [])
	var can := food.ways(me)
	if not way in can: way = can[0] if not can.is_empty() else ""
	for k: String in things.keys():
		if me.bag.get(k, 0) < things[k]: things.erase(k)
	var known: Dictionary = main.mod.craft.of(me).book
	var now := str([me.bag, way, can, things, known.size()])
	if now == was: return
	was = now
	var list := []
	for w: Array in [["fire", "Fire"], ["pot", "Pot"], ["oven", "Oven"]]:
		if w[0] in can: list.append(UI.button(w[1], func() -> void:
			way = w[0]
			refresh(null), "main" if way == w[0] else "quiet"))
	if list.is_empty(): list.append(UI.text("No fire here", "body", UI.QUIET))
	MakingPanel.fill(ways, list)
	var all := 0
	for k: String in things: all += things[k]
	list = []
	for k: String in Items.ORDER:
		var left: int = me.bag.get(k, 0) - things.get(k, 0)
		if left > 0 and food.can_cook(k): list.append(MakingPanel.slot(k, left, func() -> void:
			if all < Food.MOST: things[k] = things.get(k, 0) + 1
			refresh(null)))
	if list.is_empty(): list.append(UI.text("Nothing to cook", "body", UI.QUIET))
	MakingPanel.fill(bag, list)
	list = []
	for k: String in things: list.append(MakingPanel.slot(k, things[k], func() -> void:
		things[k] -= 1
		if things[k] <= 0: things.erase(k)
		refresh(null)))
	if list.is_empty(): list.append(MakingPanel.faint(UI.slot("clay_pot" if way == "pot" else "campfire" if way == "fire" else "oven", 1), true))
	else:
		var makes := food.dish(way, things)
		list.append(UI.text("=", "heading"))
		var out := UI.slot(makes if known.has(makes) else "unknown", 1)
		if not known.has(makes): out.tooltip_text = "Unknown"
		list.append(out)
	MakingPanel.fill(pot, list)
	button.disabled = things.is_empty() or way == ""
	var dishes := {}
	for d: Array in Food.DISHES: dishes[d[2]] = true
	list = []
	for k: String in dishes:
		if not known.has(k): continue
		list.append(MakingPanel.slot(k, 1, func() -> void:
			var r: Array = known[k]
			if r[0] in can and r[1].keys().all(func(i: String) -> bool: return me.bag.get(i, 0) >= r[1][i]):
				way = r[0]
				things = r[1].duplicate()
				refresh(null)))
	var shown: Control = UI.grid(list, 6) if not list.is_empty() else UI.text("No dishes yet", "body", UI.QUIET)
	MakingPanel.fill(book, [UI.field("Cookbook", UI.text("%d / %d" % [list.size(), dishes.size()])), UI.scroll(shown, 380.0)])
