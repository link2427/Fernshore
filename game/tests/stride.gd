extends "res://tests/bot.gd"
# parts: weight
## How animals get going, turn and stop. film (windowed) saves pictures of a run, to look at.

const Animal := preload("res://scripts/animal_motion.gd")

func meadow() -> Vector2:      # room to run
	for i in 3000:
		var p: Vector2 = main.island.start + Vector2.from_angle(i * 2.4) * (300.0 + i * 5.0)
		if main.island.biome(p) not in ["plains", "forest"]: continue
		var free := true
		for x in range(-4, 11):
			for y in range(-5, 6):
				var q := p + Vector2(x, y) * 60.0
				if not main.island.walkable(q): free = false
			if not free: break
		if not free: continue
		for x in range(-1, 3): for y in range(-1, 2):
			for id: int in main.island.near(p + Vector2(x * 260, y * 260), 230.0): main.island.unsow(id)
		return p
	return Vector2.INF

func ready_field() -> Vector2:
	main.host_game("Hosty", 4242)
	main.clock = 0.42
	main.mod.sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0}
	for a: Actor in main.actors.values(): if a != main.me: main.drop_actor(a.id)
	main.set_process(false)
	return meadow()

func put(kind: String, p: Vector2, way := 0.0) -> Actor:
	var a: Actor = main.animals.make(kind, p, 5.0)
	a.set_process(false)
	a.aim = way
	a.view = way
	a.mind.near = 0.0
	a.mind.dir = way
	return a

func tick(a: Actor, way: Vector2, speed: float, dt := 1.0 / 60.0) -> void:
	a.mind.went = false
	if way != Vector2.ZERO: main.animals.go(a, way, speed, dt)
	else: a.moving = false
	if not a.mind.went: main.animals._coast(a, dt)
	a._process(dt)

func weight() -> void:
	var spot := ready_field()
	check("room to run", spot != Vector2.INF)
	var far := {}
	for kind: String in ["nestrobber", "duskrunner", "bellower", "old_king"]:
		var s := Species.of(kind)
		var a := put(kind, spot)
		tick(a, Vector2.RIGHT, s.run)
		var first: float = a.mind.v
		var up := 0.0
		while a.mind.v < s.run * 0.95 and up < 6.0:
			tick(a, Vector2.RIGHT, s.run)
			up += 1.0 / 60.0
		a.position = spot
		var worst := 0.0
		var side := 0.0
		var turned := 0.0
		for i in 240:      # back the way it came
			var from := a.position
			tick(a, Vector2.LEFT, s.run)
			var step := a.position - from
			if step.length() > 0.2: worst = maxf(worst, absf(angle_difference(step.angle(), a.view)))
			side = maxf(side, a.position.distance_to(spot))
			if absf(angle_difference(a.mind.dir, PI)) > 0.1: turned += 1.0 / 60.0
		var stop_at := a.position
		var still := 0
		while a.moving and still < 600 or still < 1:
			tick(a, Vector2.ZERO, 0.0)
			still += 1
		var slide := stop_at.distance_to(a.position)
		far[kind] = [first / s.run, up, turned, worst, slide]
		print("[weight] %s  first %.2f  to full speed %.1f s  about turn %.1f s  body off its path %.2f  stops in %.1f m" % [kind, first / s.run, up, turned, worst, slide / Art.M])
		main.drop_actor(a.id)
	for k: String in far:
		check(k + " gathers speed", far[k][0] < 0.1 and far[k][1] > 0.25 and far[k][1] < 4.0, far[k])
		check(k + " runs the way it faces", far[k][3] < 0.45, far[k][3])
		check(k + " does not stop dead", far[k][4] > 1.0, far[k][4])
	check("a giant turns and starts slower than a small one", far.old_king[2] > far.nestrobber[2] * 1.4 and far.old_king[1] > far.nestrobber[1], [far.old_king, far.nestrobber])
	main.stop()
	Saves.erase(main.number)
	print("[weight] failures: ", fails)
	get_tree().quit()

func film() -> void:
	var spot := ready_field()
	main.hud.game.hide()
	var kinds := ["duskrunner", "old_king", "bellower"]
	main.me.position = spot + Vector2(150, 260)
	main.me.goal = main.me.position
	main.set_process(true)
	main.animals.refill = 1e9
	await wait(4.0)
	main.set_process(false)
	for kind: String in kinds:
		var s := Species.of(kind)
		var a := put(kind, spot + Vector2(-40, 100))
		var n := 0
		for i in 200:
			var way := Vector2.RIGHT if i < 75 else Vector2(-0.3, 1.0) if i < 130 else Vector2.ZERO
			tick(a, way, s.run)
			main.me.position = a.position + Vector2(0, 60)
			main.me.goal = main.me.position
			main.me.hide()
			main.camera.position = a.position
			await get_tree().process_frame
			if i in [30, 34, 38, 42, 66, 84, 90, 98, 110, 134, 142, 156]:
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.save_png("user://film_%s_%02d.png" % [kind, n])
				n += 1
		main.drop_actor(a.id)
	print("[film] failures: 0")
	get_tree().quit()
