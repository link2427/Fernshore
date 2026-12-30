extends "res://tests/bot.gd"
# parts: contact, controls

var origin: Vector2
var tree_id := -1

func clearing() -> void:
	main.host_game("Rowan", 4242)
	calm()
	var nearest := INF
	for id: int in main.island.things.keys():
		var t: Dictionary = main.island.things[id]
		if t.kind != "tree" or not main.spots.has(id) or t.get("solid", 0.0) > 20.0: continue
		var p: Vector2 = t.pos - Vector2(42, 0)
		var d := p.distance_to(main.me.position)
		if d >= nearest or main.island.ground(p) not in [Island.GRASS, Island.FOREST]: continue
		if main.island.near(p, 90.0).size() != 1 or not main.island.walkable(p - Vector2(60, 0)): continue
		nearest = d
		origin = p
		tree_id = id
	check("a clearing beside a tree", tree_id != -1)
	main.me.position = origin
	main.me.goal = origin
	main.camera.position = origin
	main.clock = 0.44
	main.me.bag = {"axe": 1, "berries": 2}
	main.hold("axe")
	await wait(0.4)

func done() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

func contact() -> void:
	await clearing()
	var t: Dictionary = main.island.things[tree_id]
	var stock: int = t.left
	var a: Actor = main.me
	var request := ["gather", tree_id]
	main.ask("use", request)
	check("wind-up with unchanged tree and bag", a.hand_action.get("action") == "chop" and t.left == stock and have("wood") == 0)
	main.ask("use", request)
	main.ask("hit", Vector2.RIGHT * 20)
	await until(func() -> bool: return t.left != stock, 4.0)
	check("one hit, one yield and still recovering", t.left == stock - 1 and have("wood") == 1 and a.hand_action.get("touched", false))
	check("step and turn towards the trunk", a.position.distance_to(t.pos) < 33 and absf(a.view) < 0.18, a.position - t.pos)
	await hands_free()
	main.ask("use", request)
	main.hold("")
	await hands_free()
	check("putting the axe away cancels the chop", t.left == stock - 1 and have("stick") == 1)
	main.ask("use", request)
	a.position = origin - Vector2(65, 0)
	await hands_free()
	check("cannot harvest from beyond reach", t.left == stock - 1 and have("stick") == 1)
	main.ask("use", request)
	check("direct selection respects reach too", a.hand_action.is_empty())
	a.position = origin
	main.ask("use", request)
	main.ask("hunt_dodge")
	await hands_free()
	check("dodge breaks contact", t.left == stock - 1)
	await wait(0.45)
	var objects: Objects = main.mod.objects
	var pile := objects.add("pile", origin + Vector2(0, 24), {"bag": {"stone": 3}, "about": {}})
	main.ask("use", ["object", pile])
	check("loot stays on the ground during the reach", objects.all.has(pile) and not have("stone") and a.hand_action.get("action") == "pickup")
	objects.remove(pile)
	var new_pile := objects.add("pile", origin + Vector2(0, 24), {"bag": {"stone": 4}, "about": {}})
	await hands_free()
	check("a replacement at the same position is untouched", have("stone") == 0 and objects.all.has(new_pile))
	main.ask("use", ["object", new_pile])
	await until(func() -> bool: return a.hand_action.get("touched", false), 2.0)
	check("the stone follows the hand after pickup", a.hand_action.get("item") == "stone" and have("stone") == 4 and not objects.all.has(new_pile))
	await hands_free()
	main.ask("eat", "berries")
	check("food still in hand before the bite", have("berries") == 2 and a.hand_action.get("offering", false))
	await hands_free()
	check("one bite consumed", have("berries") == 1)
	# Two requests accepted on the same tick must not duplicate the loot.
	var friend: Actor = main.add_player(2, "Bryn")
	friend.position = a.position
	friend.goal = a.position
	var shared := objects.add("pile", a.position + Vector2.RIGHT * 12.0, {"bag": {"wood": 5}, "about": {}})
	main.ask("use", ["object", shared])
	main._asked(friend.id, "use", ["object", shared])
	check("both reach for the same pile", a.hand_action.get("id") == shared and friend.hand_action.get("id") == shared)
	await hands_free()
	check("a contested pile is awarded once", have("wood") + friend.bag.get("wood", 0) == 6 and not objects.all.has(shared) and friend.hand_action.is_empty())
	main.drop_actor(friend.id)
	done()

func controls() -> void:
	await clearing()
	var t: Dictionary = main.island.things[tree_id]
	hold_click(t.pos + Vector2.UP * 12.0, true)
	await until(func() -> bool: return have("wood") >= 2, 4.0)
	hold_click(t.pos, false)
	await hands_free()
	check("holding the button gives separate strokes", have("wood") == 2 and t.left == 2, main.me.bag)
	var pile: int = main.mod.objects.add("pile", main.me.position + Vector2(-17, 9), {"bag": {"stone": 2}, "about": {}})
	await wait(0.25)
	# Click the trunk, even though the pile is closer.
	await click(main.hud.game.on_screen(t.pos + Vector2.UP * 12.0))
	await hands_free()
	check("click targets the trunk", have("wood") == 3 and t.left == 1 and not have("stone"), main.me.bag)
	await click(main.hud.game.on_screen(main.mod.objects.all[pile].pos))
	await hands_free()
	check("click picks up the pile", have("stone") == 2 and not main.mod.objects.all.has(pile))
	main.mod.craft.of(main.me).facts.axe = {"wear": 0.9999}
	await use_hands("use", ["gather", tree_id])
	check("the last blow still fells the tree when the axe breaks", have("axe") == 0 and main.island.felled(tree_id) and main.mod.objects.of("big_log").size() == 1)
	var slot: int = main.number
	main.stop()
	await get_tree().process_frame
	main.host_game("Rowan", 0, slot)
	check("reopening mid-fall restores one stump and one usable log", main.island.felled(tree_id) and not main.spots[tree_id].art.visible and main.mod.objects.of("big_log").size() == 1 and main.mod.coop.falling.is_empty())
	await wait(0.4)
	var log_: Dictionary = main.mod.objects.of("big_log")[0]
	await click(main.hud.game.on_screen(log_.pos))
	await hands_free()
	check("clicking the fallen trunk works the near end", log_.data.left == 7 and log_.data.get("kerf", 0.0) < -20.0 and have("wood") == 5)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = get_viewport().get_screen_transform() * (main.hud.game.on_screen(log_.pos) * main.hud.scale.x)
	mouse.global_position = mouse.position
	mouse.pressed = true
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	await until(func() -> bool: return log_.data.left <= 5, 3.0)
	var up := mouse.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await hands_free()
	check("holding the mouse saws twice and releasing stops it", log_.data.left == 5 and have("wood") == 7)
	done()

## Visual check with --fixed-fps 30 -- --bot=hands:demo. Frames go in the test island folder.
func demo() -> void:
	await clearing()
	DirAccess.make_dir_recursive_absolute(Saves.dir)
	var a: Actor = main.me
	main.mod.sky.force({"rain": 0.0, "fog": 0.0})
	main.hold("")
	a.bag.erase("axe")
	a.position = origin - Vector2(58, 0)
	a.goal = a.position
	a.aim = 0.0
	main.camera.position = a.position + Vector2.UP * 20
	main.camera.zoom = Vector2.ONE * 5.0
	var pile: int = main.mod.objects.add("pile", a.position + Vector2(36, 6), {"bag": {"axe": 1}, "about": {}})
	await wait(0.7)
	for i in 247:
		match i:
			12: main.ask("use", ["object", pile])
			42: main.hold("axe")
			50: press(KEY_D, true)
			70: press(KEY_D, false)
			82, 111, 135, 159: hold_click(main.island.things[tree_id].pos, true)
			83, 112, 136, 160: hold_click(main.island.things[tree_id].pos, false)
			217: main.ask("eat", "berries")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(Saves.dir.path_join("hands_%03d.png" % i))
	check("picked up the axe and felled the tree", have("axe") == 1 and have("wood") == 4, a.bag)
	done()
