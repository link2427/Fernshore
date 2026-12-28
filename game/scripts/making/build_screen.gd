class_name BuildScreen extends RefCounted
## One catalogue for solo and shared plans. A recipe can be previewed long
## before its first ingredient is found. Placing the drawing costs nothing.

const ModelView := preload("res://scripts/making/settle_view.gd")
var build: Build
var view: ModelView
var studio: PanelContainer
var group := "Shelter"
var picked := ""
const SWATCHES := [Color("c38b48"), Color("f3e8d3"), Color("54826a"), Color("b65135"), Color("443632")]
var finish := 0
var project := 0
var choice := {}
var was := ""
var query := ""
var search: LineEdit
var groups: VBoxContainer
var rows: VBoxContainer
var side: VBoxContainer
var actions: VBoxContainer
var list_scroll: ScrollContainer
var detail_scroll: ScrollContainer
var header: Label

func make() -> Control:
	was = ""
	query = ""
	build.stop_placing()
	groups = UI.column([], 3)
	rows = UI.column([], 3)
	side = UI.column([], 6)
	actions = UI.column([], 6)
	list_scroll = UI.scroll(rows, 365.0)
	detail_scroll = UI.scroll(side, 182.0)
	view = ModelView.new()
	studio = UI.card(view, "Well")
	for pane: Control in [list_scroll, detail_scroll]:
		pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	search = UI.search(func(words: String) -> void:
		query = words.strip_edges().to_lower()
		list_scroll.scroll_vertical = 0
		refresh(null), "Search all blueprints")
	header = UI.text("", "small", UI.QUIET)
	var catalogue := UI.column([search, header, list_scroll], 6)
	var inspect := UI.column([studio, detail_scroll, actions], 8)
	return UI.row([MakingPanel.wide(groups, 152), MakingPanel.wide(catalogue, 264), MakingPanel.wide(inspect, 316)], 16)

func _change_group(g: String) -> void:
	group = g
	picked = ""
	choice.clear()
	search.text = ""
	query = ""
	list_scroll.scroll_vertical = 0
	detail_scroll.scroll_vertical = 0
	refresh(null)

func refresh(_c: Control) -> void:
	var me: Actor = build.main.me
	var sites := build.projects(me)
	var craft: Craft = build.main.mod.craft
	var state := [me.bag, group, picked, choice, query, finish, project, craft.of(me).seen.size(), craft.of(me).skills, build.storey(me)]
	for site: Dictionary in sites.values(): state.append([site.id, site.left, site.complete, site.contributors])
	var now := str(state)
	if now == was: return
	was = now
	var nav := []
	nav.append(UI.button("Projects (%d)" % sites.size(), _change_group.bind("Projects"), "main" if group == "Projects" else "normal"))
	nav.append(UI.line())
	for g: String in Buildings.GROUPS:
		var tab := UI.button(g, _change_group.bind(g), "main" if g == group and query == "" else "quiet")
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav.append(tab)
	nav.append(UI.line())
	nav.append(UI.button("Riverworks  ·  %s" % build.main.hud.key_name(KEY_Y), func() -> void: build.main.hud.toggle_screen("rivers"), "quiet", "water"))
	nav.append(UI.button("Take down", func() -> void: build.pick("down"), "danger"))
	if build.storey(me):
		nav.append(UI.button("Drop down", func() -> void:
			UI.confirm("Leave the loft?", "Drop down", func() -> void:
				build.main.ask("build_descend")
				build.main.hud.close_screen(), "The fall costs some health. Stairs are safer."), "quiet"))
	MakingPanel.fill(groups, nav)
	search.visible = group != "Projects"
	if group == "Projects":
		studio.visible = not sites.is_empty()
		_sites(me, sites)
		return
	var kinds := []
	for k: String in Buildings.KINDS:
		var b: Dictionary = Buildings.KINDS[k]
		if query != "":
			if not b.name.to_lower().contains(query) and not b.group.to_lower().contains(query): continue
		elif b.group != group: continue
		kinds.append(k)
	header.text = "%s  /  %d" % ["Search" if query != "" else group, kinds.size()]
	if not picked in kinds:
		picked = kinds[0] if not kinds.is_empty() else ""
		choice.clear()
	var list := []
	for k: String in kinds:
		var b: Dictionary = Buildings.KINDS[k]
		var reason := build.locked(me, k)
		var need := Buildings.cost(k)
		var enough := not Items.pick(need, me.bag).has("")
		var sub := "All materials ready" if enough else "%d materials" % build._sum(need)
		if b.has("parts"): sub = "%d pieces  /  %d materials" % [Buildings.pieces(k).size(), build._sum(need)]
		var row := UI.row_button(k, b.name, reason if reason != "" else sub, func() -> void:
			picked = k
			choice = {}
			detail_scroll.scroll_vertical = 0
			refresh(null), null, k == picked)
		row.picture.custom_minimum_size = Vector2(42, 42)
		row.under.add_theme_color_override("font_color", UI.QUIET if reason != "" or not enough else UI.GOOD)
		list.append(row)
	if list.is_empty(): list.append(UI.empty("No matching blueprints"))
	MakingPanel.fill(rows, list)
	MakingPanel.fill(actions, [])
	studio.visible = picked != ""
	MakingPanel.fill(side, _detail(me) if picked != "" else [])

func _detail(me: Actor) -> Array:
	var b: Dictionary = Buildings.KINDS[picked]
	var list := []
	view.inspect(picked, finish)
	var info := []
	if b.has("parts"): info.append("%d x %d / %d pieces" % [b.parts[0], b.parts[1], Buildings.pieces(picked).size()])
	else: info.append("%d durability" % int(b.hp))
	if b.has("holds"): info.append("%d litres" % b.holds)
	if b.has("trap") and b.trap.dmg > 0.0: info.append("%d damage" % b.trap.dmg)
	list.append(UI.row([UI.text(b.name, "heading"), UI.spacer(), UI.text("Drag to rotate", "tiny", UI.QUIET)], 3))
	list.append(UI.text("  ·  ".join(info), "small", UI.QUIET))
	var colors := []
	for i in Buildings.STYLES.size():
		var swatch := UISwatch.new(SWATCHES[i], func() -> void:
			finish = i
			refresh(null))
		swatch.tooltip_text = Buildings.STYLES[i]
		swatch.mark(i == finish)
		colors.append(swatch)
	list.append(UI.row([UI.row(colors, 3), UI.spacer(), UI.text(Buildings.STYLES[finish], "small", UI.QUIET)], 2))
	if b.has("hint"): list.append(UI.prose(b.hint.replace(" E ", " " + build.main.hud.key_name(KEY_E) + " ").replace(" E.", " " + build.main.hud.key_name(KEY_E) + "."), UI.QUIET))
	if picked in Build.DRIVES: list.append(MakingPanel.fact("Waterwheel", Build.DRIVES[picked]))
	if picked == "bed": list.append(UI.prose("%s sets your home. Press %s to rest." % [build.main.hud.key_name(KEY_E), build.main.hud.key_name(KEY_Z)], UI.QUIET))
	var cost := Buildings.cost(picked)
	if not cost.is_empty():
		list.append(UI.line())
		list.append(UI.text("Materials", "small", UI.QUIET))
		for k: String in cost: list.append(_requirement(me, k, cost[k], true))
	var reason := build.locked(me, picked)
	if build.storey(me) and (b.has("ground") or b.has("parts")): reason = "Build this on the ground"
	var place := UI.button("Place blueprint" if reason == "" else reason, func() -> void: build.pick(picked, choice.duplicate(), finish), "main")
	place.disabled = reason != ""
	var help := "Build with %s or supply via Projects." % build.main.hud.key_name(KEY_E)
	if cost.is_empty(): help = "This piece is ready to use as soon as you place it."
	MakingPanel.fill(actions, [UI.prose(help, UI.QUIET), place])
	return list

func _requirement(me: Actor, k: String, amount: int, choose: bool) -> Control:
	var tagged := k.begins_with("#")
	var options := Items.with_tag(k.substr(1)) if tagged else [k]
	var have := 0
	for item: String in options: have += me.bag.get(item, 0)
	var selected: String = choice.get(k, "") if choose else ""
	if selected != "": have = me.bag.get(selected, 0)
	var name_: String = Items.NAMES.get(selected if selected != "" else k, k.capitalize())
	var value := UI.text("%d / %d" % [have, amount], "body", UI.GOOD if have >= amount else UI.WARN)
	var icon: String = selected if selected != "" else options[0]
	if choose and tagged:
		var examples := PackedStringArray()
		for item: String in options.slice(0, 2): examples.append(Items.NAMES.get(item, item))
		return UI.row_button(icon, name_, " or ".join(examples) if selected == "" else "Selected  ·  Change", func() -> void:
			var next := options.find(choice.get(k, "")) + 1
			if next < options.size(): choice[k] = options[next]
			else: choice.erase(k)
			refresh(null), value, selected != "")
	return UI.row([UI.picture(icon, 30), UI.text(name_), UI.spacer(), value], 8)

func _sites(me: Actor, sites: Dictionary) -> void:
	header.text = "Shared projects  /  %d nearby" % sites.size()
	if not sites.has(project): project = sites.keys()[0] if not sites.is_empty() else 0
	var list := []
	for id: int in sites:
		var site: Dictionary = sites[id]
		var n: int = site.all - build._sum(site.left)
		var delta: Vector2 = site.pos - me.position
		var direction: String = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"][posmod(roundi(delta.angle() * 4.0 / PI), 8)]
		var distance := "%d m %s" % [ceili(delta.length() / Art.M), direction] if delta.length() > 10.0 else "Here"
		list.append(UI.row_button(site.kind, Buildings.name_of(site.kind), "%s  ·  %d / %d supplied" % [distance, n, site.all], func() -> void:
			project = id
			refresh(null), null, project == id))
	if sites.is_empty(): list.append(UI.empty("No unfinished plans nearby"))
	MakingPanel.fill(rows, list)
	if project == 0:
		MakingPanel.fill(side, [UI.text("Build together", "heading"), UI.prose("Choose a blueprint and place it. Anyone near the site can bring materials from their bag and help finish it.", UI.QUIET)])
		MakingPanel.fill(actions, [UI.button("Browse plans", _change_group.bind("Plans"), "main")])
		return
	var site: Dictionary = sites[project]
	var n: int = site.all - build._sum(site.left)
	var total: int = site.complete + site.pieces.size()
	view.inspect(site.kind, site.style)
	var progress: String = "%s  ·  %d of %d pieces built" % [site.by, site.complete, total] if total > 1 else "Planned by " + site.by
	var detail := [UI.row([UI.text(Buildings.name_of(site.kind), "heading"), UI.spacer(), UI.text(Buildings.STYLES[site.style], "small", UI.FIRE)]),
		UI.text(progress, "small", UI.QUIET),
		UI.bar(float(n), float(maxi(site.all, 1))), UI.text("Remaining materials", "small", UI.QUIET)]
	for k: String in site.left: detail.append(_requirement(me, k, site.left[k], false))
	if not site.contributors.is_empty():
		detail.append(UI.line())
		for name_: String in site.contributors: detail.append(MakingPanel.fact(name_, "%d supplied" % site.contributors[name_]))
	var deliver := UI.button("Deliver from bag", func() -> void: build.main.ask("build_deliver", site.id), "main")
	deliver.disabled = not site.ready
	var buttons := [UI.prose("Give up to 24 matching materials." if site.ready else "Bring the remaining materials to this site.", UI.QUIET), deliver]
	if site.by == me.title:
		buttons.append(UI.button("Cancel unfinished pieces", func() -> void:
			UI.confirm("Cancel unfinished pieces?", "Remove plans", func() -> void:
				build.main.ask("build_cancel", site.id), "Materials return to the ground. Finished pieces stay in place."), "quiet"))
	MakingPanel.fill(side, detail)
	MakingPanel.fill(actions, buttons)
