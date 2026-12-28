extends "res://tests/making.gd"
# parts: components, storage, sizes
## Run with --bot=workshop:components or workshop:storage, or workshop:photos for screen captures.

func components() -> void:
	await start()
	var c: Craft = main.mod.craft
	var a: Actor = main.me
	var f := c.of(a)
	main.hud.toggle_screen("craft")
	await wait(0.2)
	var first := c.craft_screen.ideas()
	check("three starter recipes visible before discovering ingredients", first.size() == 3 and "axe" in first and "campfire" in first and "torch" in first, first)
	c.craft_screen.find.text_changed.emit("shield")
	check("search goes beyond the starter recipes", "shield" in c.craft_screen.ideas())
	c.craft_screen.find.text_changed.emit("")
	give({"stick": 8, "stone": 4, "bamboo": 6, "fibre": 6, "bark": 1, "beeswax": 1, "obsidian": 1, "iron_blade": 2, "clay": 12})
	var design := {"#shaft": "bamboo", "#blade": "obsidian", "#binding": "fibre", "#grip": "bark", "#finish": "beeswax"}
	await ask("craft_design", ["spear", design])
	await ask("craft_pin", ["spear", design])
	check("saved design and tracked requirements", c.pinned() == "spear" and f.designs.spear == design and c.tracking().contains("Ready"), c.tracking())
	var before := a.bag.duplicate()
	await ask("make", ["spear", {"#shaft": "bamboo", "#grip": "stone"}])
	await ask("make", ["spear", {"#blade": "flint"}])
	check("no invalid materials or automatic substitutions", a.bag == before, a.bag)
	c.craft_screen.focus_recipe("spear")
	await wait(0.1)
	var make := button("Make", c.craft_screen.side)
	check("saved design loaded in workbench", make != null and not make.disabled and c.craft_screen.choice == design)
	if make: make.pressed.emit()
	await wait(0.2)
	var old := c.facts(a, "spear")
	var dense := design.duplicate()
	dense["#shaft"] = "hardwood"
	var heavy := c.work_out(dense, Craft.Workshop.requirements("spear", dense), a, "spear")
	check("hardwood shafts trade pack weight for power and tool life", Items.has_tag("hardwood", "shaft") and heavy.kg > old.kg + 3.0 and heavy.dmg > old.dmg and heavy.last > old.last, heavy)
	check("seasoning is a timed woodworking process", Craft.Workshop.process("hardwood") == "Woodworking" and Items.RULES.hardwood.at == "workbench" and Items.RULES.hardwood.time > 0.0 and Items.RULES.hardwood.makes == 2)
	check("every component consumed", old.get("parts", {}) == design and have("obsidian") == 0 and have("bark") == 0 and have("beeswax") == 0 and have("bamboo") == 4)
	check("actual mass included", is_equal_approx(c.load_of(a), Craft.weigh(a.bag) - Items.weight("spear") + old.get("kg", 0.0)), c.load_of(a))
	c.worn_by_use(a, "spear", 4.0)
	var worn := c.wear_of("spear")
	await ask("craft_swap", ["spear", "#blade", "iron_blade"])
	var newer := c.facts(a, "spear")
	check("head swapped, recovered and condition retained", newer.last > old.last and newer.kg > old.kg and have("obsidian") == 1 and have("iron_blade") == 1 and is_equal_approx(worn, c.wear_of("spear")), newer)
	await ask("craft_swap", ["spear", "#unknown", "iron_blade"])
	await ask("craft_swap", ["spear", "#shaft", "stone"])
	check("unfitted parts rejected", c.facts(a, "spear") == newer and have("iron_blade") == 1)
	await ask("craft_salvage", "spear")
	await ask("craft_salvage", "spear")
	check("salvage once, no return of adhesives or cord", have("spear") == 0 and have("bamboo") == 6 and have("fibre") == 4 and have("iron_blade") == 2 and have("beeswax") == 0)
	await ask("make", ["axe", {"#blade": "iron_blade"}])
	c.worn_by_use(a, "axe", 999.0)
	check("broken gear yields recoverable parts", have("axe") == 0 and have("iron_blade") == 2)
	await ask("craft_batch", ["raw_pot", {}, 50])
	check("first pot discovers process", have("raw_pot") == 1 and f.processes.has("Pottery"))
	await ask("craft_batch", ["raw_pot", {}, 50])
	check("known process batches use real inventory", have("raw_pot") == 4 and have("clay") == 0)
	var profile: Dictionary = c.save_player(a)
	profile.facts.knife = {"of": ["stone", "sinew"], "wear": 0.2, "kg": 0.85, "dmg": 1.0, "last": 1.0}
	give({"knife": 1})
	c.load_player(a, profile)
	check("saved knowledge, pin and exact design", c.of(a).designs.spear == design and c.pinned() == "spear" and c.of(a).processes.has("Pottery"))
	check("older tools recover complete part lists", c.facts(a, "knife").get("parts") == {"#blade": "stone", "#binding": "sinew"})
	main.hud.close_screen()
	done("components")

func storage() -> void:
	await start()
	var c: Craft = main.mod.craft
	var a: Actor = main.me
	await stand(meadow())
	give({"stick": 12, "stone": 6, "fibre": 5, "belt": 1, "back_basket": 1, "shield": 1, "driftwood": 1, "clay_pot": 1, "mushroom": 2})
	await ask("craft_stow", ["pockets", "belt", "stick", 2])
	check("no belt without equipment", not c.storage(a).has("belt"))
	await ask("craft_wear", "belt")
	await ask("craft_wear", "back_basket")
	await ask("craft_stow", ["pockets", "belt", "stick", 2])
	await ask("craft_stow", ["pockets", "back", "stick", 3])
	await ask("craft_star", "stick")
	var bins := c.storage(a)
	check("split stacks preserve total", bins.belt.stick == 2 and bins.back.stick == 3 and bins.pockets.stick == 7 and have("stick") == 12)
	main.hud.toggle_screen("bag")
	await wait(0.2)
	var visible := 0
	var from_belt := {}
	var into_pack: UISlot
	for node: Node in c.bag_screen.left.find_children("*", "Button", true, false):
		if node is UISlot and node.item == "stick" and node.drag.is_valid():
			visible += 1
			var data: Dictionary = node.drag.call()
			if data.bin == "belt": from_belt = data
			if data.bin == "back": into_pack = node
	check("each storage location exposes its own draggable stack", visible == 3, visible)
	if into_pack and not from_belt.is_empty() and into_pack.may_drop.call(from_belt):
		into_pack.drop.call(from_belt)
		await wait(0.15)
	check("an actual drag moves just the chosen stack", c.storage(a).back.stick == 5 and have("stick") == 12)
	await ask("craft_stow", ["back", "belt", "stick", 2])
	await ask("craft_off", "belt")
	check("unequipping redistributes belongings and keeps favourites", c.storage(a).pockets.stick == 9 and c.of(a).stars.stick)
	await ask("hands_left", "shield")
	check("offhand shield", a.traits.get("offhand", "") == "shield")
	var chest := put("chest", a.position + Vector2(38, 0))
	if not chest.is_empty():
		await ask("craft_put", [chest.id, "stick", 2, "back"])
		check("deposit honours source stack", c.storage(a).back.stick == 1)
		await ask("craft_take", [chest.id, "stick", 2, "back"])
		check("withdrawal honours target pack", c.storage(a).back.stick == 3)
		give({"berries": 8})
		await ask("craft_put", [chest.id, "berries", 4])
		c.bag_screen._store(chest.id)
		await wait(0.1)
		await ask("craft_empty", chest.id)
		check("bulk take leaves no duplicates", have("berries") == 8 and chest.data.bag.is_empty())
	main.hud.close_screen()
	await stand(a.position + Vector2(-130, 0))
	give({"stick": 5, "stone": 3})
	await ask("make", "campfire")
	var fire: Dictionary = main.mod.food.fire_for(a)
	check("fire placed", not fire.is_empty())
	if not fire.is_empty():
		give({"raw_meat": 1, "spear": 1, "waterskin": 1, "river_fish": 1})
		main.hold("spear")
		check("cooking has priority over empty skins and spear fishing", main.mod.food.reach(a).get("do", "") == "food_cook")
		await ask("use")
		check("fire opens without spending meat", main.hud.open == "cook" and have("raw_meat") == 1)
		if main.hud.open == "cook":
			main.mod.food.screen._load("fire", {"raw_meat": 1})
			main.mod.food.screen._cook()
			await wait(0.2)
			check("meat is recorded in the same cookbook", c.of(a).book.has("cooked_meat") and have("raw_meat") == 0)
			main.hud.close_screen()
		await ask("food_fuel", [fire.id, "mushroom"])
		var fuels := MakingPanel.fuel_choices(main, fire.id, fire.fuel, Items.FIRE_MAX, true)
		for fuel: Array in fuels:
			if fuel[2] == "driftwood":
				check("driftwood preview matches the catalogue", "+70s" in fuel[0])
				fuel[1].call()
		await wait(0.15)
		check("only real fuel burns", have("mushroom") == 2 and have("driftwood") == 0 and main.fires[fire.id].fuel > fire.fuel + 60.0)
		main.hud.press(KEY_U)
		await wait(0.2)
		check("fire screen by key", main.hud.open == "cook")
		main.mod.food.screen._load("fire", {"mushroom": 1})
		main.mod.food.screen._cook()
		await wait(0.15)
		check("cooked from recipe", have("roast_mushroom") > 0 and c.of(a).book.has("roast_mushroom"))
		main.hud.close_screen()
	done("storage")

func sizes() -> void:
	await start()
	await stand(meadow())
	give({"stick": 20, "wood": 12, "stone": 14, "fibre": 10, "berries": 6, "leather_strip": 4, "back_basket": 1, "resin": 2, "sinew": 2, "cloth": 2, "hardwood": 2, "flint": 2, "copper_blade": 2, "reed": 5, "iron_blade": 2})
	var box := put("chest", main.me.position + Vector2(38, 0))
	check("storage nearby", not box.is_empty())
	if not box.is_empty(): await ask("craft_put", [box.id, "berries", 2])
	var hud: Hud = main.hud
	var old: float = hud.ui_scale
	for scale: float in [0.75, 1.0, 1.25, 1.5]:
		hud.set_ui_scale(scale)
		# Headless uses a square placeholder viewport. Match the 16:9 game canvas.
		if DisplayServer.get_name() == "headless": hud.game.size = Vector2(1280, 720) / scale
		for screen: String in ["bag", "craft", "cook"]:
			if screen == "bag" and not box.is_empty(): main.mod.craft.opened = box.id
			hud.toggle_screen(screen)
			if screen == "craft": main.mod.craft.craft_screen.focus_recipe("axe")
			await wait(0.2)
			var area := Rect2(Vector2.ZERO, hud.game.size).grow(2.0)
			var window := hud.frame.get_global_rect()
			check("%s frame fits at %d%%" % [screen, scale * 100], area.encloses(window), [area, window])
			check("no side-to-side scrolling", not hud.scroller.get_h_scroll_bar().visible)
			if screen == "craft":
				var make := button("Make", main.mod.craft.craft_screen.side)
				check("Make stays inside workshop", make != null and window.encloses(make.get_global_rect()))
			hud.close_screen()
			await wait(0.05)
	hud.set_ui_scale(old)
	done("sizes")

func photos() -> void:
	await start()
	await stand(meadow())
	give({"stick": 12, "wood": 3, "stone": 5, "fibre": 9, "flint": 2, "iron_blade": 1, "bamboo": 3, "bark": 2, "leather_strip": 2, "beeswax": 1, "sinew": 2, "back_basket": 1, "belt": 1, "shield": 1, "hide_tunic": 1, "leather_boots": 1, "fur_hat": 1, "clay_pot": 1, "mushroom": 2, "tuber": 2, "raw_meat": 1, "berries": 9, "grain": 1, "egg": 3})
	for item: String in ["back_basket", "belt", "hide_tunic", "leather_boots", "fur_hat"]: main.ask("craft_wear", item)
	main.ask("make", "campfire")
	main.ask("make", ["spear", {"#blade": "flint", "#grip": "bark"}])
	main.ask("hands_left", "shield")
	main.ask("craft_stow", ["pockets", "back", "berries", 7])
	main.ask("craft_stow", ["pockets", "belt", "flint", 1])
	main.ask("craft_star", "spear")
	await wait(0.5)
	for mode: String in ["bag", "craft", "processes", "cook"]:
		if mode == "processes": main.hud.inside.current_tab = 2
		else: main.hud.toggle_screen(mode)
		match mode:
			"bag": main.mod.craft.bag_screen._select("spear", "pockets")
			"craft": main.mod.craft.craft_screen.focus_recipe("spear")
			"cook": main.mod.food.screen._load("pot", {"raw_meat": 1, "tuber": 1})
		await wait(0.7)
		await shot("workshop_" + mode)
	main.hud.close_screen()
	done("photos")
