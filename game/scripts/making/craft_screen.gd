class_name CraftScreen extends RefCounted
## Assembly, refitting, process discoveries and skill progression.
const Bench := preload("res://scripts/making/workshop.gd")
var craft: Craft
var group := "All"
var words := ""
var picked := ""
var choice := {}
var was := ""
var refitting := false
var recipes: VBoxContainer
var assembly: VBoxContainer
var side: VBoxContainer
var work: VBoxContainer
var skills: GridContainer
var processes: VBoxContainer
var tabs: TabContainer
var category: OptionButton
var find: LineEdit
var names := []
var at := []
var stations := []
var old_pick := ""
var old_facts := {}

func build() -> Control:
	was = ""
	words = ""
	var me: Actor = craft.main.me
	var seen: Dictionary = craft.of(me).seen
	group = "Starters" if craft.opened == 0 and craft.main.fires.is_empty() and not seen.has("axe") and craft.main.days <= 1 else "All"
	if group == "Starters" and not picked in Catalogue.STARTERS: picked = "axe"
	old_pick = ""
	choice = {}
	var size := MakingPanel.size_for(craft.main)
	var height := size.y - 38
	var left_w := floorf(size.x * 0.26)
	var mid_w := floorf(size.x * 0.4)
	var right_w := size.x - left_w - mid_w - 28
	recipes = UI.column([], 4)
	assembly = UI.column([], 12)
	work = UI.column([], 8)
	side = UI.column([], 9)
	skills = UI.grid([], 2)
	processes = UI.column([], 12)
	find = UI.entry("", "Find a recipe")
	find.text_changed.connect(func(t: String) -> void:
		words = t
		refresh(null))
	names = ["All", "Starters", "Ready", "Saved designs"]
	for k: String in Items.RECIPES:
		var g: String = Items.RULES.get(k, {}).get("group", "Other")
		if not g in names: names.append(g)
	category = UI.choice(names, names.find(group), func(i: int) -> void:
		group = names[i]
		refresh(null))
	var left := UI.column([find, category, MakingPanel.pane(recipes, left_w, height - 94)])
	var middle := MakingPanel.pane(assembly, mid_w, height)
	var right := MakingPanel.pane(UI.column([work, side]), right_w, height)
	tabs = UI.tabs([["Workshop", UI.row([left, middle, right], 14)], ["Skills", MakingPanel.pane(skills, size.x, height)], ["Processes", MakingPanel.pane(processes, size.x, height)]])
	return tabs

func focus_recipe(item: String) -> void:
	craft.opened = 0
	if craft.main.hud.open != "craft": craft.main.hud.toggle_screen("craft")
	if not is_instance_valid(tabs): return
	picked = item
	group = "All"
	category.selected = 0
	words = ""
	find.text = ""
	tabs.current_tab = 0
	old_pick = ""
	refresh(null)

func ideas() -> Array:
	var a: Actor = craft.main.me
	var f := craft.of(a)
	var ready := []
	var waiting := []
	var unknown := []
	for k: String in Items.RECIPES:
		var rule: Dictionary = Items.RULES.get(k, {})
		if not at.is_empty() and not rule.get("at", "") in at: continue
		if words != "" and not words.strip_edges().to_lower() in UI.item_name(k).to_lower(): continue
		if group == "Starters" and words == "" and not k in Catalogue.STARTERS: continue
		if group == "Saved designs" and not f.designs.has(k): continue
		if not group in ["Starters", "All", "Saved designs", "Ready"] and rule.get("group", "Other") != group: continue
		var can := craft.missing(a, k) == ""
		var known: bool = craft.knows(a, k) or k in Catalogue.STARTERS or f.processes.has(Bench.process(k))
		if not can and group == "Ready": continue
		if can: ready.append(k)
		elif known: waiting.append(k)
		else: unknown.append(k)
	return ready + waiting + unknown

func _pick(item: String) -> void:
	picked = item
	old_pick = ""
	refresh(null)

func refresh(_c: Control) -> void:
	var main := craft.main
	var me: Actor = main.me
	var place: Dictionary = main.mod.objects.all.get(craft.opened, {})
	at = Buildings.KINDS.get(place.get("kind", ""), {}).get("at", [])
	if at.is_empty(): place = {}
	if not place.is_empty(): MakingPanel.fill(work, MakingPanel.station(main, place))
	elif work.get_child_count() > 0: MakingPanel.fill(work, [])
	stations = main.mod.build.stations(me.position, me.traits.get("storey", 0))
	var f := craft.of(me)
	var now := str([me.bag, f.seen.size(), f.skills, f.designs, f.pin, f.plan, f.processes, f.facts, group, words, picked, old_pick, choice, craft.opened, place.get("data", {}).get("q", []).size(), stations, craft.near_water(me.position, "sea"), _power(me)])
	if now == was: return
	was = now
	var list := ideas()
	if not picked in list: picked = list[0] if not list.is_empty() else ""
	var about := craft.facts(me, picked)
	refitting = me.bag.get(picked, 0) == 1 and Items.one_only(picked) and about.has("parts") and Bench.valid(picked, about.parts)
	if old_pick != picked or old_facts != about:
		old_pick = picked
		old_facts = about.duplicate(true)
		choice = about.parts.duplicate() if refitting else f.designs.get(picked, {}).duplicate()
	if picked != "" and not Bench.valid(picked, choice): choice = {}
	var rows := []
	for k: String in list:
		var reason := craft.missing(me, k, f.designs.get(k, {}))
		if reason != "" and reason != "Have one":
			var parts := Bench.parts(k, me.bag, f.designs.get(k, {}))
			for role: String in parts:
				if reason == UI.item_name(role):
					reason = UI.item_name(parts[role])
					break
		var status := "Ready" if reason == "" else "In bag" if reason == "Have one" else "Needs " + reason.to_lower()
		var mark := UI.text("★", "body", UI.FIRE) if f.designs.has(k) else null
		var b := UI.row_button(k, UI.item_name(k), status, _pick.bind(k), mark, picked == k)
		b.under.add_theme_color_override("font_color", UI.GOOD if reason == "" else UI.QUIET)
		rows.append(b)
	if group == "Starters" and words == "":
		rows.append(UI.prose("Pick up sticks at trees, break off stone at rocks and pull fibre from tufts. Pin a recipe to track supplies.", UI.QUIET))
		rows.append(UI.button("All recipes", func() -> void:
			group = "All"
			category.selected = 0
			refresh(null), "quiet"))
	if list.is_empty(): rows.append(UI.prose("No recipes match this filter.", UI.QUIET))
	MakingPanel.fill(recipes, rows)
	MakingPanel.fill(assembly, _assembly(me) if picked != "" else [])
	MakingPanel.fill(side, _detail(me) if picked != "" else [])
	MakingPanel.fill(skills, _skills(f))
	MakingPanel.fill(processes, _processes(f))

func _choose(role: String, part: String) -> void:
	if refitting: choice = old_facts.parts.duplicate()
	if part == "": choice.erase(role)
	else: choice[role] = part
	refresh(null)

func _assembly(a: Actor) -> Array:
	var k := picked
	var rule: Dictionary = Items.RULES.get(k, {})
	var need := Bench.requirements(k, choice)
	var use := Bench.parts(k, a.bag, choice)
	var rows := [MakingPanel.caption("Replace one part" if refitting else "Choose components" if Items.one_only(k) else "Materials", UI.FIRE)]
	if not refitting and not choice.is_empty(): rows.append(UI.button("Use available materials", _reset, "quiet"))
	var roles := need.keys()
	if Items.one_only(k):
		for role: String in Catalogue.EXTRAS:
			if not role in roles: roles.append(role)
	var reserved := {}
	for role: String in roles:
		var chosen: String = use.get(role, "")
		var n: int = need.get(role, 1)
		var already: bool = refitting and old_facts.parts.get(role, "") == chosen
		var have: int = a.bag.get(chosen, 0) - reserved.get(chosen, 0)
		if not already: reserved[chosen] = reserved.get(chosen, 0) + n
		var status := "Fitted" if already and chosen != "" else "Optional" if chosen == "" else "%d / %d" % [maxi(0, have), n]
		var color := UI.GOOD if already or have >= n else UI.QUIET if chosen == "" else UI.WARN
		var label := UI.item_name(role)
		if role.begins_with("#"): label += "  ·  " + (UI.item_name(chosen) if chosen != "" else "Bare" if role == "#grip" else "None")
		var name := UI.prose(label)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := [UI.row([name, UI.text(status, "small", color)])]
		if role.begins_with("#"):
			var options := []
			if role in Catalogue.EXTRAS and (not refitting or not old_facts.parts.has(role)):
				var plain := UI.slot("", 1, _choose.bind(role, ""), chosen == "")
				plain.bare = "minus"
				plain.tooltip_text = "Leave bare"
				options.append(plain)
			for i: String in Items.with_tag(role.substr(1)):
				if not a.bag.has(i) and i != chosen and not craft.of(a).seen.has(i) and not role in Catalogue.EXTRAS: continue
				var b := MakingPanel.slot(i, a.bag.get(i, 0), _choose.bind(role, i), chosen == i)
				if Items.one_only(k):
					var effect := Bench.modifier(role, i)
					b.tip_more.append(["craft", "%+d%% power   %+d%% life" % [roundi((effect[0] - 1.0) * 100), roundi((effect[1] - 1.0) * 100)]])
				options.append(MakingPanel.faint(b, a.bag.get(i, 0) < n and chosen != i))
			row.append(UI.flow(options))
		else: row[0].add_child(MakingPanel.slot(chosen, n))
		rows.append(UI.column(row, 4))
	for i: String in rule.get("keep", []): rows.append(UI.field("Keep " + UI.item_name(i), MakingPanel.faint(UI.slot(i), not a.bag.has(i))))
	if rule.has("at"):
		rows.append(UI.field(Buildings.name_of(rule.at), UI.text("Nearby" if rule.at in stations else "Required", "small", UI.GOOD if rule.at in stations else UI.WARN)))
	if rule.has("by"): rows.append(UI.text("Beside the sea" if rule.by == "sea" else "By fresh water", "body", UI.QUIET))
	return rows

func _reset() -> void:
	choice = old_facts.parts.duplicate() if refitting else {}
	refresh(null)

func _stat(label: String, n: float, base: float, unit := "") -> Control:
	var delta := n - base
	var parts := [UI.text(String.num(n, 2) + unit)]
	if refitting and absf(delta) >= 0.005:
		var better := delta < 0.0 if unit == " kg" else delta > 0.0
		parts.append(UI.text(("+" if delta > 0.0 else "") + String.num(delta, 2), "small", UI.GOOD if better else UI.BAD))
	return UI.field(label, UI.row(parts))

func _power(me: Actor) -> float:
	var workplace: String = Items.RULES.get(picked, {}).get("at", "")
	if workplace not in Build.DRIVES: return 0.0
	var build: Build = craft.main.mod.build
	var station := build.station(me.position, workplace, me.traits.get("storey", 0))
	return build.wheel(station) if not station.is_empty() else 0.0

func _detail(me: Actor) -> Array:
	var k := picked
	var f := craft.of(me)
	var rule: Dictionary = Items.RULES.get(k, {})
	var need := Bench.requirements(k, choice)
	var use := Bench.parts(k, me.bag, choice)
	var result := craft.work_out(use, need, me, k) if Items.one_only(k) else {}
	var role := ""
	if refitting:
		result.wear = old_facts.wear
		for r: String in use:
			if old_facts.parts.get(r) != use[r]: role = r
		if role == "": result = old_facts
	var list := [UI.row([MakingPanel.slot(k, rule.get("makes", 1), Callable(), false, result), MakingPanel.heading(UI.item_name(k))], 10)]
	var hint: String = Items.RECIPE_NOTE.get(k, "")
	if hint != "": list.append(UI.prose(hint, UI.QUIET))
	if Items.one_only(k):
		list.append(_stat("Power", snappedf(Bench.damage(k, result), 0.1), snappedf(Bench.damage(k, old_facts), 0.1)))
		list.append(_stat("Uses left", Bench.life(k, result), Bench.life(k, old_facts)))
		list.append(_stat("Weight", result.kg, old_facts.get("kg", 0.0), " kg"))
		if refitting: list.append(MakingPanel.meter("Condition", 1.0 - result.wear))
	elif Items.DATA.get(k, {}).has("clothes"):
		var c: Dictionary = Items.DATA[k].clothes
		list.append(MakingPanel.fact("Warmth", "%+.1f°C" % c.warm))
		list.append(MakingPanel.fact("Rain", "%d%%" % (c.dry * 100)))
		list.append(MakingPanel.fact("Armour", "%d%%" % (c.armour * 100)))
		if Items.DATA[k].has("carry"): list.append(MakingPanel.fact("Capacity", "+%d kg   +%d L" % Items.DATA[k].carry))
	if rule.has("time"): list.append(MakingPanel.fact("Work time", "%d s" % ceili(craft.work_time(me, k) / (1.0 + _power(me)))))
	if Catalogue.ALSO.has(k): list.append(UI.prose("Also makes " + Bench.describe(Catalogue.ALSO[k]), UI.QUIET))
	var design := use.duplicate()
	if refitting:
		if role != "":
			var replacement: String = use[role]
			var b := UI.button("Fit " + UI.item_name(replacement).to_lower(), func() -> void: craft.main.ask("craft_swap", [k, role, replacement]), "main")
			b.disabled = craft.refit(me, k, role, replacement).is_empty()
			list.append(b)
			var back := Bench.salvage(k, old_facts, role)
			if not back.is_empty(): list.append(UI.prose("Returns " + Bench.describe(back), UI.QUIET))
			list.append(UI.button("Cancel change", _reset, "quiet"))
		var fix := craft.can_repair(me, k)
		if fix != "": list.append(UI.button("Repair with " + UI.item_name(fix).to_lower(), func() -> void: craft.main.ask("craft_repair", k)))
		elif result.wear >= 0.15: list.append(UI.prose("Bring one original material to repair.", UI.WARN))
		var salvaged := Bench.salvage(k, old_facts)
		if not salvaged.is_empty(): list.append(UI.button("Dismantle", func() -> void:
			UI.confirm("Dismantle " + UI.item_name(k).to_lower() + "?", "Dismantle", func() -> void: craft.main.ask("craft_salvage", k), "Recover " + Bench.describe(salvaged) + ". The tool will be lost."), "quiet"))
	else:
		var lack := craft.missing(me, k, choice)
		var amount := craft.batches(me, k, choice)
		var b := UI.button("Make", func() -> void: craft.main.ask("make", [k, design]), "main")
		b.disabled = lack != "" or amount == 0
		if b.disabled: list.append(UI.prose("Queue full" if lack == "" else "Already in your bag" if lack == "Have one" else "Needs " + lack.to_lower(), UI.WARN))
		list.append(b)
		if amount > 1: list.append(UI.button("Make %d batches" % amount, func() -> void: craft.main.ask("craft_batch", [k, design, amount])))
	list.append(UI.line())
	var pinned: bool = f.pin == k
	list.append(UI.button("Unpin recipe" if pinned else "Pin to HUD", func() -> void: craft.main.ask("craft_pin", ["", {}] if pinned else [k, choice.duplicate()]), "quiet"))
	list.append(UI.button("Remove design" if f.designs.get(k) == design else "Save design", func() -> void: craft.main.ask("craft_design", [k, design]), "quiet"))
	if f.designs.has(k) and f.designs[k] != design and not refitting:
		list.append(UI.button("Load saved design", func() -> void:
			choice = f.designs[k].duplicate()
			refresh(null), "quiet"))
	return list

func _skills(f: Dictionary) -> Array:
	var list := [MakingPanel.caption("Age"), UI.text(craft.age(craft.main.me), "heading")]
	for k: String in Catalogue.SKILLS:
		list.append(MakingPanel.wide(UI.text(Catalogue.SKILLS[k]), 170))
		var bar := UI.bar(f.skills.get(k, 0.0), 1.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var line := UI.row([bar, UI.text("%d / 100" % int(f.skills.get(k, 0.0) * 100.0), "body", UI.QUIET)])
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.append(line)
	return list

func _processes(f: Dictionary) -> Array:
	var list := [UI.field("Learn a process by making its first item. Select a step to view its recipe.", UI.text("%d / %d" % [f.processes.size(), Catalogue.PROCESSES.size()], "body", UI.FIRE))]
	for name: String in Catalogue.PROCESSES:
		var p: Array = Catalogue.PROCESSES[name]
		var done: bool = f.processes.has(name)
		var steps := []
		for item: String in p[1]:
			var b := MakingPanel.slot(item, Items.RULES[item].get("makes", 1), focus_recipe.bind(item), f.seen.has(item))
			steps.append(MakingPanel.faint(b, not f.seen.has(item) and not craft.knows(craft.main.me, item)))
		list.append(UI.card(UI.column([UI.row([UI.text(name, "heading"), UI.spacer(), MakingPanel.caption("Batch ready" if done else "Undiscovered", UI.GOOD if done else UI.QUIET)]), UI.prose(p[0], UI.QUIET), UI.flow(steps)])))
	return list
