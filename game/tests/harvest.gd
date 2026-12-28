extends "res://tests/bot.gd"
# parts: timber

func timber() -> void:
	await get_tree().process_frame
	main.host_game("Woodsman", 4242)
	main.set_process(false)
	var root: Vector2 = main.me.position + Vector2.RIGHT * 37.0
	var id := Nature.FIRST_SOWN + 99
	var t := {"kind": "tree", "pos": root, "left": 2, "climate": 0.0, "look": 100}
	main.island.remember(id, t)
	main.scenery._place(id)
	var tree: Thing = main.spots[id]
	var hits := []
	tree.landed.connect(func(at: Vector2, _heft: float) -> void: hits.append(at))
	main.tell_all("left", [id, 1, main.me.position, "chop"])
	tree.motion._process(0.06)
	check("a blow rocks the crown away from the axe", tree.art.rotation > 0.01 and tree.position == root and tree.art.visible)
	tree.motion._process(1.6)
	check("the tree comes to rest", tree.art.rotation == 0.0 and not tree.motion.is_processing())

	main.tell_all("left", [id, 0, main.me.position, "chop"])
	main.me.hold = "axe"
	var coop: Coop = main.mod.coop
	var objects: Objects = main.mod.objects
	coop.gathered(main.me, t)
	objects.step(0.01)
	var log_: Dictionary = objects.of("big_log")[0]
	var draw: Coop.Timber = objects.nodes[log_.id]
	check("the log waits for contact", not draw.visible and objects.offer(main.me, log_).is_empty())
	var fall := tree.motion
	fall._process(fall.duration * 0.7)
	check("the crown tips around its root", fall.crown.position == Vector2.ZERO and fall.crown.rotation > 0.5 and hits.is_empty())
	coop.step(fall.duration + 0.05)
	fall._process(fall.duration * 0.3 + 0.05)
	check("the log settles along the fall and can be sawn at the near end", draw.visible and not objects.offer(main.me, log_).is_empty() and Coop.log_point(main.me, log_).distance_to(root) < 5.0)
	fall._process(1.0)
	check("one landing beyond the stump", hits.size() == 1 and hits[0].x > root.x and not fall.is_processing())
	check("only a stump remains", not tree.art.visible and not tree.shadow.visible and fall.radius > 0.0 and not fall.crown)
	var saved := Thing.new()
	saved.felled = main.island.felled(id)
	saved.setup("tree", root, 0, 1)
	add_child(saved)
	check("loading a stump never replays the fall", saved.motion.radius > 0.0 and not saved.motion.is_processing() and not saved.motion.crown)
	coop._saw(main.me, log_)
	draw._process(0.04)
	check("the saw chips the near end", draw.kerf < -20.0 and draw.height.x > 0.0 and draw.height.y == 0.0)
	log_.data.held.append(1)
	objects.changed(log_.id)
	draw._process(0.6)
	check("one bearer lifts one end", draw.height == Vector2(17, 0))
	log_.data.held.append(2)
	objects.changed(log_.id)
	draw._process(0.6)
	check("two bearers lift the whole trunk", draw.height == Vector2(17, 17))
	log_.data.held.clear()
	objects.changed(log_.id)
	for frame in 60: draw._process(1.0 / 60.0)
	check("a dropped log settles on the ground", draw.height == Vector2.ZERO and not draw.is_processing())
	main.tell_all("left", [id, 1])
	check("new growth restores both sprites", tree.art.visible and tree.shadow.visible and tree.motion == null)

	main.tell_all("left", [id, 0, main.me.position, "reach"])
	check("taking the last twig by hand leaves the trunk standing", tree.art.visible and not tree.motion.crown and not main.island.felled(id))
	for kind: String in ["rock", "bush"]:
		var prop := Thing.new()
		prop.setup(kind, root, 2, 3)
		add_child(prop)
		prop.struck(main.me.position, "mine" if kind == "rock" else "pluck", 1)
		prop.change(1)
		var scale_at_rest := prop.art.scale
		prop.motion._process(0.04)
		check(kind + " reacts to the hand", prop.art.rotation > 0.0 if kind == "rock" else prop.art.rotation < 0.0)
		prop.motion._process(1.0)
		check(kind + " settles at the new size", prop.art.scale.is_equal_approx(scale_at_rest) and not prop.motion.is_processing())
		if kind == "bush":
			check("a passing player brushes the plant once", prop.brush(Vector2.RIGHT) and not prop.brush(Vector2.RIGHT))
			prop.motion._process(0.07)
			check("branches part without harvesting", prop.art.rotation > 0.10 and prop.left == 1)
	main.stop()
	await get_tree().process_frame
	print("[timber] failures: ", fails)
	get_tree().quit()
