extends VBoxContainer
## An expedition record shared by the crew, with private notebooks for each castaway.
## Pages are built on demand. Arriving co-op data never replaces a focused text editor.

const CHAPTERS := ["Expedition", "Animals", "Plants", "Recipes", "Notes", "History"]
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const PATHS := ["", "tracks", "water", "shelter"]
const POINTERS := {
	"year": "Prepare a shelter and stock food for the changing seasons.",
	"map": "Chart new regions across the island. Follow the coast or sail beyond it.",
	"king": "Look for enormous tracks. Bring allies, weapons and dressings.",
	"deep": "Find a cave and descend through all three levels.",
	"ship": "Lay a ship keel on a beach. Carry wood, rope, fibre and cooked meat to it."
}
const TEMPER := {"flee": "Retreats from danger", "hunt": "Pursues prey", "stand": "Defends its ground", "ambush": "Waits in the water", "scavenge": "Follows blood", "thief": "Steals food"}
const HEIGHT := 385.0
const Workshop := preload("res://scripts/making/workshop.gd")
const INK := Color("433727")
const PAGE := Color("e3d2a6")
var main: Node2D
var story: Story
var tabs := TabBar.new()
var content := VBoxContainer.new()
var notes_list: VBoxContainer
var notes_hash := -1
var completed := 0
var draft: TextEdit
var sharing: CheckButton
var count: Label
var index := ""
var chosen: VBoxContainer
var page_size := Vector2(824, HEIGHT + 54)

func prepare(source: Story) -> void:
	story = source
	main = story.main
	custom_minimum_size = page_size
	for title: String in CHAPTERS: tabs.add_tab(title)
	tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	tabs.tab_changed.connect(func(i: int) -> void:
		UI.sound("click")
		show_page(i))
	var chart := UI.button("Map", func() -> void: main.hud.toggle_screen("map"), "quiet", "map")
	add_child(UI.row([tabs, chart]))
	add_child(content)
	show_page(0)

func fit_book(available: Vector2) -> void:
	var fit := (available - Vector2(4, 5)).clamp(Vector2(742, 326), Vector2(824, HEIGHT + 54))
	if page_size == fit: return
	page_size = fit
	custom_minimum_size = page_size
	_resize_panes()

func _resize_panes() -> void:
	for pane: ScrollContainer in content.find_children("*", "ScrollContainer", true, false):
		if not pane.has_meta("height"): pane.set_meta("height", pane.custom_minimum_size.y)
		pane.custom_minimum_size.y = maxf(pane.get_meta("height") - (HEIGHT + 54 - page_size.y), 180)

func _empty(box: Control) -> void:
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()

func show_page(page: int) -> void:
	_empty(content)
	notes_list = null
	index = ""
	match page:
		0: _expedition()
		1, 2, 3: _index(page)
		4: _notes()
		5: _history()
	_resize_panes()
	if is_inside_tree(): UI.appear(content, 0.995)

func renew() -> void:
	if tabs.current_tab == 0 and completed != story.done.size():
		show_page(0)
	if is_instance_valid(notes_list):
		var state := hash([story.local_notes(), story.shared])
		if state != notes_hash: _entries(state)

func _paper(kid: Control, margin := 16) -> PanelContainer:
	var page := UI.card(kid)
	page.add_theme_stylebox_override("panel", UILook.box(PAGE, margin, 3, Color("a99467")))
	var noise: Texture2D = load("res://art/noise.png")
	page.draw.connect(func() -> void:
		var r := Rect2(Vector2(6, 6), page.size - Vector2(12, 12))
		page.draw_rect(r, Color(INK, 0.25), false, 1)
		page.draw_texture_rect(noise, Rect2(Vector2.ZERO, page.size), false, Color(0.75, 0.5, 0.2, 0.10))
		if page.size.x >= 420:
			var foot := Vector2(page.size.x - 81, page.size.y - 9)
			UILook.fern(page, foot, Vector2(page.size.x - 22, 14), 11, Color(INK, 0.33))
			UILook.fern(page, foot, Vector2(page.size.x - 16, page.size.y - 37), 3, Color(INK, 0.22), 8)
		for k in 13:
			var y := fposmod(k * 27.06, r.size.y)
			page.draw_line(Vector2(8, y + 6), Vector2(page.size.x - 8, y + 6), Color(INK, 0.045)))
	return page

func _expedition() -> void:
	completed = story.done.size()
	var goals := []
	for goal: String in Lore.GOALS:
		var finished := story.done.has(goal)
		var header := UI.row([UI.picture("check" if finished else "flag", 17, UI.GOOD if finished else UI.FIRE), UI.text(Lore.GOALS[goal].title), UI.spacer()])
		if finished:
			header.add_child(UI.button("Read", func() -> void: story.show_milestone(goal), "quiet", "journal"))
		else:
			var bar := UI.bar(story.progress(goal), 1, UI.FIRE)
			bar.custom_minimum_size = Vector2(88, 5)
			header.add_child(bar)
		var detail: String = "Day %d   ·   %s" % story.done[goal] if finished else POINTERS[goal]
		var hint := UI.prose(detail, UI.QUIET, 355)
		hint.add_theme_font_size_override("font_size", 13)
		goals.append(UI.column([header, hint], 3))
	var island: String = main.island_name if not main.island_name.is_empty() else "Fernshore"
	var stamp := UI.text("%s     /     DAY %d" % [SEASONS[main.mod.sky.season].to_upper(), main.days], "tiny", INK)
	var place := UI.text(island, "title", INK)
	place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var miles: float = story.totals(main.me).get("walked", 0.0)
	var count_line := UI.text("%.1f km travelled   ·   %d finds" % [miles / 1000, story.seen.size()], "small", INK)
	var title := UI.column([stamp, place, count_line], 3)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var rose := Control.new()
	rose.custom_minimum_size = Vector2(68, 78)
	rose.draw.connect(func() -> void: UILook.rose(rose, rose.size * 0.5, 32, INK))
	var header := _paper(UI.row([title, rose]))
	var path: String = story.directions.get(story.owner_of(main.me), "")
	var next := UI.choice(["No field goal", "Follow an animal", "Mark a water source", "Build a shelter"],
		maxi(0, PATHS.find(path)), func(i: int) -> void: main.ask("story_focus", PATHS[i]))
	next.tooltip_text = "Show this goal after any pinned recipe."
	var rows := [header, UI.text("NEXT FIELD GOAL", "tiny", UI.FIRE), next, UI.line(), UI.text("RECOVERED WRITINGS", "tiny", UI.FIRE)]
	if story.found.is_empty():
		rows.append(UI.prose("Search the shore, old camps and caves. Writings you read there are kept here.", UI.QUIET, 284))
	for n: int in story.found:
		rows.append(UI.row_button("journal", Lore.FOUND[n].title, "Day %d   ·   %s" % story.found[n], func() -> void: story.told("story_read", n)))
	rows.append(UI.line())
	rows.append(UI.text("FIELD NOTES", "tiny", UI.FIRE))
	if not story.events.is_empty():
		var recent: Dictionary = story.events[0]
		rows.append(UI.prose("Day %d   ·   %s\n%s" % [recent.day, recent.who, recent.title], UI.INK, 280))
	rows.append(UI.button("Add a note", func() -> void: tabs.current_tab = 4, "quiet", "edit"))
	var right := UI.scroll(UI.column(rows, 10), HEIGHT)
	var left := UI.scroll(UI.column([UI.text("ISLAND GOALS", "tiny", UI.FIRE), UI.column(goals, 14)]), HEIGHT)
	content.add_child(UI.split(left, right, 0.55, 24))

func _index(page: int) -> void:
	var catalog := []
	match page:
		1:
			for k: String in story.seen:
				if k.begins_with("beast:"): catalog.append(k.trim_prefix("beast:"))
		2:
			for k: String in Items.THINGS:
				if Nature.is_plant(k) and story.seen.has("item:" + Items.THINGS[k].gives): catalog.append(k)
		3:
			for k: String in Items.RECIPES:
				if k in Catalogue.STARTERS or main.mod.craft.knows(main.me, k): catalog.append(k)
	var rows := UI.column([], 2)
	var list := UI.scroll(rows, HEIGHT - 48)
	var search := UI.search(func(query: String) -> void:
		for child: UIRow in rows.get_children(): child.visible = child.title.text.to_lower().contains(query.strip_edges().to_lower())
		list.scroll_vertical = 0, "Find in " + CHAPTERS[page].to_lower())
	chosen = UI.column([], 10)
	var detail := UI.scroll(chosen, HEIGHT)
	var left := UI.column([search, list])
	content.add_child(UI.split(left, detail, 0.35))
	for key: String in catalog:
		var title := UI.item_name(key)
		var sub := ""
		var icon := key
		match page:
			1:
				title = Species.ALL.get(key, {}).get("name", key.capitalize())
				icon = "paw"
				sub = "First seen on day %d" % story.seen["beast:" + key][1]
			2:
				icon = Items.THINGS[key].gives
				title = Nature.NAMES.get(key, UI.item_name(icon))
				sub = "Day %d   ·   %s" % [story.seen["item:" + icon][1], "Herb" if Medical.HERBS.has(key) else "Forage"]
			3: sub = Items.RULES.get(key, {}).get("group", "Camp")
		var row := UI.row_button(icon, title, sub, func() -> void:
			_select(page, key, rows, detail))
		row.set_meta("entry", key)
		rows.add_child(row)
	if catalog.is_empty():
		var hint: String = ["", "Approach an animal to record its appearance, behaviour and movements.", "Gather a plant to record its features. Similar herbs can have very different effects.", "Gather sticks, stone and fibre to discover your first tools."][page]
		chosen.add_child(_paper(UI.column([UI.text("First entry", "title", INK), UI.prose(hint, INK, 325)])))
		chosen.add_child(UI.button("Open Craft" if page == 3 else "Add a field note", func() -> void:
			if page == 3: main.hud.toggle_screen("craft")
			else: tabs.current_tab = 4, "quiet"))
	else: _select(page, catalog[0], rows, detail)

func _select(page: int, key: String, rows: Control, detail: ScrollContainer) -> void:
	index = key
	for row: UIRow in rows.get_children(): row.choose(row.get_meta("entry") == key)
	_empty(chosen)
	detail.scroll_vertical = 0
	match page:
		1: _animal(key)
		2: _plant(key)
		3: _recipe(key)
	if is_inside_tree(): UI.appear(chosen, 0.99)

func _animal(kind: String) -> void:
	var species: Dictionary = Species.ALL.get(kind, {})
	var title: String = species.get("name", kind.capitalize())
	var animal := UI.picture("paw", 134)
	animal.custom_minimum_size.x = 166
	var file := "res://art/%s.png" % species.get("rig", kind)
	if ResourceLoader.exists(file):
		var sheet: Texture2D = load(file)
		var plate := AtlasTexture.new()
		plate.atlas = sheet
		var cell := sheet.get_width() / 13
		plate.region = Rect2(cell * 0.02, cell * 0.25, cell * 0.96, cell * 0.64)
		plate.filter_clip = true
		animal.texture = plate
		animal.self_modulate = Color("eddbb6")
	var species_name := UI.prose(title, INK, 207)
	species_name.add_theme_font_override("font", UILook.display())
	species_name.add_theme_font_size_override("font_size", 19)
	var info := UI.column([UI.text("FAUNA    /    %s" % {"day": "DIURNAL", "night": "NOCTURNAL", "any": "ALL HOURS", "dusk": "DUSK"}.get(species.get("awake", "any"), "ALL HOURS"), "tiny", INK),
		species_name, UI.text(TEMPER.get(species.get("temper", ""), "Wild animal"), "body", INK),
		UI.text("Diet   ·   " + species.get("diet", species.get("eats", "unknown")).capitalize(), "small", INK)], 4)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	chosen.add_child(_paper(UI.row([animal, info], 12), 10))
	if Species.ALL.has(kind):
		var guide := UI.button("View species", func() -> void:
			main.hud.toggle_screen("guide")
			var page: UIFieldGuide = main.hud.inside
			page.chosen = kind
			page._filter(), "quiet", "journal")
		var calls := UI.button("Hear calls", func() -> void:
			main.mod.acoustics.reading = kind
			main.hud.toggle_screen("calls"), "quiet", "sound")
		chosen.add_child(UI.row([guide, calls]))
	var traits := PackedStringArray()
	if species.has("pack"): traits.append("Hunts in a pack")
	if species.has("fire"): traits.append("Avoids fire")
	if species.has("blow"): traits.append(species.blow.capitalize() + " attack")
	if species.has("roams"): traits.append("Ranges widely")
	if not traits.is_empty(): chosen.add_child(UI.prose("    ·    ".join(traits), UI.QUIET, 368))
	var reports: Array = story.trails.get(kind, []).duplicate()
	reports.reverse()
	chosen.add_child(UI.text("SIGHTINGS    /    MOVEMENT", "tiny", UI.FIRE))
	for r: Dictionary in reports:
		var who := "%s   ·   %s   ·   %s" % [_date(r), SEASONS[r.season], r.place]
		var line := UI.row_button("paw", who, "%s    /    %s" % [r.who, ", ".join(r.acts)], func() -> void: main.mod.map.show_place(r.p, title, kind), UI.picture("map", 20))
		line.disabled = r.p.x > 199000
		line.tooltip_text = "Trace sightings on your map" if not line.disabled else "Below the surface"
		chosen.add_child(line)
	if reports.is_empty(): chosen.add_child(UI.text("Find this species again to record its movements.", "small", UI.QUIET))

func _plant(key: String) -> void:
	var item: String = Items.THINGS[key].gives
	var d: Array = story.seen["item:" + item]
	var title: String = Nature.NAMES.get(key, UI.item_name(item))
	var pic := UI.picture(item, 97)
	var path := "res://art/" + key + ".png"
	if ResourceLoader.exists(path): pic.texture = load(path)
	var desc: String = "Collect " + UI.item_name(item).to_lower()
	var identified: bool = key in main.mod.medical.of(main.me).known
	if Medical.HERBS.has(key):
		title = Medical.HERBS[key][0 if identified else 1]
		desc = Medical.HERBS[key][1] if identified else "Identity unconfirmed"
	var info := UI.column([UI.text("FLORA    /    DAY %d" % d[1], "tiny", INK), UI.text(title, "title", INK), UI.text(desc, "body", INK)], 5)
	chosen.add_child(_paper(UI.row([pic, info], 18)))
	chosen.add_child(UI.text("Collected by " + d[2], "small", UI.QUIET))
	if Medical.HERBS.has(key):
		if not identified:
			chosen.add_child(UI.prose("Unidentified herb. Look-alikes can be poisonous. The Health screen records what you learn about them.", UI.WARN, 390))
			return
		var effect: Dictionary = Medical.HERBS[key][2]
		chosen.add_child(UI.text("Poisonous" if effect.has("poison") else "Identified", "heading", UI.BAD if effect.has("poison") else UI.GOOD))
		chosen.add_child(UI.prose("Habitat   ·   " + ", ".join(Medical.HERBS[key][3].keys()).replace("_", " "), UI.QUIET, 390))
	if Items.FOOD.has(item):
		var food: Array = Items.FOOD[item]
		chosen.add_child(UI.stat("energy", "Energy", "%d kcal" % food[0]))
		chosen.add_child(UI.stat("water", "Water", "%d%%" % food[2]))
	var uses := []
	for k: String in Items.RECIPES:
		if Items.RECIPES[k].has(item) and main.mod.craft.knows(main.me, k): uses.append(UI.item_name(k))
	if not uses.is_empty(): chosen.add_child(UI.section("Known uses", UI.prose(", ".join(uses), UI.INK, 408)))

func _recipe(key: String) -> void:
	var note: String = Items.RECIPE_NOTE.get(key, "")
	var title := UI.text(UI.item_name(key), "title", INK)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	chosen.add_child(_paper(UI.row([UI.picture(key, 69), title], 15)))
	if not note.is_empty(): chosen.add_child(UI.prose(note, UI.QUIET, 407))
	var costs: Dictionary = Workshop.costs(key, Workshop.parts(key, main.me.bag, {}))
	for k: String in costs:
		var have: int = main.me.bag.get(k, 0)
		chosen.add_child(UI.stat(k, UI.item_name(k), "%d / %d" % [have, costs[k]], UI.GOOD if have >= costs[k] else UI.WARN))
	var at: String = Items.RULES.get(key, {}).get("at", "")
	if at != "": chosen.add_child(UI.stat("craft", "Workspace", UI.item_name(at)))
	var track := UI.button("Unpin" if main.mod.craft.pinned() == key else "Track recipe", func() -> void:
		main.ask("craft_pin", ["" if main.mod.craft.pinned() == key else key, {}])
		main.hud.close_screen(), "main", "pin")
	chosen.add_child(UI.row([track, UI.button("Craft", func() -> void: main.mod.craft.craft_screen.focus_recipe(key), "quiet", "craft")]))

func _notes() -> void:
	draft = TextEdit.new()
	draft.placeholder_text = "Write a note about this place…"
	draft.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	draft.custom_minimum_size = Vector2(300, 161)
	draft.context_menu_enabled = true
	count = UI.text("0 / 280", "small", UI.QUIET)
	sharing = UI.toggle(false, func(_on: bool) -> void: _update_count())
	var save := UI.button("Save note", _record, "main", "edit")
	draft.text_changed.connect(func() -> void:
		save.disabled = draft.text.strip_edges().is_empty() or draft.text.length() > 280
		_update_count())
	save.disabled = true
	var form := UI.column([UI.text("New entry", "heading"), draft, UI.field("Share with everyone", sharing),
		UI.row([save, UI.spacer(), count]), UI.prose("Each note saves your current position. Select its pin to find your way back.", UI.QUIET, 268)], 11)
	notes_list = UI.column([], 8)
	content.add_child(UI.split(UI.scroll(form, HEIGHT), UI.scroll(notes_list, HEIGHT), 0.43, 16))
	notes_hash = -1
	renew()

func _update_count() -> void:
	count.text = "%s    ·    %d / 280" % ["Shared" if sharing.button_pressed else "Personal", draft.text.length()]
	count.add_theme_color_override("font_color", UI.BAD if draft.text.length() > 280 else UI.QUIET)

func _record() -> void:
	if draft.text.strip_edges().is_empty() or draft.text.length() > 280: return
	var book: Array = story.shared if sharing.button_pressed else story.local_notes()
	if book.size() >= Story.MAX_NOTES:
		count.text = "Erase a note first"
		return
	main.ask("story_write", [draft.text, sharing.button_pressed])
	draft.clear()
	draft.release_focus()
	sharing.button_pressed = false
	_update_count()
	renew()

func _entries(state: int) -> void:
	notes_hash = state
	_empty(notes_list)
	for group: Array in [["PERSONAL", story.local_notes()], ["SHARED", story.shared]]:
		var rows: Array = group[1]
		notes_list.add_child(UI.text("%s   /   %d" % [group[0], rows.size()], "tiny", UI.FIRE))
		if rows.is_empty(): notes_list.add_child(UI.text("No entries yet", "small", UI.QUIET))
		for n: Dictionary in rows:
			var head := UI.row([UI.text("%s   ·   %s" % [_date(n), n.who], "small", UI.QUIET), UI.spacer()])
			if n.p.x < 199000:
				head.add_child(UI.icon_button("pin", func() -> void: main.mod.map.show_place(n.p, "Note on day %d" % n.day), "Show on map"))
			if n.get("owner", "") == story.owner_of(main.me):
				head.add_child(UI.icon_button("trash", func() -> void:
					UI.confirm("Erase this note?", "Erase", func() -> void:
						main.ask("story_erase", n.id)
						renew()), "Erase note"))
			notes_list.add_child(UI.card(UI.column([head, UI.prose(n.text, UI.INK, 288)], 3)))

func _date(n: Dictionary) -> String: return "Day %d    %02d:%02d" % [n.day, n.time / 60, n.time % 60]

func _history() -> void:
	var records := []
	for e: Dictionary in story.events:
		var row := UI.row_button(e.icon, e.title, "%s   ·   %s" % [_date(e), e.who], func() -> void: main.mod.map.show_place(e.p, e.title), UI.picture("pin", 16))
		row.disabled = e.p.x >= 199000
		records.append(row)
	if records.is_empty(): records.append(UI.prose("Explore the island to begin your record.", UI.QUIET, 280))
	var stats := []
	for who: String in story.tally:
		var numbers := [UI.text(story.name_for(who), "heading")]
		for fact: Array in story._numbers(who): numbers.append(UI.field(fact[0], UI.text(fact[1])))
		stats.append(UI.card(UI.column(numbers, 5)))
	for p: Dictionary in story.people:
		stats.append(UI.stat("skull", p.name, "Days %d–%d   %s" % [p.from, p.to, p.why]))
	for k: String in story.seen:
		if k.begins_with("made:") or k.begins_with("beast:"): continue
		var find: Array = story.seen[k]
		stats.append(UI.stat("leaf" if k.begins_with("item:") else "flag", find[0], "Day %d" % find[1]))
	var recent := UI.section("Recent events", UI.scroll(UI.column(records, 3), HEIGHT - 29))
	var totals := UI.section("Expedition totals and discoveries", UI.scroll(UI.column(stats), HEIGHT - 29))
	content.add_child(UI.split(recent, totals, 0.54))
