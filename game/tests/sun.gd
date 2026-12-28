extends "res://tests/bot.gd"
## Run windowed with --bot=sun:river for the same riverbank at four times of day.
## This scene also runs on the original renderer for side-by-side comparisons.

func river() -> void:
	await wait(0.25)
	main.host_game("River", 4242)
	main.hud.game.hide()
	var sky: Weather = main.mod.sky
	sky.force({"rain": 0.0, "cloud": 0.0, "fog": 0.0, "storm": 0.0, "snow": 0.0, "wind": Vector2(0.24, 0.09)})
	main.animals.refill = 9999.0
	for a: Actor in main.actors.values():
		if a != main.me: main.drop_actor(a.id)
	var bend: Vector2 = main.island.start
	for i in 3900:
		var p := Vector2.from_angle(i * 2.4) * (45000.0 + 23.0 * i)
		if main.island.ground(p) == Island.RIVER and main.island.biome(p) in ["forest", "plains"]:
			bend = p
			break
	var at := bend + Vector2(81, 40)
	main.me.position = at
	main.me.goal = at
	main.me.hold = "spear"
	main.me.aim = -0.55
	main.me.traits.look = {"skin": 2, "hair": 2, "tone": 0, "cloth": 1}
	main.camera.position = at
	main.camera.reset_smoothing()
	main.scenery.fill(at)
	main.animals.rng.seed = 1231
	for e: Array in [["bellower", Vector2(93, -46), 2.81], ["fernback", Vector2(143, 59), 3.6], ["fernback", Vector2(-94, 16), 0.24]]:
		var dino: Actor = main.animals.make(e[0], bend + e[1])
		dino.mind.wait = 120.0
		dino.aim = e[2]
		dino.view = dino.aim
	for scene: Array in [["dawn", 0.293], ["noon", 0.49], ["sunset", 0.705], ["fire", 0.86]]:
		main.clock = scene[1]
		sky._look_around(1.0)
		if scene[0] == "fire":
			main._set_fire(41, at + Vector2(42, -10), 220.0)
			main.me.hold = "torch"
		await wait(0.8)
		if DisplayServer.get_name() != "headless":
			await shot("river_" + scene[0])
			if main.mod.has("sunlight"): _lighting(scene[0])
	main.stop()
	await get_tree().process_frame
	if main.mod.has("sunlight"): check("sunlight released", main.mod.sunlight.grove == null)
	print("[river] failures: ", fails)
	get_tree().quit()

func _lighting(scene: String) -> void:
	var light: Module = main.mod.sunlight
	match scene:
		"dawn":
			check("low morning sun", light.sun.x < 0 and light.gold.x > 0.5)
			var shade: Texture2D = main.scenery.fine.get_shader_parameter("fs_grove")
			check("a shared canopy", shade == main.me.look.get_shader_parameter("fs_grove") and shade == main.mod.sky.air.material.get_shader_parameter("fs_grove"))
			var img := shade.get_image()
			var trees := 0
			var open := 0
			for x in range(0, img.get_width(), 3):
				for y in range(0, img.get_height(), 3):
					var c := img.get_pixel(x, y)
					if c.g > 0.5: trees += 1
					if c.g < 0.1: open += 1
			check("sunlight and shade over the bank", trees > 5 and open > 5, [trees, open])
		"noon": check("high noon", light.sun.z > 0.9 and light.gold.x < 0.05)
		"sunset": check("shadows change sides", light.sun.x > 0.6 and light.gold.x > 0.5)
		"fire":
			check("sunset ends", light.gold.y == 0.0)
			var hearth: Vector4 = main.me.figure.paint.get_shader_parameter("hearth")
			check("the fire lights the survivor", hearth.w > 0.1)
			var lit := false
			for a: Actor in main.actors.values():
				if a.person() or not a.figure: continue
				var light_on_skin: Vector4 = a.figure.paint.get_shader_parameter("hearth")
				if light_on_skin.w > 0.1 and a.figure.paint.get_shader_parameter("in_world"): lit = true
			check("the fire lights nearby dinosaurs", lit)
