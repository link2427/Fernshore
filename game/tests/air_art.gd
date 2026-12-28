extends "res://tests/bot.gd"
## Windowed check of one grove as the weather changes. --bot=air_art:dawn

func dawn() -> void:
	await wait(0.25)
	main.host_game("Grove", 4242)
	calm()
	main.hud.game.hide()
	var layer: Module = main.mod.atmosphere
	if DisplayServer.get_name() == "headless":
		check("no graphical resources", layer.flecks == null)
	else:
		var p: Vector2 = main.island.start
		for i in 200:
			p = main.island.start + Vector2.from_angle(i) * i * 40.0
			if main.island.biome(p) == "forest": break
		main.me.position = p
		main.me.goal = p
		main.camera.position = p
		main.camera.reset_smoothing()
		main.scenery.fill(p)
		var sky: Weather = main.mod.sky
		var clear := {"cloud": 0.0, "rain": 0.0, "storm": 0.0, "fog": 0.0, "snow": 0.0}
		sky.force(clear)
		sky._look_around(1.0)
		main.clock = 0.29
		await wait(1.5)
		check("mist follows the land", layer.air.get_shader_parameter("valley") > 0.72 and layer.samples.size() == layer.low.get_size().x * layer.low.get_size().y)
		check("sun through trees", layer.air.get_shader_parameter("shafts") > 0.25)
		await shot("air_dawn")
		main.clock = 0.44
		sky.force({"rain": 1.0, "cloud": 1.0})
		sky._look_around(1.0)
		await wait(1.05)
		check("no shafts in rain", layer.air.get_shader_parameter("shafts") < 0.01)
		await shot("air_rain")
		sky.force(clear)
		sky._look_around(1.0)
		await wait(1.5)
		check("wet after rain", sky.rain < 0.02 and layer.wet > 0.25)
		await shot("air_after")
		var animal: Actor = main.animals.make("fernback", p + Vector2(58, -46))
		animal.mind.wait = 10.0
		await wait(0.3)
		var start: int = layer.next
		animal.since = 0.01
		layer._animals(Rect2(animal.position - Vector2.ONE, Vector2(2, 2)), -7.0)
		var actual: Vector2 = layer.flecks.multimesh.get_instance_transform_2d(start).origin
		var muzzle := animal.position + animal.scale * (animal.art.position + Actor.seen(animal.figure.at * animal.figure.muzzle * animal.figure.unit))
		check("cold breath follows the muzzle", layer.next != start and actual.distance_to(muzzle) < 0.25)
		main.clock = 0.93
		await wait(0.42)
		check("no daylight at night", layer.air.get_shader_parameter("shafts") < 0.01)
	main.stop()
	await get_tree().process_frame
	check("no leftover mist", layer.samples.is_empty() and layer.flecks == null)
	print("[air] failures: ", fails)
	get_tree().quit()
