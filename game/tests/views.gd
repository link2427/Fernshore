extends "res://tests/bot.gd"
# parts: land
## Pictures of every kind of land, to look at: run windowed, --bot=views:land

func land() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	main.clock = 0.42
	main.hud.game.hide()
	var left: Array = World3.NAMES.slice(0, 16)
	main.set_process(false)
	for m: Module in main.mod.values(): m.set_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 60000:
		if left.is_empty(): break
		var p: Vector2 = Vector2(rng.randf_range(-170000, 170000), rng.randf_range(-170000, 170000)) if i > 40 else main.island.start + Vector2.from_angle(i) * i * 40.0
		var b: String = main.island.biome(p)
		if not left.has(b): continue
		left.erase(b)
		main.clock = 0.42
		main.me.position = p
		main.camera.position = p
		main.camera.reset_smoothing()
		main.scenery.fill(p)
		main.mod.sky._look_around(5.0)
		if DisplayServer.get_name() != "headless":
			main.tint.color = Color.WHITE
			for name in ["sky", "fx", "sunlight", "contact", "atmosphere"]: main.mod[name].step(0.1)
		for k in 6: await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			await shot("land_" + b)
		main.scenery.clear()
		for id: int in main.spots: main.spots[id].queue_free()
		main.spots.clear()
	check("every kind of land was found", left.is_empty(), left)
	print("[land] failures: ", fails)
	get_tree().quit()

## People and animals from close by, on a plain floor
func figures() -> void:
	var glass := SubViewport.new()
	glass.size = Vector2i(1280, 720)
	glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(glass)
	for page in 5:
		var room := Node2D.new()
		glass.add_child(room)
		var floor_ := ColorRect.new()
		floor_.color = Color(0.40, 0.37, 0.28)
		floor_.position = Vector2(-2000, -2000)
		floor_.size = Vector2(4000, 4000)
		floor_.z_index = -9
		room.add_child(floor_)
		var list := []
		var gap := Vector2(105, 100)
		var close := 3.0
		if page < 4:
			var kinds: Array = [["nestrobber", "palecrest", "rotback", "gloomfang"], ["ashstrider", "fernback", "duskrunner", "skyrake"], ["thornwall", "mirehorn", "bellower", "tidejaw"], ["longshade", "old_king"]][page]
			gap = [Vector2(105, 105), Vector2(125, 115), Vector2(170, 150), Vector2(480, 300)][page]
			close = [2.8, 2.4, 1.75, 0.85][page]
			for k: String in kinds: for r in 3: list.append({"kind": k, "at": Vector2(kinds.find(k) - (kinds.size() - 1) / 2.0, r - 0.85), "aim": [0.35, 2.2, 5.0][r], "pose": [0, 2, 0][r], "go": 1.0 if r == 2 else 0.0, "run": 1.0 if r == 2 and page % 2 == 0 else 0.0})
		else:
			var worn := [{}, {"body": "fur_coat", "head": "fur_hood", "legs": "hide_trousers"}, {"body": "bone_armour", "head": "bone_helmet"}, {"head": "straw_hat", "back": "basket"}, {"body": "leather_shirt", "head": "leather_cap", "back": "quiver"}, {"back": "leather_pack"}]
			gap = Vector2(62, 72)
			for i in 18: list.append({"kind": "player", "at": Vector2(i % 6 - 2.5, i / 6 - 0.8), "aim": [1.2, 2.3, 0.2, 4.4, 1.6, 5.3][(i + i / 6) % 6], "clothes": worn[i % 6] if i < 12 else {}, "hold": ["", "spear", "stone_axe", "torch", "bow", "club"][(i * 5 + i / 6) % 6],
				"look": {"skin": i % 6, "hair": i % 6, "tone": (i * 5 + 1) % 6, "beard": i % 3 == 0, "cloth": i % 8}, "go": 1.0 if i > 11 else 0.0, "run": 1.0 if i > 14 else 0.0, "beard": i % 5})
		for e: Dictionary in list:
			var a := Actor.new()
			a.kind = e.kind
			a.local = true
			a.position = e.at * gap
			a.aim = e.aim
			if e.kind == "player": a.body = Body.new()
			a.hold = e.get("hold", "")
			a.traits = {"pose": e.get("pose", 0), "clothes": e.get("clothes", {}), "look": e.get("look", {}), "beard": e.get("beard", 0)}
			room.add_child(a)
			e.actor = a
			if e.kind == "skyrake" and e.go > 0.0: a.set_meta("alt", 20.0)
		var cam := Camera2D.new()
		cam.zoom = Vector2.ONE * close
		room.add_child(cam)
		cam.make_current()
		for i in 70:
			for e: Dictionary in list:
				var a: Actor = e.actor
				if e.go > 0.0:
					a.moving = true
					a.running = e.run > 0.0
					a.go = 1.0
					a.run = e.run
					a.walk = 0.12
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		glass.get_texture().get_image().save_png("user://figures%d.png" % page)
		room.queue_free()
		await get_tree().process_frame
	print("[figures] failures: 0")
	get_tree().quit()
