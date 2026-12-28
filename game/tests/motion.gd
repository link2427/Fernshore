extends "res://tests/bot.gd"
# parts: joints

## Check every registered rig, then run full movement cycles on the original island residents.
func joints() -> void:
	await get_tree().process_frame
	var bad := []
	for kind: String in Species.ids:
		var a := Actor.new()
		a.kind = kind
		var rig: String = Species.of(kind).rig
		var p := Pose.of(rig, 0.2, 1.0, 0.5)
		var motion := Figure.AnimalMotion.new()
		motion.adjust(a, p, 0.10, Actor.PICTURE[kind][0] / Gait.SIZE[rig][0])
		for row: Vector4 in Pose.moves(Figure.rest(rig), Pose.bones(rig, p)):
			if not row.is_finite():
				bad.append(kind)
				break
		a.free()
	check("the entire catalogue can take a step", bad.is_empty() and Species.ids.size() == Fossils.ALL.size(), bad)
	for kind: String in Species.ORDER:
		var a := Actor.new()
		a.kind = kind
		a.id = -1
		var motion := Figure.AnimalMotion.new()
		var valid := true
		var tracked := false
		var banked := false
		var rig: String = Species.of(kind).rig
		var unit: float = Actor.PICTURE[kind][0] / Gait.SIZE[rig][0]
		for i in 96:
			a.since = i / 15.0
			a.walk = fposmod(a.since, 1.0)
			a.spin = 2.5 if i >= 10 and i < 34 else 0.0
			a.view += a.spin / 15.0
			a.heading = a.view
			a.aim = a.view + a.spin * 0.12
			a.go = 1.0 if i >= 18 and i < 65 else 0.0
			a.run = 1.0 if i >= 30 and i < 55 else 0.0
			a.air = a.go if Species.of(kind).has("flies") else 0.0
			a.position += a.ahead() * a.go
			a.dip = 1.0 if i >= 65 and i < 75 else 0.0
			a.low = 1.0 if i >= 75 and i < 85 else 0.0
			a.threat = 1.0 if i >= 85 else 0.0
			var p := Pose.of(rig, a.walk, a.go, a.run, 0.0, a.since, a.dip, a.low, a.threat)
			var bank := motion.adjust(a, p, 1.0 / 15.0, unit)
			var bones := Pose.bones(rig, p)
			valid = valid and bones.size() == Figure.rest(rig).size() and bones.size() <= 20
			for row: Vector4 in Pose.moves(Figure.rest(rig), bones): valid = valid and row.is_finite()
			if i >= 65: valid = valid and p.look.is_equal_approx(Basis.IDENTITY)
			if absf(bank) > 0.05: banked = true
			if absf(p.look.z.x) > 0.04: tracked = true
		check(kind + " turns, settles and has finite bones", valid and tracked and banked == Species.of(kind).has("flies"))
		a.free()
	var f := Actor.new()
	f.kind = "mirehorn"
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
	walker.position = Vector2(170, 80)
	walker.id = 1
	main.actors[walker.id] = walker
	motion = Figure.AnimalMotion.new()
	p = Pose.of(Species.of(observer.kind).rig, 0.0, 0.0, 0.0)
	motion.adjust(observer, p, 0.1, 1.0)
	check("a hunter ignores a still player beyond its sight", motion.watching == 0)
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
	p = Pose.of(Species.of(swimmer.kind).rig, 0.0, 0.0, 0.0)
	motion.adjust(swimmer, p, 0.5, 1.0)
	check("a swimming Spinosaurus tucks its feet", p.j[7].y > 0.15 and p.j[10].y > 0.15)
	swimmer.free()
	print("[joints] failures: ", fails)
	get_tree().quit()
