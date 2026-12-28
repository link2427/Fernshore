extends "res://tests/bot.gd"
## Windowed test for the waterline, animated figures and their reflections. --bot=water_art:shore

func shore() -> void:
	await wait(0.22)
	main.host_game("Shore", 4242)
	main.clock = 0.46
	main.hud.game.hide()
	main.animals.refill = 9999.0
	for a: Actor in main.actors.values():
		if a != main.me: main.drop_actor(a.id)
	var site: Vector2 = main.island.start
	for i in 4500:
		var p: Vector2 = main.island.start + Vector2.from_angle(i * 2.4) * sqrt(i) * 26.0
		if main.island.ground(p) == Island.SHALLOW and main.island.height(p + Vector2.DOWN * 90) < -0.03 and main.island.height(p + Vector2.UP * 60) > 0.0:
			site = p
			break
	print("[shore] location ", site)
	main.me.position = site
	main.me.goal = site
	main.me.hold = "spear"
	main.mod.sky.force({"cloud": 0.05, "storm": 0.0, "fog": 0.0, "rain": 0.0})
	main.camera.position = site
	main.camera.reset_smoothing()
	main.scenery.fill(site)
	main.mod.sky._look_around(5.0)
	var dino: Actor = main.animals.make("bellower", site + Vector2(-85, -10))
	dino.mind.wait = 15.0
	dino.aim = 0.38
	dino.view = dino.aim
	var spinosaur: Actor = main.animals.make("pbdb_53370", site + Vector2(155, -50))
	spinosaur.mind.wait = 15.0
	spinosaur.aim = -2.8
	spinosaur.view = spinosaur.aim
	main.mod.objects.add("canoe", site + Vector2(142, 65), {"turn": 1})
	main.mod.objects.step(1.0)
	if DisplayServer.get_name() != "headless":
		await wait(0.56)
		await shot("water_test_shore")
		var mirror: Texture2D = main.scenery.fine.get_shader_parameter("water_mirror")
		check("the riverbank is drawn into a texture", mirror != null)
		if mirror:
			var img := mirror.get_image()
			img.save_png("user://water_test_mirror.png")
			var area: Vector4 = main.scenery.fine.get_shader_parameter("water_window")
			var uv := (site - Vector2(area.x, area.y)) / Vector2(area.z, area.w)
			var centre := Vector2i(uv * Vector2(img.get_size()))
			check("the wading player is reflected", img.get_region(Rect2i(centre - Vector2i(12, 1), Vector2i(24, 36))).get_used_rect().has_area())
		main.clock = 0.74
		main.mod.sky._look_around(5.0)
		main.me.position += Vector2(4, 15)
		await wait(0.3)
		await shot("water_test_evening")
		main._set_fire(42, site + Vector2(32, -26), 160.0)
		main.clock = 0.89
		main.me.hold = "torch"
		await wait(0.7)
		await shot("water_test_night")
		var flames: PackedVector4Array = main.scenery.fine.get_shader_parameter("water_fire")
		check("the fire and torch appear on the water", flames.size() == 4 and flames[0].z > 0.0 and flames[1].z > 0.0)
		main.clock = 0.40
		main.me.hold = "spear"
		for i in 3900:
			var p := Vector2.from_angle(i * 2.4) * (45000.0 + 23.0 * i)
			if main.island.ground(p) == Island.RIVER and main.island.biome(p) in ["forest", "plains"]:
				main.me.position = p
				main.camera.position = p
				main.scenery.fill(p)
				await wait(0.8)
				await shot("water_test_river")
				var line: Vector3 = main.me.look.get_shader_parameter("waterline")
				check("water covers the feet", line.x > 0.0)
				# Different catalogue IDs share the same swimming behaviour.
				var fisher: Actor = main.animals.make("pbdb_53370", p)
				var bird: Actor = main.animals.make("pbdb_96488", p)
				for a: Actor in [fisher, bird]:
					a._show(0.0)
				main.mod.boats._waterline()
				var deep: Vector3 = fisher.look.get_shader_parameter("waterline")
				var shallow: Vector3 = bird.look.get_shader_parameter("waterline")
				check("Baryonyx is partly submerged", deep.z > 0.0 and deep.x > 0.0)
				check("Hesperornis floats on the river", shallow.x > 0.0 and shallow.x < line.x)
				break
	main.stop()
	await get_tree().process_frame
	print("[shore] failures: ", fails)
	get_tree().quit()
