extends "res://tests/bot.gd"
# parts: movement

const Motion := preload("res://scripts/person_motion.gd")

func _pose(a: Actor, motion: Motion, step: Vector2, dt: float) -> Dictionary:
	a.since += dt
	a.position += step
	var p := Pose.full(Pose.person(a.walk, a.go, a.run, 0.0, a.since))
	motion.adjust(a, p, dt, step)
	return p

func movement() -> void:
	await get_tree().process_frame
	var a := Actor.new()
	var motion := Motion.new()
	var p := _pose(a, motion, Vector2.ZERO, 0.02)
	var first: float = p.j[8].z * Art.M
	a.go = 1.0
	a.walk = 0.3
	var along := Vector2(0, sin(Figure.ELEV))
	p = _pose(a, motion, along * 0.4, 0.02)
	check("heel stays on its spot", absf(p.j[8].z * Art.M + 0.4 - first) < 0.001)
	for i in 6: p = _pose(a, motion, along * (0.5 + i * 0.1), 0.02)
	check("leans forward under acceleration", motion.lean.z > 0.03)
	for i in 5: p = _pose(a, motion, Vector2.ZERO, 0.02)
	check("brakes against momentum", motion.lean.z < -0.02)
	for i in 60: p = _pose(a, motion, Vector2.ZERO, 0.02)
	check("spring settles", motion.lean.length() < 0.001)
	p = _pose(a, motion, Vector2(0, 2000), 0.02)
	check("fast travel forgets old footing", absf(p.j[8].z) < 0.001 and motion.lean == Vector3.ZERO)
	a.go = 0.0
	motion.ground = Vector2(0.17, 0)
	p = _pose(a, motion, Vector2.ZERO, 0.5)
	check("ankles follow the hill", p.j[10].y > p.j[8].y + 0.025)
	a.hold = "bow"
	a.traits.drawing = "bow"
	for i in 48: p = _pose(a, motion, Vector2.ZERO, 1.0 / 60.0)
	check("nock meets the bent string", p.nocked and p.bow_pull > 0.99 and absf(p.j[6].distance_to(p.j[4]) - 0.495) < 0.002)
	a.hold = "spear"
	a.traits = {"brace": 0.0}
	for i in 12: p = _pose(a, motion, Vector2.ZERO, 1.0 / 60.0)
	check("bracing grips the shaft in both hands", p.j[4].distance_to(p.j[6] + p.tool * 0.40) < 0.002)
	a.hold = ""
	a.pose = "crouch"
	var rest: Vector3 = Pose.framed(21, 1, 0.0).j[0]
	for i in 90:
		a.since += 1.0 / 60.0
		a._person(1.0 / 60.0)
		motion.adjust(a, a.shown, 1.0 / 60.0, Vector2.ZERO)
	check("idle breathing and weight shifts leave the bind pose unchanged", Pose.framed(21, 1, 0.0).j[0] == rest and a.shown.j[0].distance_to(rest) < 0.04)
	a.pose = "run"
	a.go = 1.0
	a.traits = {"boat": [1, 0]}
	p = _pose(a, motion, along, 0.30)
	var foot: Vector3 = p.j[8]
	a.walk += 0.5
	p = _pose(a, motion, along, 0.10)
	check("passengers sit without walking in place", p.j[0].y < 0.2 and p.j[8] == foot)
	a.traits = {"ride": -1}
	p = _pose(a, motion, along, 0.10)
	check("rider straddles the animal", p.j[10].x - p.j[8].x > 0.6 and p.j[0].y > 0.60)
	a.free()
	main.host_game("Movement", 4242)
	main.set_process(false)
	a = main.me
	a.set_process(false)
	a.bag = {"bow": 1, "arrow": 1}
	a.hold = "bow"
	main.mod.hunt.swing()
	check("others see the draw from the start", a.traits.get("drawing") == "bow")
	main.mod.hunt.dodge(-a.ahead())
	check("dodge lowers the bow", a.doing == "dodge" and not a.traits.has("drawing") and not main.mod.hunt.aiming())
	var valid := true
	var inverted := false
	for i in 32:
		a.position -= a.ahead() * 2.0
		a._process(1.0 / 60.0)
		var j: PackedVector3Array = a.shown.j
		inverted = inverted or j[2].y < j[0].y
		for k in 11: valid = valid and j[k].is_finite() and j[k].y >= 0.0
	check("roll stays above ground and returns upright", inverted and valid and a.shown.j[2].y > 1.40)
	main.mod.climb._climb(a, a.position + Vector2(0, -70), 1.8)
	a._process(0.1)
	check("climbing starts the rope pose", a.pose == "climb" and a.doing_for > 1.5)
	main.stop()
	Saves.erase(main.number)
	await until(func() -> bool: return main.scenery.loading.is_empty())
	get_tree().quit()
