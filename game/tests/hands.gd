extends "res://tests/bot.gd"
# parts: handling, traversal, rig

func _start() -> Vector2:
	main.host_game("Hosty", 4242)
	calm()
	main.set_process(false)
	for i in 300:
		var p: Vector2 = main.island.start + Vector2.from_angle(i * 2.4) * 7.0 * i
		if not main.island.walkable(p): continue
		var clear := true
		for offset in range(-18, 155, 7):
			if not main.mod.hands._clear(main.me, p + Vector2.RIGHT * offset, 12.0):
				clear = false
				break
		if clear:
			main.me.position = p
			main.me.goal = p
			main.camera.position = p
			return p
	check("test patch is clear", false)
	return main.me.position

func _end() -> void:
	if main.playing:
		main.stop()
		Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	await until(func() -> bool: return main.scenery.loading.is_empty(), 3.0)
	get_tree().quit()

func _use(toss := false) -> void:
	main.me.busy = 0.0
	main.ask("hands_use", [Vector2.RIGHT * 142.0, toss])

func handling() -> void:
	await wait(0.2)
	var here := _start()
	var a: Actor = main.me
	var h: Module = main.mod.hands
	var stores: Objects = main.mod.objects
	var c: Craft = main.mod.craft
	a.bag = {"torch": 1, "axe": 1, "bow": 1, "shield": 1, "wood": 3, "berries": 1}
	main.hold("axe")
	main.ask("hands_cycle")
	check("free hand can hold a light", a.hold == "axe" and a.traits.get("offhand") == "torch")
	main.ask("hands_left", "basket")
	check("cannot equip missing gear", a.traits.get("offhand") == "torch")
	main.hold("bow")
	check("bow takes both hands", not a.traits.has("offhand") and a.hold == "bow")
	main.ask("hands_left", "shield")
	check("shield stows the bow", a.hold == "" and a.traits.get("offhand") == "shield")
	main.hold("axe")
	main.ask("hands_left", "torch")
	c.of(a).facts.torch = {"wear": 0.49}
	main.mod.caves.burnt[a.id] = {"torch": 76.0}
	_use()
	check("planting leaves a real torch", stores.of("planted_torch").size() == 1 and not a.traits.has("offhand") and have("torch") == 0)
	var torch: Dictionary = stores.of("planted_torch")[0]
	main.clock += 12.0 / main.DAY
	a.busy = 0.0
	check("torch has a pickup prompt", stores.reach(a).get("say") == "Take torch")
	stores.use(a, {"do": "object", "id": torch.id})
	check("torch stays worn after planting", c.facts(a, "torch").get("wear") == 0.49 and stores.of("planted_torch").is_empty() and have("torch") == 1)
	check("torch burns while planted", is_equal_approx(main.mod.caves.burnt[a.id].torch, 88.0))
	main.ask("hands_lift", "wood")
	check("visible cargo occupies both hands", a.traits.get("carry") == "wood" and not main.can_act(a) and a.hold == "" and have("wood") == 3)
	var saved: Variant = h.save_player(a)
	main.ask("hands_cycle")
	check("stow without losing goods", not a.traits.has("carry") and have("wood") == 3)
	h.load_player(a, saved)
	_use(true)
	var pile: Dictionary = stores.of("pile")[0]
	check("one piece leaves the bag", have("wood") == 2 and pile.data.bag == {"wood": 1} and not a.traits.has("carry"))
	check("a throw has height and range", h.launch_offset(pile).y > 0.9 and here.distance_to(pile.pos) > 60.0, pile.pos - here)
	h.step(1.0)
	check("the parcel lands", h.launch_offset(pile) == Vector3.ZERO)
	a.position = pile.pos - Vector2.RIGHT * 19.0
	_use(true)
	check("drag a dropped pile", a.traits.get("grip") == pile.id)
	var before: Vector2 = pile.pos
	a.position += Vector2.RIGHT * 10.0
	h.step(0.12)
	check("dragged pile follows the player", pile.pos.x > before.x)
	_use()
	_use()
	check("lift from ground", a.traits.get("carry") == "wood" and stores.of("pile").is_empty() and have("wood") == 3)
	var mate: Actor = main.add_player(37, "Friend")
	mate.position = a.position + Vector2.RIGHT * 28.0
	mate.goal = mate.position
	_use()
	check("pass to a friend", mate.bag.get("wood") == 1 and have("wood") == 2 and not a.traits.has("carry"))
	c.of(a).age.berries = 90.0
	main.ask("hands_lift", "berries")
	_use()
	check("passing keeps food age", c.of(mate).age.get("berries") == 90.0 and have("berries") == 0)
	main.ask("hands_use", [Vector2.INF, true])
	main.ask("hands_left", ["torch"])
	check("ignore malformed requests", stores.of("pile").is_empty())
	_end()

func traversal() -> void:
	await wait(0.2)
	var here := _start()
	var a: Actor = main.me
	var h: Module = main.mod.hands
	main.walk(Vector2.RIGHT, false, 0.05)
	check("first step has weight", a.speed.length() > 0.0 and a.speed.length() < Actor.WALK)
	for i in 14: main.walk(Vector2.RIGHT, true, 0.05)
	check("sprint uses wind", a.running and a.wind < 100.0 and a.speed.length() > Actor.WALK)
	for i in 6: main.walk(Vector2.ZERO, false, 0.05)
	check("foot brakes", a.speed.length() < 1.0)
	a.position = here
	main.ask("hands_crawl", true)
	check("crawl lowers silhouette and pace", a._pose() == "crawl" and h.speed(a) < 0.6)
	main.ask("hands_crawl", false)
	main.mod.objects.add("big_log", here + Vector2.RIGHT * 18.0, {"turn": PI / 2.0, "held": [], "left": 6})
	var wind := a.wind
	main.ask("hands_vault", Vector2.RIGHT)
	h.step(0.22)
	check("vault advances and locks hands", a.position.x > here.x + 8.0 and not main.can_act(a))
	h.step(0.29)
	check("vault lands on far side", a.position.x > here.x + 35.0 and a.wind < wind and main.can_act(a))
	var boats: Boats = main.mod.boats
	for i in 32:
		a.position = Vector2.from_angle(0.41 * i) * 145000.0
		if boats.swims(a): break
	a.wind = 90.0
	main.ask("boats_dive", true)
	boats.host_step(1.4)
	check("a swimmer dives", boats.swims(a) and a.traits.get("dive", 0.0) == 1.0, [main.island.ground(a.position), a.traits])
	var haul := have("seaweed") + have("shell") + have("clay")
	boats.host_step(0.8)
	check("finds material by diving", have("seaweed") + have("shell") + have("clay") > haul)
	main.ask("boats_dive", false)
	main.ask("boats_dive", true)
	boats.host_step(2.4)
	check("the same patch is depleted", have("seaweed") + have("shell") + have("clay") == haul + 1)
	a.position = here
	boats.host_step(0.1)
	check("reaching shore ends the dive", not a.traits.has("swim") and not a.traits.has("dive"))
	_end()

func rig() -> void:
	await wait(0.2)
	var a := Actor.new()
	a.body = Body.new()
	a.title = "Rider"
	add_child(a)
	a.set_process(false)
	a.hold = "spear"
	a.traits.offhand = "torch"
	a._process(0.1)
	if not a.figure: a._show(0.1)
	check("both grips are visible", a.figure.shows("left") and a.figure.shows("held"))
	check("offhand torch glows", a.torch_tip().is_finite() and a.torch_tip().y > 1.2)
	a.traits.body_look = {"left": true, "scars": ["left_leg"]}
	a._person(0.27)
	a._show(0.1)
	check("left handed grip mirrors", a.shown.mirror and a.figure.on.held[0].position.x < 0.0 and a.figure.on.left[0].position.x > 0.0)
	a._injuries(a.traits.body_look)
	check("visible scars", a.figure.shows("mark_left_leg"))
	for item: String in Items.TOOLS:
		if item == "": continue
		a.hold = item
		a._show(0.05)
		check("model for " + item, a.figure.on.held[0].mesh.get_surface_count() > 0)
	a.traits.erase("offhand")
	a.hold = "bow"
	a.traits.drawing = true
	a.pose = a._pose()
	a._person(0.82)
	a._show(0.05)
	check("bowstring meets the drawing hand", a.figure.shows("arrow") and a.figure.on.upper[0].position.is_equal_approx(a.shown.j[6]))
	a.hold = "axe"
	a.traits.erase("drawing")
	a.pose = "hit"
	var distinct := {}
	for style: String in Pose.STRIKES:
		a.set_meta("swing_style", style)
		a.swing = 0.50
		a._person(0.1)
		var at: Vector3 = a.shown.j[4]
		var d: Vector3 = a.shown.tool
		distinct[at] = true
		check(style + " makes contact", at.is_finite() and d.is_finite() and absf(d.length() - 1.0) < 0.002)
	check("distinct attack arcs", distinct.size() >= 7)
	a.set_meta("impact_pause", 0.075)
	a._process(0.05)
	check("impact briefly holds the pose", a.swing == 0.5)
	a._process(0.08)
	check("action resumes after impact", a.swing < 0.5)
	a.swing = 0.0
	a.traits.ride = 81
	a._process(0.3)
	check("feet straddle a mount", a.shown.j[8].x < -0.31 and a.shown.j[10].x > 0.31 and a.shown.j[8].y < 0.0)
	a.traits.erase("ride")
	a.traits.boat = [10, 0]
	a._process(0.3)
	check("a seated paddler", a.pose == "sit")
	_end()


## Render the equipment and movement poses side by side with the same shader
## the player sees. Run with a real graphics driver using --bot=hands:gallery.
func gallery() -> void:
	await wait(0.2)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(1380, 980)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.2
	camera.position = Vector3(0, 1.25, 8)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("192824")
	viewport.add_child(camera)
	for side: float in [-1.0, 1.0]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35, side * 42, 0)
		light.light_color = Color("fff0d5") if side < 0 else Color("d4eeff")
		light.light_energy = 1.58 if side < 0 else 0.63
		viewport.add_child(light)
	var set_of := [
		["axe", "shield", ""], ["spear", "torch", ""], ["knife", "basket", ""], ["longbow", "", "draw"],
		["spear", "", "thrust"], ["club", "", "smash"], ["axe", "shield", "bash"], ["pickaxe", "", ""],
		["", "", "wood"], ["", "", "stone"], ["", "", "vault"], ["saw", "", "scar"]]
	for i in set_of.size():
		var item: Array = set_of[i]
		var a := Actor.new()
		a.body = Body.new()
		a.title = "Player" + str(i)
		add_child(a)
		a.set_process(false)
		a.hold = item[0]
		if item[1] != "": a.traits.offhand = item[1]
		if i == 2: a.traits.body_look = {"left": true}
		match item[2]:
			"draw": a.traits.drawing = true
			"thrust", "smash", "bash":
				a.set_meta("swing_style", item[2])
				a.swing = 0.5
			"wood", "stone": a.traits.carry = item[2]
			"vault":
				a.play("vault", 0.48)
				a.doing_for = 0.23
			"scar":
				a.traits.bandage = ["left_arm", "right_leg"]
				a.traits.scars = ["head"]
				a.traits.splint = ["left_leg"]
		a.pose = a._pose()
		a._person(0.5)
		a._show(0.5)
		a._injuries(a.traits.get("body_look", {}))
		a.figure.pose(a.shown, PI * 0.5, 0.0, 0.0)
		var holder := Node3D.new()
		holder.position = Vector3((i % 4 - 1.5) * 2.86, (1 - i / 4) * 2.7, 0.0)
		holder.rotation.y = -0.30 if i < 3 or i == 11 else -1.24 if i in [3,4,5,10] else 0.45
		viewport.add_child(holder)
		preload("res://scripts/wild/portrait.gd").display(a, holder)
	await wait(0.4)
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png("user://grips.png")
	get_tree().quit()
