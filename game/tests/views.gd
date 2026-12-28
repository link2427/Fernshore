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
		main.mod.sky._look_around(5.0)
		main.me.position = p
		main.camera.position = p
		main.camera.reset_smoothing()
		main.scenery.fill(p)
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
