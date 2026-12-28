extends "res://tests/bot.gd"
# parts: readback
## --bot=fieldbook:album writes a gallery in user:// with the same route as the headless checks.

var pictures := false

func album() -> void:
	pictures = true
	await readback()

func gallery(which: String) -> void:
	await wait(0.22)
	if pictures: await shot("fieldbook_" + which)

func fits(what: String) -> void:
	var h: Hud = main.hud
	check(what + " fits", Rect2(Vector2.ZERO, h.game.size).encloses(h.frame.get_rect()), [h.frame.get_rect(), h.inside.size])

func readback() -> void:
	var h: Hud = main.hud
	Prefs.set_it("immersive", false)
	Prefs.set_it("guide", true)
	h.set_ui_scale(1.0)
	await gallery("cover")
	h.menu.open("settings")
	h.set_ui_scale(1.5)
	await gallery("settings")
	check("Settings within viewport", Rect2(Vector2.ZERO, h.menu.size).encloses(h.menu.panel.get_rect()), h.menu.panel.get_rect())
	h.set_ui_scale(1.0)
	main.host_game("Clara", 4242, 0, {"name": "Kestrel Cove"})
	if not main.playing:
		check("island opens", false)
		get_tree().quit(1)
		return
	calm()
	await gallery("camp")
	var story: Story = main.mod.story
	var chart: Atlas = main.mod.map
	var a: Actor = main.me
	var p := a.position
	check("riverworks, field guide and calls have distinct bindings", h.screens.rivers.key == KEY_Y and h.screens.guide.key == KEY_K and h.screens.calls.key == KEY_N)
	check("first camp teaches the first tool", h.game.guide.visible and "axe" in h.game.guide_task.text.to_lower(), h.game.guide_task.text)
	check("first camp card is compact on arrival", h.game.guide.size.y < 175, h.game.guide.size)
	var under_dial := h.game.name_point(h.game.dial.position, 90, false)
	check("player names clear the clock", under_dial.y > h.game.dial.get_rect().end.y)
	var original_keys: Dictionary = main.bindings.keys.duplicate()
	main.bindings.keys = {KEY_K: KEY_N, KEY_N: KEY_K}
	check("control names follow reassigned keys", h.key_name(KEY_K) == "N" and main.bindings.action(KEY_N) == KEY_K)
	main.bindings.keys = original_keys
	var cave: Cave = Island.cave
	if cave:
		var below := cave.landing(1, cave.first, -1.0)
		var way_down := chart.route(p, below)
		var way_up := chart.route(below, p)
		check("directions to a companion use the local entrance", way_down.at.is_finite() and cave.level(way_down.at) == 0 and "entrance" in way_down.via)
		check("directions to the surface use the local exit", way_up.at.is_finite() and cave.level(way_up.at) == 1 and "Exit" in way_up.via)
	for key: String in ["axe", "torch", "berries", "stick", "stone", "fibre", "bark_map", "wood", "spear"]:
		main.gained(a, key, 1 if Items.one_only(key) else 3)
	main.mod.craft.note_seen(a)
	main.mod.craft.facts(a, "axe")
	main.mod.craft.of(a).facts["axe"] = {"wear": 0.68, "kg": 1.6}
	a.hold = "axe"
	a.traits.offhand = "torch"
	a.hp = 62.0
	a.body.water = 36.0
	for k: String in ["tree", "bush", "tuft", "herb_hemlock"]:
		story.gathered(a, {"kind": k, "pos": p})
	for k: String in ["fernback", "duskrunner", "bellower"]:
		var b := Actor.new()
		b.kind = k
		b.position = p + Vector2(18, -90)
		b.moving = true
		story.discover(a, "beast:" + k, Species.of(k).name)
		story._observe(a, b)
		b.position += Vector2(540, -45)
		b.moving = false
		story._observe(a, b)
		b.free()
	main.ask("story_write", ["I found a stand of tall ferns just above the spring.", false])
	main.ask("story_write", ["Watch the water here. Tracks beside the reeds.", true])
	main.ask("story_write", ["   ", true])
	main.ask("story_write", [{"title": "invalid"}, 1])
	check("private notes stay out of public world data", story.local_notes().size() == 1 and not story.save_world().has("notebook") and story.shared.size() == 1)
	var other := Actor.new()
	other.id = 7777
	other.title = a.title
	other.character_id = "other-character"
	story.asked(other, "story_erase", story.shared[0].id)
	story.note(other, "gathered", 52)
	check("identical names keep separate journals", story.shared.size() == 1 and story.totals(a).get("gathered", 0) != story.totals(other).gathered and story.save_player(other).is_empty())
	a.title = "Clare"
	check("rename preserves journal ownership", story.local_notes().size() == 1 and story.local_notes()[0].owner == story.owner_of(a))
	a.title = other.title
	other.free()
	main.ask("story_focus", "water")
	check("choosing an expedition goal", story.directions.get(story.owner_of(a)) == "water")
	check("new observations reflect movement", story.trails.fernback.size() >= 2)
	for x in range(-2, 3):
		for y in range(-1, 2): Atlas.look_at(chart.mine, p + Vector2(x, y) * 460)
	main.ask("map_mark", [p + Vector2(430, 260), 0, "Cedar camp"])
	main.ask("map_mark", [p - Vector2(320, 280), 1, "Tracks"])
	main.ask("map_mark", [p + Vector2.INF, 0, "Bad"])
	check("named marks pack", Atlas.unpack(Atlas.pack(chart.mine)).marks == chart.mine.marks and chart.mine.marks.size() == 2)
	h.game.struck(p + Vector2(70, -25))
	await gallery("hands")
	check("equipment shows wear", h.game.slots[3].wear > 0.30 and h.game.slots[3].wear < 0.34, h.game.slots[3].wear)
	story.ate(a, "waterskin_clean")
	check("drinking is not a meal", story.totals(a).get("meals", 0) == 0)
	h.press(KEY_F1)
	await gallery("controls")
	fits("controls")
	h.press(KEY_ESCAPE)
	h.press(KEY_F2)
	await wait(0.35)
	check("immersion clears the chrome", not h.game.dial.visible and not h.game.bar.visible and not h.game.guide.visible)
	h.press(KEY_F2)
	h.press(KEY_J)
	for i in 6:
		h.inside.tabs.current_tab = i
		await gallery("journal_%d" % i)
		fits("section %d" % i)
		if i == 4:
			h.inside.draft.grab_focus()
			check("notes keep editing separate from shortcuts", h.typing() and h.editing())
			h.inside.draft.text = "A few words"
			story.done["year"] = [main.days, a.title]
			story.told("story_end", "year")
			check("new milestones respect the open notebook", not h.milestone() and h.inside.draft.has_focus() and h.inside.draft.text == "A few words")
			h.inside.draft.release_focus()
	for link: String in ["View species", "Hear calls"]:
		h.inside.tabs.current_tab = 1
		var specimen: String = h.inside.index
		for button: Button in h.inside.find_children("*", "Button", true, false):
			if button.text == link:
				button.pressed.emit()
				break
		if link == "View species":
			check("animal entry opens the right species", h.open == "guide" and h.inside.chosen == specimen)
		else:
			check("animal entry opens the right calls", h.open == "calls" and h.inside.species == specimen)
		await wait(0.12)
		if h.open != "journal": h.press(KEY_J)
	h.press(KEY_M)
	await wait(0.95)
	await gallery("map")
	fits("map")
	chart.show_place(p + Vector2(430, 260), "Cedar camp")
	check("selected route", chart.focused == p + Vector2(430, 260))
	h.set_ui_scale(1.5)
	await gallery("scaled_map")
	fits("large scale map")
	h.press(KEY_J)
	await gallery("scaled_book")
	fits("large scale journal")
	h.close_screen()
	h.set_ui_scale(1.0)
	var old: Dictionary = story.save_world()
	var mine: Array = story.save_player(a)
	story.clear()
	story.load_world(old)
	story.load_player(a, mine)
	check("chosen goal persists", story.directions.get(story.owner_of(a)) == "water")
	check("expedition and field notes survive reload", story.local_notes().size() == 1 and story.events.size() > 1 and story.shared.size() == 1 and story.trails.has("fernback"))
	main.ask("story_erase", story.local_notes()[0].id)
	check("erase does not remove other entries", story.local_notes().is_empty() and story.shared.size() == 1)
	main.stop()
	print("[%s] failures: %d" % [part, fails])
	get_tree().quit()
