class_name CraftScreen extends RefCounted
## Making things: the ideas you have, what they take, and what the materials do to them.

const COLUMNS := 6
var craft: Craft
var group := "All"
var words := ""
var picked := ""
var choice := {}
var was := ""
var groups: VBoxContainer
var grid: GridContainer
var side: VBoxContainer
var work: VBoxContainer
var skills: GridContainer
var again := 0.0

func build() -> Control:
	was = ""
	groups = UI.column([], 4)
	grid = UI.grid([], COLUMNS)
	side = UI.column([], 8)
	work = UI.column([], 8)
	skills = UI.grid([], 2)
	MakingPanel.wide(side, 340)
	var find := UI.entry(words, "Search")
	find.text_changed.connect(func(t: String) -> void:
		words = t
		refresh(null))
	var left := UI.column([find, groups], 8)
	var middle := UI.column([work, MakingPanel.wide(UI.scroll(grid, 400.0), COLUMNS * 53.0 + 14.0, 400.0)], 10)
	return UI.tabs([["Make", UI.row([left, middle, side], 18)], ["Skills", skills]])

func ideas() -> Array:
	var me: Actor = craft.main.me
	var place: Dictionary = craft.main.mod.objects.all.get(craft.opened, {})
	var at: Array = Buildings.KINDS.get(place.get("kind", ""), {}).get("at", [])
	var list := Items.RECIPES.keys().filter(func(k: String) -> bool:
		var r: Dictionary = Items.RULES.get(k, {})
		if not at.is_empty() and not r.get("at", "") in at: return false
		if at.is_empty() and group != "All" and r.get("group", "") != group: return false
		if words != "" and not words.to_lower() in Items.NAMES.get(k, k).to_lower(): return false
		return craft.knows(me, k))
	var ready := {}
	for k: String in list: ready[k] = craft.missing(me, k) == ""
	var order: Array = list.filter(func(k: String) -> bool: return ready[k]) + list.filter(func(k: String) -> bool: return not ready[k])
	return order.map(func(k: String) -> Array: return [k, ready[k]])

func refresh(_c: Control) -> void:
	var main := craft.main
	var me: Actor = main.me
	var place: Dictionary = main.mod.objects.all.get(craft.opened, {})
	if not Buildings.KINDS.get(place.get("kind", ""), {}).has("at"): place = {}
	MakingPanel.fill(work, [UI.text(Buildings.name_of(place.kind), "heading")] + MakingPanel.place(main, place) if not place.is_empty() else [])
	var f: Dictionary = craft.of(me)
	var level := {}
	for k: String in f.skills: level[k] = int(f.skills[k] * 100.0)
	var now := str([me.bag, f.seen.size(), level, group, words, picked, choice, craft.opened, main.mod.build.stations(me.position), craft.near_water(me.position, "sea"), _power(me)])
	if now == was: return
	was = now
	var list := ideas()
	if picked == "" or not list.any(func(i: Array) -> bool: return i[0] == picked): picked = list[0][0] if not list.is_empty() else ""
	var names := ["All"]
	for k: String in Items.RECIPES:
		var g: String = Items.RULES.get(k, {}).get("group", "Other")
		if not g in names and craft.knows(me, k): names.append(g)
	MakingPanel.fill(groups, names.map(func(g: String) -> Control: return MakingPanel.wide(UI.button(g, func() -> void:
		group = g
		refresh(null), "main" if g == group else "quiet"), 130)) if place.is_empty() else [])
	var slots := []
	for i: Array in list:
		slots.append(MakingPanel.faint(MakingPanel.slot(i[0], Items.RULES.get(i[0], {}).get("makes", 1), func() -> void:
			picked = i[0]
			choice = {}
			refresh(null), i[0] == picked), not i[1]))
	if slots.is_empty(): slots.append(UI.text("No ideas yet", "body", UI.QUIET))
	MakingPanel.fill(grid, slots)
	MakingPanel.fill(side, _detail(me) if picked != "" else [])
	MakingPanel.fill(skills, _skills(f))

func _power(me: Actor) -> float:
	var at: String = Items.RULES.get(picked, {}).get("at", "")
	if at not in Build.DRIVES: return 0.0
	var build: Build = craft.main.mod.build
	var station := build.station(me.position, at)
	return build.wheel(station) if not station.is_empty() else 0.0

func _detail(me: Actor) -> Array:
	var k := picked
	var rule: Dictionary = Items.RULES.get(k, {})
	var need: Dictionary = Items.RECIPES[k]
	var list := [UI.row([UI.slot(k, rule.get("makes", 1)), UI.text(Items.NAMES.get(k, k.capitalize()), "heading")], 10)]
	list.append_array(MakingPanel.needs(me, need, choice, func() -> void: refresh(null)))
	for i: String in rule.get("keep", []): list.append(UI.field(Items.NAMES.get(i, i), MakingPanel.faint(UI.slot(i, 1), me.bag.get(i, 0) <= 0)))
	if rule.has("at"): list.append(UI.field(Buildings.name_of(rule.at), MakingPanel.faint(UI.slot(rule.at, 1), not rule.at in craft.main.mod.build.stations(me.position))))
	var used := Items.pick(need, me.bag, choice)
	if Items.TOOLS.has(k) and not used.has(""):
		var f := craft.work_out(used, need, me, k)
		if Items.DATA.get(k, {}).has("ranged"): list.append(MakingPanel.fact("Damage", str(roundi(Items.DATA[k].ranged.damage * f.dmg))))
		else: list.append(MakingPanel.fact("Damage", str(roundi(Items.TOOLS[k][0] * f.dmg))))
		list.append(MakingPanel.fact("Lasts", "%d uses" % roundi(Items.DATA.get(k, {}).get("uses", 50) * f.last)))
		list.append(MakingPanel.fact("Weight", "%s kg" % String.num(f.kg, 2)))
	elif Items.DATA.get(k, {}).has("clothes"):
		var c: Dictionary = Items.DATA[k].clothes
		list.append(MakingPanel.fact("Warmth", "%s °C" % String.num(c.warm, 1)))
		list.append(MakingPanel.fact("Keeps rain off", "%d%%" % (c.dry * 100)))
		list.append(MakingPanel.fact("Armour", "%d%%" % (c.armour * 100)))
	if rule.has("time"): list.append(MakingPanel.fact("Time", "%d s" % ceili(craft.work_time(me, k) / (1.0 + _power(me)))))
	var lack := craft.missing(me, k, choice)
	var b := UI.button("Make" if lack == "" else lack if lack == "Have one" else "Needs " + lack.to_lower(), func() -> void: craft.main.ask("make", [k, choice.duplicate()]), "main")
	b.disabled = lack != ""
	list.append(b)
	return list

func _skills(f: Dictionary) -> Array:
	var list := [UI.text("Age", "body", UI.QUIET), UI.text(craft.age(craft.main.me), "heading")]
	for k: String in Catalogue.SKILLS:
		list.append(MakingPanel.wide(UI.text(Catalogue.SKILLS[k]), 170))
		list.append(UI.row([MakingPanel.wide(UI.bar(f.skills.get(k, 0.0), 1.0), 320, 10), UI.text(str(int(f.skills.get(k, 0.0) * 100.0)), "body", UI.QUIET)]))
	return list
