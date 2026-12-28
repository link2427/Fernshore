extends "res://tests/bot.gd"
# parts: joints

## Exercise all fourteen skeletons without needing a graphics device.
func joints() -> void:
	await get_tree().process_frame
	for kind: String in Species.ORDER:
		var a := Actor.new()
		a.kind = kind
		a.id = -1
		var motion := Figure.AnimalMotion.new()
		var valid := true
		var tracked := false
		var banked := false
		var unit: float = Actor.PICTURE[kind][0] / Gait.SIZE[kind][0] if Gait.knows(kind) else 1.0
		for i in 96:
			a.since = i / 15.0
			a.walk = fposmod(a.since, 1.0)
			a.spin = 2.5 if i >= 10 and i < 34 else 0.0
			a.view += a.spin / 15.0
			a.heading = a.view
			a.aim = a.view + a.spin * 0.12
			a.go = 1.0 if i >= 18 and i < 65 else 0.0
			a.run = 1.0 if i >= 30 and i < 55 else 0.0
			a.air = a.go if kind == "skyrake" else 0.0
			a.position += a.ahead() * a.go
			a.dip = 1.0 if i >= 65 and i < 75 else 0.0
			a.low = 1.0 if i >= 75 and i < 85 else 0.0
			a.threat = 1.0 if i >= 85 else 0.0
			var p := Pose.of(kind, a.walk, a.go, a.run, 0.0, a.since, a.dip, a.low, a.threat)
			var bank := motion.adjust(a, p, 1.0 / 15.0, unit)
			var bones := Pose.bones(kind, p)
			valid = valid and bones.size() == Figure.rest(kind).size() and bones.size() <= 20
			for row: Vector4 in Pose.moves(Figure.rest(kind), bones): valid = valid and row.is_finite()
			if i >= 65: valid = valid and p.look.is_equal_approx(Basis.IDENTITY)
			if absf(bank) > 0.05: banked = true
			if absf(p.look.z.x) > 0.04: tracked = true
		check(kind + " turns, settles and has finite bones", valid and tracked and banked == (kind == "skyrake"))
		a.free()
	var f := Actor.new()
	f.kind = "fernback"
	var motion := Figure.AnimalMotion.new()
	motion.ground = Vector2(0.0, 0.15)
	var p := Pose.of(f.kind, 0.0, 0.0, 0.0)
	motion.adjust(f, p, 0.1, 1.0)
	check("forefeet above hind feet on a slope", p.j[3].y > p.j[5].y + 0.05)
	var foot: float = p.j[3].z * Art.M
	f.position.y += 0.5 * sin(Figure.ELEV)
	p = Pose.of(f.kind, 0.0, 0.0, 0.0)
	motion.adjust(f, p, 0.05, 1.0)
	check("a planted foot stays put", absf(p.j[3].z * Art.M + 0.50 - foot) < 0.001)
	f.free()
	var observer := Actor.new()
	observer.main = main
	observer.id = -5
	observer.kind = "gloomfang"
	observer.since = 1.0
	var walker := Actor.new()
	walker.position = Vector2(70, 50)
	walker.id = 1
	main.actors[walker.id] = walker
	motion = Figure.AnimalMotion.new()
	p = Pose.of(observer.kind, 0.0, 0.0, 0.0)
	motion.adjust(observer, p, 0.1, 1.0)
	check("a blind hunter ignores a still player", motion.watching == 0)
	observer.since += 1.0
	walker.moving = true
	motion.adjust(observer, p, 0.1, 1.0)
	check("footsteps get its attention", motion.watching == walker.id)
	main.actors.erase(walker.id)
	walker.free()
	observer.free()
	var rest := [[Vector3.ZERO, Vector3.UP, 0.12, Basis.IDENTITY]]
	var tense := [[Vector3.ZERO, Vector3.UP, 0.13, Basis.IDENTITY]]
	var skin := Pose.moves(rest, tense)
	check("a flexing muscle thickens without lengthening the leg", skin[0].x > 1.07 and skin[2].z > 1.07 and is_equal_approx(skin[1].y, 1.0))
	var swimmer := Actor.new()
	swimmer.kind = "tidejaw"
	motion = Figure.AnimalMotion.new()
	motion.swimming = true
	p = Pose.of(swimmer.kind, 0.0, 0.0, 0.0)
	motion.adjust(swimmer, p, 0.5, 1.0)
	check("a swimming Tidejaw tucks its feet", p.j[3].y > 0.15 and p.j[6].y > 0.15)
	swimmer.free()
	print("[joints] failures: ", fails)
	get_tree().quit()
