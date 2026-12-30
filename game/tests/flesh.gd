extends "res://tests/beasts.gd"
# parts: solid, limp, cut, sore, ahead
## Bodies: animals do not stand in each other, the dead go limp, a carcass comes apart, and work leaves muscles sore.

func deepest(l: Array) -> float:
	var most := 0.0
	for i in l.size():
		for k in range(i + 1, l.size()):
			var one: Array = main.animals.trunk(l[i])
			var two: Array = main.animals.trunk(l[k])
			var gap := Geometry2D.get_closest_points_between_segments(one[0], one[1], two[0], two[1])
			most = maxf(most, 1.0 - gap[0].distance_to(gap[1]) / (one[3] + two[3]))
	return most

func solid() -> void:
	await open()
	var l := []
	for i in 4: l.append(put("bellower", Vector2.from_angle(i * 1.6) * 14.0))
	check("they start inside each other", deepest(l) > 0.4, deepest(l))
	check("animals step apart", await watch(func() -> bool: return deepest(l) < 0.2, 8.0), deepest(l))
	empty()
	var big := put("mirehorn", Vector2.ZERO)
	var small := put("fernback", Vector2(12, 6))
	var from := [big.position, small.position]
	await wait(0.1)
	var a: float = big.position.distance_to(from[0])
	var b: float = small.position.distance_to(from[1])
	check("the light one gives way", b > a, [a, b])
	done()

func limp() -> void:
	await open()
	for kind: String in ["bellower", "old_king", "mirehorn", "duskrunner"]:
		var a := put(kind, Vector2(60, 0))
		await wait(0.3)
		main.animals._die(a, null)
		await wait(3.5)
		var rag: Ragdoll = a.limp
		check(kind + " went limp", rag != null and not rag.points.is_empty())
		if rag == null: continue
		var low := INF
		var near := INF
		var long := 0.0
		var p: Dictionary = a.shown
		var at: Transform3D = a.figure.lies(a.view if a.is_processing() else a.aim, 0.0, 1.0)
		var trunk: Array = Pose.bones(a.figure.rig, p)[0]
		var thick: float = trunk[2] * at.basis.x.length()
		for o: Array in rag.points:
			low = minf(low, o[1].y)
			if o[6] >= 0: near = minf(near, Geometry3D.get_closest_point_to_segment(o[1], at * trunk[0], at * trunk[1]).distance_to(o[1]) / thick)
			for v in 3: long = maxf(long, absf(o[1][v]))
		check(kind + " lies on the ground, not in it", low > -0.01, low)
		check(kind + " has its feet outside the trunk", near > 0.9, near)
		check(kind + " stays in one piece", long < 6.0 and is_finite(long), long)
		empty()
		await wait(0.1)
	done()

func cut() -> void:
	await open()
	var a := put("bellower", Vector2(30, 0))
	main.animals._die(a, null)
	await wait(1.2)
	check("whole at first", a.traits.get("opened", 0.0) == 0.0)
	main.me.bag = {"axe": 1}
	main.me.hold = "axe"
	var hunt: Module = main.mod.hunt
	var seen := 0.0
	var grows := true
	for i in 60:
		if a.mind.loot.is_empty(): break
		main.me.busy = 0.0
		hunt.butcher(main.me, a) if hunt.has_method("butcher") else main.ask("use", ["butcher", a.id])
		await wait(0.05 if hunt.has_method("butcher") else 3.0)
		var n: float = a.traits.get("opened", 0.0)
		grows = grows and n >= seen
		seen = n
	check("it comes apart piece by piece", grows and seen > 0.9, seen)
	check("the bones stay", main.actors.has(a.id) and a.back <= 200.0, a.back)
	check("and give nothing more", main.mod.hunt.reach(main.me).get("id", 0) != a.id)
	for kind: String in Species.ALL:
		var parts := Gait.parts(kind)
		for l: Array in parts: for bone: int in l: if bone < 0 or bone > 30: check(kind + " parts", false, parts)
	done()

func sore() -> void:
	await open()
	var a: Actor = main.me
	var b := a.body
	var V := Medical.Vitals
	var fed := {}
	for well: bool in [true, false]:
		var p: Dictionary = Medical.fresh()
		b.pending_effort = 0.0
		b.muscle = 28.0
		b.work = 0.0
		b.energy = 1000.0
		b.protein = 90.0
		b.water = 90.0
		p.adapt.limbs.right_arm = 0.4
		b.effort(60.0)
		check("work costs energy", b.energy < 1000.0)
		V.step(a, p, 1.0, 0.0, 0.0, false, false)
		var hurts: float = p.adapt.sore.right_arm
		check("work leaves it sore", hurts > 0.05 and p.adapt.sore.left_arm < hurts, p.adapt.sore)
		b.pending_effort = 0.0
		var was: float = p.adapt.limbs.right_arm
		for i in 450:
			b.energy = 1000.0 if well else 0.0
			b.protein = 90.0 if well else 0.0
			b.water = 90.0
			b.full = 0.0
			b.step(1.0, false, false)
			V.step(a, p, 1.0 / Body.PACE, 0.0, 0.0, false, false)
		fed[well] = [p.adapt.limbs.right_arm - was, b.muscle - 28.0, p.adapt.sore.right_arm]
	check("fed, it grows back stronger", fed[true][0] > 0.0 and fed[true][1] > 0.0 and fed[true][2] < 0.01, fed)
	check("hungry, it wastes away", fed[false][0] < 0.0 and fed[false][1] < 0.0 and fed[false][2] > fed[true][2], fed)
	var p := main.mod.medical.of(a) as Dictionary
	var strong: float = main.mod.medical.strength(a)
	for k: String in V.LIMBS: p.adapt.sore[k] = 1.0
	check("sore arms are weaker", main.mod.medical.strength(a) < strong)
	done()

func ahead() -> void:
	await open()
	await wait(0.3)
	var push := func(down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_MIDDLE
		e.pressed = down
		e.position = get_viewport().get_visible_rect().size * Vector2(0.95, 0.5)
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	check("the view stays on the player", main.ahead == Vector2.ZERO)
	push.call(true)
	check("middle button looks ahead", main.looking_ahead())
	await wait(2.5)
	check("the view reaches far", main.ahead.length() > 1100.0, main.ahead)
	check("the land is there", main.scenery.shown.has(main.island.chunk_of(main.camera.position)) and main.scenery.shown.has(main.island.chunk_of(main.me.position)))
	push.call(false)
	await wait(2.0)
	check("and comes back", main.ahead.length() < 1.0, main.ahead)
	push.call(true)
	main.mod.build.placing = "wall"
	check("not while building", not main.looking_ahead())
	main.mod.build.placing = ""
	push.call(false)
	done()
