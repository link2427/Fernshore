extends "res://tests/making.gd"
# parts: settlement

func settlement() -> void:
	await start()
	var hint: String = main.mod.build.locked(main.me, "leanto")
	check("first shelter suggests materials the player can gather", hint.contains("stick") and hint.contains("wood"), hint)
	wise()
	var build_mod: Build = main.mod.build
	var objects: Objects = main.mod.objects
	var farm_mod: Farm = main.mod.farm
	var a: Actor = main.me
	var m := meadow()
	await stand(m)
	check("large catalogue", Buildings.KINDS.size() >= 80, Buildings.KINDS.size())
	for kind: String in Buildings.KINDS:
		var b: Dictionary = Buildings.KINDS[kind]
		if b.has("parts"):
			for turn in 4:
				var slots := {}
				for p: Array in build_mod._parts(kind, build_mod.snap(kind, m, turn), turn):
					var k: Dictionary = Buildings.KINDS[p[0]]
					var key := [p[2], p[3], k.get("slot", k.get("snap", ""))]
					if slots.has(key): check("duplicate plan slots", false, [kind, p, slots[key]])
					slots[key] = p
					if k.has("snap"): check_if(build_mod.snap(p[0], p[2], p[1]) == p[2], "aligned", [kind, p])
			continue
		for k: String in b.need:
			check_if(not Items.with_tag(k.substr(1)).is_empty() if k.begins_with("#") else Items.DATA.has(k), "material exists", [kind, k])
	check("cannot suspend a loft", not build_mod.fits(a, "loft", m, 0))
	var stairs := put("stairs", m)
	if stairs.is_empty():
		check("stairs placed", false)
		await done("settlement")
		return
	var second := m + Vector2(52, 0)
	var loft := put("loft", second)
	check("can extend from landing", not loft.is_empty())
	check("cannot bridge air", not build_mod.fits(a, "loft", m + Vector2(156, 0), 0))
	build_mod._use(a, stairs)
	build_mod._walk_stairs(0.55)
	check("ascending between floors", build_mod.stepping(a) and build_mod.feet(a) > 0.2 and build_mod.feet(a) < 2.4 and not build_mod.can_move(a))
	build_mod._walk_stairs(0.60)
	check("upstairs", build_mod.storey(a) == 1 and build_mod.feet(a) > 2.3 and build_mod.passable(a, second) == 1)
	check("upper edge abuts air", build_mod.passable(a, m + Vector2(0, 40)) == -1)
	check("cannot dig upstairs", not build_mod.fits(a, "plot", second, 0))
	a.position = second
	a.goal = second
	var bed := put("bed", second)
	check("bed labels the respawn action", build_mod._say(a, bed) == "Set home")
	build_mod._use(a, bed)
	check("home set at the bed", a.camp == second and build_mod._say(a, bed) == "")
	var camp: Variant = build_mod.save_player(a)
	a.traits.erase("home_bed")
	build_mod.load_player(a, camp)
	build_mod.died(a)
	build_mod.revived(a)
	check("restored home above ground", build_mod.storey(a) == 1)
	build_mod.take_down(bed, 0.5)
	var shelf := put("shelf", second)
	check("furnish the loft", not shelf.is_empty() and shelf.data.level == 1)
	if not shelf.is_empty(): shelf.data.bag = {"stick": 5}
	var saved: Variant = build_mod.save_player(a)
	a.traits.erase("storey")
	build_mod.load_player(a, saved)
	check("saved storey", build_mod.storey(a) == 1)
	check("preview reports both pieces at risk", build_mod.collapse_after(stairs).size() == 2)
	build_mod.damage(stairs, 1000.0)
	check("unsupported loft falls", objects.of("loft").is_empty() and objects.of("shelf").is_empty() and not build_mod.storey(a))
	check("contents survive", objects.of("pile").any(func(o: Dictionary) -> bool: return o.data.bag.get("stick", 0) == 5))
	a.position = m
	a.goal = m
	a.bag.clear()
	give({"wood": 2})
	main.ask("build_put", ["chest", m, 3, {"#binding": "fibre"}])
	var chest: Dictionary = objects.of("chest")[0]
	main.ask("build_deliver", chest.id)
	check("deposit stays with drawing", chest.data.left.wood == 4 and chest.data.crew.get("Hosty", 0) == 2)
	var helper: Actor = main.add_player(310, "Finch")
	helper.position = m + Vector2(440, 0)
	helper.bag = {"wood": 4, "rope": 2}
	build_mod.deliver(helper, chest.id)
	check("cannot contribute remotely", helper.bag.wood == 4)
	helper.position = m
	build_mod.deliver(helper, chest.id)
	check("respects material choices", not chest.data.done and helper.bag.rope == 2)
	helper.bag.fibre = 2
	build_mod.deliver(helper, chest.id)
	check("shared completion", chest.data.done and chest.data.crew.get("Finch", 0) == 6 and chest.data.t == 3)
	main.drop_actor(helper.id)
	build_mod.take_down(chest, 0.7)
	var hearth := put("firepit", second)
	give({"driftwood": 1, "wood": 1, "berries": 1})
	main.ask("build_fuel", [hearth.id, "berries"])
	check("only burn actual fuel", not build_mod.burning(hearth) and have("berries") > 0)
	var wood := have("wood")
	main.ask("build_fuel", [hearth.id, "driftwood"])
	check("chosen fuel burns for its advertised duration", have("driftwood") == 0 and have("wood") == wood and is_equal_approx(hearth.data.burn - build_mod.now(), 70.0))
	build_mod.take_down(hearth, 0.5)
	var mill := put("grain_mill", second)
	give({"grain": 2})
	build_mod._use(a, mill)
	main.clock += 0.02
	build_mod._work(mill)
	check("mill makes flour", mill.data.get("out", {}).get("flour", 0) == 3)
	build_mod.take_down(mill, 0.5)
	var tank := put("rain_barrel", m - Vector2(52, 0))
	var channel := put("channel", m)
	var field := put("planter", second)
	tank.data.reserve = 2.0
	field.data.merge({"crop": "grain", "grow": 0.0, "water": 0.0}, true)
	main.mod.sky.rain = 0.0
	farm_mod.irrigate(0.1)
	farm_mod.grow(field, 0.1)
	check("tank irrigates raised bed", field.data.water > 0.3 and tank.data.reserve < 2.0 and channel.data.wet)
	build_mod.take_down(channel, 0.6)
	farm_mod.irrigate(0.1)
	var before: float = field.data.water
	farm_mod.grow(field, 0.1)
	check("broken channel cuts flow", field.data.water < before)
	build_mod.take_down(tank, 0.6)
	build_mod.take_down(field, 0.6)
	give({"digging_stick": 1, "straw": 2})
	var drained := put("drain", m)
	farm_mod.irrigate(0.1)
	check("drain protects adjacent land", farm_mod._drained(build_mod.square(second)))
	build_mod.take_down(drained, 0.6)
	var rack := put("hayrack", m)
	var calf: Actor = main.add_actor(-750, "fernback", m + Vector2(30, 0))
	calf.mind = main.animals.fresh_mind(99.0)
	calf.mind.tame = {"owner": a.title, "trust": 0.6}
	calf.mind.full = 0.0
	main.animals._count_all()
	build_mod._use(a, rack)
	farm_mod.irrigate(0.1)
	check("stocked rack feeds tame animal", calf.mind.full > 40.0 and rack.data.servings == 0)
	main.drop_actor(calf.id)
	build_mod.take_down(rack, 0.5)
	var seat := put("chair", m)
	var table := put("table", second)
	a.wind = 12.0
	build_mod._use(a, seat)
	check("seated at a table restores breath", a.wind > 80.0 and a.traits.get("rested", 0.0) > build_mod.now() + 170.0)
	build_mod.take_down(table, 0.5)
	build_mod.take_down(seat, 0.5)
	var anchor := build_mod.snap("lodge", m, 0)
	for offset: Vector2 in [Vector2.ZERO, Vector2(0, 40), Vector2(-52, 0), Vector2(-52, 40)]:
		if build_mod.fits(a, "lodge", anchor + offset, 0):
			anchor += offset
			break
	check("valid lodge site", build_mod.fits(a, "lodge", anchor, 0), build_mod.problem(a, "lodge", anchor, 0))
	check("can plan lodge", build_mod.can_build(a, "lodge") and main.can_act(a), build_mod.locked(a, "lodge"))
	for bad_style: Variant in [-1, 5, "oak", 2.5, null]:
		main.ask("build_put", ["lodge", anchor, 0, {}, bad_style])
	check("reject unknown finish", build_mod.projects(a).is_empty())
	build_mod.pick("lodge", {}, 2)
	build_mod._ghost_step()
	check("finish visible on all preview pieces", not build_mod.preview().is_empty() and build_mod.preview().all(func(g: Dictionary) -> bool: return g.data.style == 2))
	build_mod.stop_placing()
	main.ask("build_put", ["lodge", anchor, 0, {}, 2])
	var sites := build_mod.projects(a)
	check("entire lodge placed", sites.size() == 1 and sites.values()[0].pieces.size() == Buildings.pieces("lodge").size())
	check("finish shared by every plan piece", sites.size() == 1 and sites.values()[0].pieces.all(func(o: Dictionary) -> bool: return o.data.style == 2))
	var world: Variant = objects.save_world()
	check("saved finish", world[1].any(func(row: Array) -> bool: return row[1] == "stairs" and row[3].get("style", 0) == 2))
	main.hud.toggle_screen("build")
	for g: String in Buildings.GROUPS + ["Projects"]:
		build_mod.screen._change_group(g)
		await wait(0.02)
	check("catalogue and projects open", main.hud.open == "build" and build_mod.screen.rows.get_child_count() > 0)
	main.hud.close_screen()
	if not sites.is_empty():
		var id: int = sites.keys()[0]
		give({"stick": 100, "wood": 260, "fibre": 160, "big_leaf": 70})
		for i in 24:
			if build_mod.projects(a).is_empty(): break
			build_mod.deliver(a, id)
		check("lodge built in stages", build_mod.projects(a).is_empty() and objects.of("stairs")[0].data.done and objects.of("roof").all(func(o: Dictionary) -> bool: return o.data.done))
		var landing: Dictionary = objects.of("stairs")[0]
		a.position = landing.pos
		a.goal = landing.pos
		build_mod._see_inside(0.5)
		check("cutaway clears both storeys", build_mod.cutaway(objects.of("loft")[0]) and build_mod.cutaway(objects.of("roof")[0]))
		build_mod._use(a, landing)
		build_mod._walk_stairs(1.20)
		check("upper storey has a dry roof", build_mod.shelter(a.position, 1).roof > 0.95)
		build_mod._use(a, landing)
		build_mod._walk_stairs(1.20)
		check("stairs bring you back down", not build_mod.storey(a) and not build_mod.stepping(a))
	await done("settlement")

func check_if(ok: bool, label: String, data: Variant) -> void:
	if not ok: check(label, false, data)

# Graphics smoke. Run with a display to exercise game input and model renders.
func catalogue() -> void:
	await start()
	wise()
	give({"wood": 4, "fibre": 2})
	var m := meadow()
	await stand(m)
	await wait(0.4)
	var build_mod: Build = main.mod.build
	var book: BuildScreen = build_mod.screen
	_key(KEY_V)
	await wait(0.38)
	check("V opens build", main.hud.open == "build")
	if main.hud.open != "build":
		await done("catalogue")
		return
	var row: UIRow
	for entry: UIRow in book.rows.get_children():
		if entry.title.text == "Wattle wall": row = entry
	if not row:
		check("wall in catalogue", false)
		await done("catalogue")
		return
	_click(row.get_global_rect().get_center() * main.hud.scale)
	await wait(0.25)
	check("select a wall", book.picked == "wall", book.picked)
	var colors: Array = book.side.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button is UISwatch)
	if colors.size() >= 3:
		_click(colors[2].get_global_rect().get_center() * main.hud.scale)
		await wait(0.25)
	check("choose pine finish", book.finish == 2, book.finish)
	await shot("settlement_catalogue")
	if book.view.stage:
		var picture: Image = book.view.stage.get_texture().get_image()
		check("3D studio has content", picture.get_used_rect().get_area() > 1000, picture.get_used_rect())
		var before: float = book.view.yaw
		var at: Vector2 = book.view.get_global_rect().get_center() * main.hud.scale
		_mouse(at, true)
		_move(at + Vector2(42, 0), Vector2(42, 0))
		_mouse(at + Vector2(42, 0), false)
		await wait(0.2)
		check("drag to rotate", before != book.view.yaw)
	_click(book.actions.get_child(-1).get_global_rect().get_center() * main.hud.scale)
	await wait(0.2)
	check("start placement", build_mod.placing == "wall", build_mod.placing)
	_key(KEY_R)
	var aim: Vector2 = main.screen_point(m + Vector2(75, 0))
	_move(aim)
	await wait(0.2)
	await shot("settlement_placement")
	check("rotate ghost", build_mod.turn == 1 and not build_mod.preview().is_empty(), [build_mod.turn, build_mod.preview()])
	_click(aim)
	await wait(0.2)
	_key(KEY_ESCAPE)
	var walls: Array = main.mod.objects.of("wall")
	check("place rotated coloured wall", walls.size() == 1 and walls[0].data.style == 2 and walls[0].data.t == 1, walls.size())
	if walls.size() == 1:
		_key(KEY_V)
		await wait(0.25)
		_click(book.groups.get_child(0).get_global_rect().get_center() * main.hud.scale)
		await wait(0.25)
		await shot("settlement_delivery")
		check("project selected", book.group == "Projects")
		if book.group == "Projects" and book.actions.get_child_count() >= 2:
			_click(book.actions.get_child(1).get_global_rect().get_center() * main.hud.scale)
			await wait(0.32)
			check("materials delivered", walls[0].data.done)
	await done("catalogue")

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = main.bindings.physical(code)
	event.pressed = true
	get_viewport().push_input(event, true)

func _move(at: Vector2, delta := Vector2.ZERO) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.relative = delta
	get_viewport().push_input(motion, true)

func _mouse(at: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.position = at
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = pressed
	get_viewport().push_input(button, true)

func _click(at: Vector2) -> void:
	_move(at)
	_mouse(at, true)
	_mouse(at, false)
