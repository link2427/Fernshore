extends "res://tests/bot.gd"
# parts: caves, look_at_code
## Caves, climbing, rules, menu, story and playing together. The Steam part needs Steam to run:  python test.py deep:steam does not run by itself

func shot(name: String) -> void: await super("deep_" + name)

func deep_look() -> void:
	main.host_game("Hosty", 4242)
	calm()
	main.me.bag = {"torch": 3, "rope": 3, "glowcap": 8}
	var c: Cave = Island.cave
	print("start ", c.start, " first ", c.first, " mouth ", c.mouth(c.first))
	await stand(c.mouth(c.first) + Vector2(20, 60))
	main.camera.position = main.me.position
	await wait(2.5)
	main.hud.game.hide()
	await shot("mouth")
	main.hold("torch")
	var want := {}
	for l: int in [1, 2, 3]:
		for x in range(-c.HALF[l], c.HALF[l] + 1):
			for y in range(-c.HALF[l], c.HALF[l] + 1):
				var s := Vector2i(x, y)
				if c.inside(l, s) and not want.has(c.sort_of(l, s)): want[c.sort_of(l, s)] = c.landing(l, s, 0.0)
	want["start"] = c.landing(1, c.first, -1.0) + Vector2(10, 30)
	for k: Variant in want:
		main.told("cave_go", want[k]) if false else main.mod.caves.told("cave_go", want[k])
		await wait(0.5)
		var t := Time.get_ticks_msec()
		await until(func() -> bool: return main.mod.caves.going == Vector2.INF, 9.0)
		print(k, " ready after ", Time.get_ticks_msec() - t)
		await wait(0.6)
		await shot("cave_" + str(k))
	get_tree().quit()
