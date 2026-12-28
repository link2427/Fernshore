extends "res://tests/bot.gd"
# parts: response

func response() -> void:
	await get_tree().process_frame
	for kind: String in ["mirehorn", "nestrobber", "skyrake"]:
		var animal := Actor.new()
		animal.kind = kind
		var rig: String = Species.of(kind).rig
		var foot := 9 if rig == "skyrake" else 7 if Gait.TWO.has(rig) else 3
		var motion := Figure.AnimalMotion.new()
		var p := Pose.of(rig, 0.0, 0.0, 0.0)
		var at: Vector3 = p.j[foot]
		motion.impact(animal, Vector2.LEFT * 35.0, 40.0)
		motion.adjust(animal, p, 0.06, 1.0)
		check(kind + " recoils away from the blow with feet planted", p.j[0].x > 0.01 and p.j[foot].is_equal_approx(at))
		var fast := Figure.AnimalMotion.new()
		fast.impact(animal, Vector2.LEFT * 35.0, 40.0)
		for i in 6: fast.adjust(animal, Pose.of(rig, 0.0, 0.0, 0.0), 0.01, 1.0)
		check(kind + " responds equally at different frame rates", motion.recoil.distance_to(fast.recoil) < 0.00001)
		motion.adjust(animal, Pose.of(rig, 0.0, 0.0, 0.0), 1.8, 1.0)
		check(kind + " settles without moving the actor", motion.recoil == Vector3.ZERO and animal.position == Vector2.ZERO)
		animal.free()

	var a: Actor = main.add_actor(-5, "nestrobber", Vector2.ZERO)
	a._show(0.01)
	var motion := a.figure.motion
	var person := Actor.new()
	person.id = 1
	person.position = Vector2(20, 28)
	person.shown = Pose.full(Pose.person(0.0, 0.0, 0.0))
	main.actors[person.id] = person
	person.hand_action = {"verb": "tame_feed", "id": a.id, "phase": 0.45}
	Figure.AnimalMotion.react(main, person)
	var p := Pose.of(a.figure.rig, 0.0, 0.0, 0.0)
	motion.adjust(a, p, 0.016, a.figure.unit)
	check("the muzzle turns towards the offered food", p.look.z.x > 0.2 and p.open > 0.35)
	person.hand_action = {}
	motion.adjust(a, Pose.of(a.figure.rig, 0.0, 0.0, 0.0), 0.016, a.figure.unit)
	check("an interrupted offer releases the animal", motion.handler == 0)
	person.hand_action = {"verb": "gather", "action": "chop", "target": Vector2(300, 0)}
	Figure.AnimalMotion.react(main, person)
	check("a distant axe has no effect", motion.impulse == Vector3.ZERO)
	person.hand_action.target = Vector2(10, 0)
	Figure.AnimalMotion.react(main, person)
	check("a close chop startles a resting head", motion.impulse.y > 0.0)
	main.actors.erase(person.id)
	person.free()
	main.drop_actor(a.id)
	print("[response] failures: ", fails)
	get_tree().quit()
