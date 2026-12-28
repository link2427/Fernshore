class_name BuildScreen extends RefCounted
## What you know how to build. Picking something puts it in your hands to place.

const COLUMNS := 6
var build: Build
var group := "Shelter"
var picked := ""
var choice := {}
var was := ""
var groups: VBoxContainer
var grid: GridContainer
var side: VBoxContainer

func make() -> Control:
	was = ""
	groups = UI.column([], 4)
	grid = UI.grid([], COLUMNS)
	side = UI.column([], 8)
	MakingPanel.wide(side, 340)
	return UI.row([groups, MakingPanel.wide(UI.scroll(grid, 380.0), COLUMNS * 53.0 + 14.0, 380.0), side], 18)

func refresh(_c: Control) -> void:
	var me: Actor = build.main.me
	var now := str([me.bag, group, picked, choice, build.main.mod.craft.of(me).seen.size()])
	if now == was: return
	was = now
	var kinds := Buildings.KINDS.keys().filter(func(k: String) -> bool: return Buildings.KINDS[k].group == group and build.can_build(me, k))
	if not picked in kinds: picked = kinds[0] if not kinds.is_empty() else ""
	var list: Array = Buildings.GROUPS.map(func(g: String) -> Control: return MakingPanel.wide(UI.button(g, func() -> void:
		group = g
		refresh(null), "main" if g == group else "quiet"), 150))
	list.append(UI.button("Riverworks", func() -> void: build.main.hud.toggle_screen("rivers"), "quiet", "water"))
	list.append(UI.button("Take down", func() -> void: build.pick("down"), "danger"))
	MakingPanel.fill(groups, list)
	var slots := []
	for k: String in kinds:
		var enough := not Items.pick(Buildings.KINDS[k].need, me.bag).has("")
		slots.append(MakingPanel.faint(UI.slot(k, 1, func() -> void:
			picked = k
			choice = {}
			refresh(null), k == picked), not enough))
	if slots.is_empty(): slots.append(UI.text("No ideas yet", "body", UI.QUIET))
	MakingPanel.fill(grid, slots)
	MakingPanel.fill(side, _detail(me) if picked != "" else [])

func _detail(me: Actor) -> Array:
	var b: Dictionary = Buildings.KINDS[picked]
	var need: Dictionary = b.need.duplicate()
	if b.has("parts"):
		for p: Array in Buildings.pieces(picked):
			for k: String in Buildings.KINDS[p[0]].need: need[k] = need.get(k, 0) + Buildings.KINDS[p[0]].need[k]
	var list := [UI.row([UI.slot(picked, 1), UI.text(b.name, "heading")], 10)]
	list.append_array(MakingPanel.needs(me, need, choice, func() -> void: refresh(null)))
	if b.has("holds"): list.append(MakingPanel.fact("Room", "%d l" % b.holds))
	if b.has("trap") and b.trap.dmg > 0.0: list.append(MakingPanel.fact("Damage", str(int(b.trap.dmg))))
	if picked in Build.DRIVES: list.append(MakingPanel.fact("Waterwheel", Build.DRIVES[picked]))
	list.append(UI.button("Place", func() -> void: build.pick(picked, choice.duplicate()), "main"))
	return list
