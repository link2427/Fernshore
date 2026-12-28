extends "res://tests/bot.gd"
# parts: guide

func _find(g: UIFieldGuide, query: String) -> void:
	g.search.text = query
	g.search.text_changed.emit(query)
	await wait(0.22)

## Windowed, e.g. --bot=field_guide:inspect --species=Triceratops --species=Ankylosaurus
func inspect() -> void:
	var hud: Hud = main.hud
	hud.menu.open("guide")
	await wait(0.25)
	var g: UIFieldGuide = hud.menu.find_children("*", "UIFieldGuide", true, false)[0]
	var pose := 0
	var yaw := INF
	var pitch := INF
	for a in OS.get_cmdline_user_args():
		if a == "--compare": g.compare.pressed.emit()
		if a.begins_with("--pose="): pose = a.trim_prefix("--pose=").to_int()
		if a.begins_with("--yaw="): yaw = deg_to_rad(a.trim_prefix("--yaw=").to_float())
		if a.begins_with("--pitch="): pitch = deg_to_rad(a.trim_prefix("--pitch=").to_float())
		if not a.begins_with("--species="): continue
		var query: String = a.trim_prefix("--species=").replace("_", " ")
		await _find(g, query)
		check("found " + query, g.list.item_count > 0)
		if g.list.item_count == 0: continue
		await _find(g, "")      # keep the selected species in the full list
		if yaw != INF: g.heading = yaw
		if pitch != INF: g.pitch = pitch
		g.motion.select(pose)
		g.motion.item_selected.emit(pose)
		await wait(0.9 if pose > 0 else 0.26)
		if DisplayServer.get_name() != "headless": await shot("guide_" + query.replace(" ", "_").validate_filename())
	get_tree().quit()

func guide() -> void:
	await wait(0.35)
	var hud: Hud = main.hud
	var open := button("Field guide", hud.menu)
	check("guide on the main menu", open != null)
	await click(open.get_global_rect().get_center())
	var g: UIFieldGuide = hud.menu.find_children("*", "UIFieldGuide", true, false)[0]
	check("every species can be inspected", g.list.item_count == Species.ids.size())
	check("menu fits", Rect2(Vector2.ZERO, hud.menu.size).encloses(hud.menu.panel.get_rect()), hud.menu.panel.get_rect())
	check("live 3D figure", g.animal.figure.body.mesh != null and g.pixels > 0.0, g.pixels)
	if DisplayServer.get_name() != "headless": await shot("guide")
	await _find(g, "T. rex")
	check("abbreviated name", g.list.item_count > 0 and g.chosen == "old_king")
	await _find(g, "nothing of this name")
	check("no stale result", g.blank.visible and g.list.item_count == 0 and not g.page.visible)
	await _find(g, "  TRICERATOPS HORRIDUS ")
	check("search by name", g.list.item_count == 1 and g.chosen == "mirehorn", g.title.text)
	check("fossil details", "Maastrichtian" in g.age.text and "Canada" in g.finds.text and g.record.text != "", g.finds.text)
	check("size estimate identified", g.source.text == "Estimated length" and g.source.tooltip_text != "")
	var before := g.heading
	g._turn(1)
	g._zoom(1.25)
	g.motion.select(2)
	g.motion.item_selected.emit(2)
	await wait(0.4)
	check("turn, zoom and run", g.heading != before and g.zoom > 1.0 and g.animal.run > 0.5)
	await click(g.compare.get_global_rect().get_center())
	check("compare survivor and animal at the same scale", g.survivor and g.survivor.scale == g.animal.scale)
	if DisplayServer.get_name() != "headless": await shot("guide_compare")
	await click(g.compare.get_global_rect().get_center())
	check("remove survivor", g.survivor == null)
	await _find(g, "")
	for i in g.diet.item_count:
		if g.diet.get_item_text(i) == "Herbivore": g.diet.select(i)
	g._filter()
	check("diet filter", g.list.item_count > 0 and g.list.item_count < Species.ids.size() and Species.of(g.chosen).diet == "herbivore")
	g.diet.select(0)
	for i in g.group.item_count:
		if g.group.get_item_text(i) == "Bird": g.group.select(i)
	g._filter()
	await _find(g, "Ichthyornis dispar")
	check("bird filter", g.list.item_count == 1 and g.flying and g.chosen == "skyrake")
	if DisplayServer.get_name() != "headless": await shot("guide_bird")
	hud.menu.open("home")
	main.host_game("Scout", 8675)
	calm()
	main.clock = 0.86
	main.mod.story.discover(main.me, "beast:thornwall", Species.of("thornwall").name)
	for room: Vector2 in [Vector2(853, 480), Vector2(960, 540), Vector2(1280, 720), Vector2(2400, 1000)]:
		hud.game.size = room
		hud.press(KEY_G)
		await wait(0.25)
		g = hud.inside
		check("G opens the guide", hud.open == "guide" and g.stage.size.y > 95.0, g.stage.size)
		check("fits at %s" % room, Rect2(Vector2.ZERO, room).encloses(hud.frame.get_rect()), hud.frame.get_rect())
		if DisplayServer.get_name() != "headless" and room.x == 853.0: await shot("guide_small")
		if room.x == 1280.0:
			await click(g.seen.get_global_rect().get_center())
			await _find(g, "Ankylosaurus magniventris")
			check("island discoveries carry over from the journal", g.seen.button_pressed and g.list.item_count == 1 and g.chosen == "thornwall")
			if DisplayServer.get_name() != "headless":
				check("guide keeps studio lighting at night", main.mod.sunlight.gold.y == 0.0 and main.me.figure.paint.get_shader_parameter("in_world") and not g.animal.figure.paint.get_shader_parameter("in_world") and not g.animal.look.get_shader_parameter("in_world"))
				await shot("guide_night")
		hud.press(KEY_ESCAPE)
	check("escape closes the guide", hud.open == "")
	get_tree().quit()
