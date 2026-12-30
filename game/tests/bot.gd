extends Node
# parts: host+join, save1+friend1>save2+friend2, body, world, travel, apart1+apart2
## Plays by itself to test the game:  godot --path game -- --bot=host   (or join, or look)

var part := ""
var main: Node2D
var fails := 0

func _ready() -> void:
	call(part)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func check(what: String, ok: bool, more: Variant = "") -> void:
	if not ok: fails += 1
	print("[%s] %s  %s  %s" % [part, "ok  " if ok else "FAIL", what, more])

func until(test: Callable, limit := 8.0) -> bool:
	while limit > 0.0:
		if test.call(): return true
		await wait(0.1)
		limit -= 0.1
	return false

func have(item: String) -> int:
	return main.me.bag.get(item, 0)

func stand(p: Vector2) -> void:
	main.me.position = p
	main.me.goal = p
	await wait(0.6)      # let the other computer catch up

## Wait for the follow-through too, so the next request is a distinct stroke.
func hands_free() -> void:
	var finished := await until(func() -> bool: return not main.me or main.me.hand_action.is_empty(), 20.0)      # butchering by hand is slow work
	if not finished: check("hands finish the action", false, main.me.hand_action)

func use_hands(what := "use", data: Variant = null) -> void:
	main.ask(what, data)
	if not main.hosting:      # the host starts the action, unless someone else took it first
		await until(func() -> bool: return not main.me or not main.me.hand_action.is_empty(), 0.6)
	await hands_free()

## Walks up to the closest thing of a kind and gathers until there are n of the item
func gather(kind: String, item: String, n: int) -> void:
	for tries in 25:
		if have(item) >= n: return
		var best := -1
		var near := INF
		for id: int in main.island.things:
			var t: Dictionary = main.island.things[id]
			var d: float = t.pos.distance_to(main.me.position)
			if t.kind == kind and t.left > 0 and d < near:
				near = d
				best = id
		if best < 0: return
		await stand(main.island.slide(main.island.things[best].pos + Vector2(0, 24), Vector2(0, 1)))
		for stroke in main.island.things[best].left:
			if main.island.things[best].left <= 0 or have(item) >= n: break
			await use_hands("use", ["gather", best])

func calm() -> void:      # no predators while other things are being tested
	for a: Actor in main.actors.values():
		if a.kind not in ["player", "fernback"]: main.drop_actor(a.id)
	main.animals.refill = 9999.0

func common() -> void:
	await gather("tree", "stick", 9)
	await gather("rock", "stone", 5)
	await gather("tuft", "fibre", 6)
	check("gathered sticks, stone, fibre", have("stick") >= 9 and have("stone") >= 5 and have("fibre") >= 6, main.me.bag)
	for r: String in ["axe", "spear", "campfire"]:
		main.ask("make", r)
		await wait(0.5)
	check("made axe and spear", have("axe") == 1 and have("spear") == 1, main.me.bag)
	main.hold("axe")
	await wait(0.3)
	await gather("tree", "wood", 2)
	check("axe gives wood", have("wood") >= 2, have("wood"))

func host() -> void:
	main.host_game("Hosty", 4242)
	calm()
	# This test exercises replication inside the guest's view. The roaming
	# herd sometimes starts with only two animals in that area.
	var nearby: Array = main.actors.values().filter(func(a: Actor) -> bool:
		return a.kind == "fernback" and a.position.distance_to(main.me.position) < 500.0)
	for i in range(nearby.size(), 3):
		var p: Vector2 = main.island.land_near(main.animals.rng, main.me.position, 180.0, 380.0)
		main.animals.make("fernback", p)
	check("world", main.island is World and main.island.things.size() > 400, "%d things near the start" % main.island.things.size())
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 25.0))
	await common()
	check("campfire burning", main.fires.values().any(func(f: Thing) -> bool: return f.fuel > 100.0))
	check("friend made one too", await until(func() -> bool: return main.fires.size() == 2, 20.0), main.fires.size())
	check("friend's axe is seen", await until(func() -> bool: return main.players()[1].hold == "axe", 20.0))
	# hunting: the fernback nearest to the friend, who only sees what is near
	var herd: Array = main.actors.values().filter(func(x: Actor) -> bool: return x.kind == "fernback")
	var by: Vector2 = main.players()[1].position
	herd.sort_custom(func(x: Actor, y: Actor) -> bool: return x.position.distance_to(by) < y.position.distance_to(by))
	var a: Actor = herd[0]
	main.hold("spear")
	await wait(0.6)
	for i in 12:
		if a.dead: break
		main.me.position = a.position + Vector2(-30, 0)
		main.swing_at(Vector2(30, 0))
		await wait(.55)
	check("spear kills a fernback", a.dead, a.hp)
	await stand(a.position)
	await use_hands()
	check("meat taken", have("raw_meat") == 1, main.me.bag)
	await stand(main.fires.values()[0].position + Vector2(0, 26))
	await use_hands()
	check("camp panel opens", main.hud.open == "cook")
	main.ask("food_cook", ["fire", {"raw_meat": 1}])
	main.hud.close_screen()
	check("meat cooked", have("cooked_meat") == 1, main.me.bag)
	main.me.body.full = 0.0
	await use_hands("eat", "cooked_meat")
	check("cooked meat fills the stomach", main.me.body.full > 15.0 and main.me.body.gut_cal > 400.0, main.me.body.full)
	var q: Vector3 = main.island.pond_near(main.me.position)
	main.me.body.water = 30.0
	for i in 60:      # step out of the pond until standing on its edge
		var p := Vector2(q.x, q.y + i * 4.0)
		if main.island.walkable(p):
			await stand(p)
			break
	await use_hands()
	check("drinking", main.me.body.water > 45.0, main.me.body.water)
	# a predator against somebody away from fire, at night
	main.clock = 0.98
	await wait(0.3)
	check("it is dark", main.dark() > 0.95 and main.tint.color.r < 0.25, main.dark())
	main.me.hp = 30.0
	var d: Actor = main.add_actor(-900, "duskrunner", main.me.position + Vector2(150, 40))
	d.meat = 2
	d.mind = main.animals.fresh_mind(99.0)
	check("duskrunner attacks", await until(func() -> bool: return main.me.hp < 25.0, 12.0), main.me.hp)
	check("and brings me down", await until(func() -> bool: return main.me.dead or main.mod.coop.is_down(main.me), 20.0), main.me.hp)
	if main.mod.coop.is_down(main.me):
		main.mod.coop.downed[main.me.id] = 0.05
		await until(func() -> bool: return main.me.dead, 2.0)
	check("then I am dead", main.me.dead)
	check("tools are kept", have("axe") == 1 and have("stick") == 0, main.me.bag)
	check("back at the campfire", await until(func() -> bool: return not main.me.dead and main.me.position.distance_to(main.me.camp) < 80.0, 10.0))
	# fire keeps it away
	var fire: Thing = main.fires.values()[0]
	fire.fuel = 300.0
	await stand(fire.position + Vector2(0, 30))
	main.mod.medical.people.erase(1)      # nothing bleeds from before
	main.me.hp = 100.0
	d.position = fire.position + Vector2(230, 0)
	d.goal = d.position
	var close := INF
	for i in 60:
		close = minf(close, d.position.distance_to(fire.position))
		await wait(0.1)
	check("fire keeps it away", close > 110.0 and main.me.hp > 95.0, "closest %d" % close)
	main.clock = 0.4
	check("friend left cleanly", await until(func() -> bool: return main.players().size() == 1, 30.0))
	check("their things are kept", main.left_behind.size() == 1 and main.left_behind.values()[0].bag.has("axe"), main.left_behind)
	check("friend came back with them", await until(func() -> bool: return main.players().size() == 2 and main.players()[1].bag.has("axe"), 20.0))
	await wait(3.0)
	main.stop()
	await wait(1.0)
	Saves.erase(main.number)
	print("[host] failures: ", fails)
	get_tree().quit()

func join() -> void:
	await wait(3.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	check("same island", main.world_seed == 4242 and main.island.things.size() > 400, main.island.things.size())
	check("sees host and animals", await until(func() -> bool:
		return main.actors.has(1) and main.actors.values().filter(func(a: Actor) -> bool: return a.kind == "fernback").size() >= 3), main.actors.size())
	await common()
	check("sees both campfires", await until(func() -> bool: return main.fires.size() == 2, 20.0), main.fires.size())
	check("sees gathered things as gone", main.island.things.values().any(func(t: Dictionary) -> bool: return t.left == 0))
	var host_player: Actor = main.actors[1]
	check("sees a dead fernback", await until(func() -> bool: return main.actors.values().any(func(a: Actor) -> bool: return a.kind == "fernback" and a.dead), 25.0))
	check("sees the night", await until(func() -> bool: return main.dark() > 0.9, 25.0))
	check("sees the host die", await until(func() -> bool: return host_player.dead, 25.0))
	check("sees the host return", await until(func() -> bool: return not host_player.dead, 12.0))
	check("sees day again", await until(func() -> bool: return main.dark() < 0.1, 30.0))
	main.stop()
	await wait(2.0)
	main.join_game("Buddy", "127.0.0.1")
	check("joined again with my things", await until(func() -> bool: return main.playing and have("axe") == 1, 15.0))
	check("told when the host closes", await until(func() -> bool: return not main.playing, 25.0), main.hud.status.text)
	print("[join] failures: ", fails)
	get_tree().quit()

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://%s.png" % n)

func look() -> void:
	await wait(0.5)
	await shot("menu")
	main.host_game("Hosty", 4242)
	calm()
	await wait(1.0)
	await shot("beach")
	var trees: Array = main.island.things.values().filter(func(t: Dictionary) -> bool: return t.kind == "tree")
	main.me.bag = {"stick": 9, "stone": 6, "fibre": 6, "berries": 4, "raw_meat": 2, "axe": 1, "spear": 1, "torch": 1}
	main.hold("spear")
	var spot: Vector2 = trees[5].pos + Vector2(50, 50)
	for i in 400:      # an open bit of land near trees
		var p: Vector2 = main.island.land_near(main.animals.rng, main.island.start, 100.0, 1400.0)
		if main.island.ground(p) == Island.GRASS and main.island.near(p, 70.0).is_empty() and main.island.near(p, 260.0).size() > 8: spot = p
	main.me.position = spot
	var f: Actor = main.add_player(77, "Buddy")
	f.position = spot + Vector2(40, 34)
	f.goal = f.position
	f.hold = "axe"
	for k: Array in [["fernback", Vector2(130, 30)], ["duskrunner", Vector2(-190, -40)]]:
		var a: Actor = main.add_actor(-800 - main.actors.size(), k[0], spot + k[1])
		a.mind = main.animals.fresh_mind(99.0)
	main.animals.main = main
	main.hud.toggle_screen("craft")
	main.camera.position = spot
	await wait(0.25)
	await shot("day")
	main.hud.close_screen()
	main.hud.toggle_body()
	main.me.body.muscle = 42.0
	f.body.fat = 30.0
	main.camera.zoom = Vector2(2, 2)
	await wait(0.2)
	await shot("body")
	main.camera.zoom = Vector2.ONE * main.ZOOM
	main.hud.toggle_body()
	main.tell_all("fire", [1, spot + Vector2(40, 20), 200.0])
	main.hold("torch")
	main.clock = 0.99
	await wait(0.8)
	await shot("night")
	main.camera.zoom = Vector2(0.35, 0.35)
	main.clock = 0.5
	await wait(0.3)
	var n := 0
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 2000:
		await get_tree().process_frame
		n += 1
	await shot("map")
	main.camera.zoom = Vector2.ONE * main.ZOOM
	await wait(0.3)
	t = Time.get_ticks_msec()
	var m := 0
	while Time.get_ticks_msec() - t < 2000:
		await get_tree().process_frame
		m += 1
	print("[look] frames a second: normal view ", m / 2, ", whole map ", n / 2, "  errors ", fails)
	get_tree().quit()

func press(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)

func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = get_viewport().get_screen_transform() * (at * main.hud.scale.x)
		e.global_position = e.position
		e.pressed = down
		Input.parse_input_event(e)      # both at once, so the real mouse cannot get in between
	Input.flush_buffered_events()
	await wait(0.2)

## The left button down on a place in the land, or up again
func hold_click(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = get_viewport().get_screen_transform() * (main.hud.game.on_screen(p) * main.hud.scale.x)
	e.global_position = e.position
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func button(text: String, from: Node) -> Button:
	for b: Button in from.find_children("*", "Button", true, false):
		if (b.title.text if b is UIRow else b.text).begins_with(text) and b.is_visible_in_tree(): return b
	return null

## The same things with real keys and clicks
func keys() -> void:
	await wait(0.5)
	await click(button("New world", main.hud).get_global_rect().get_center())
	await click(button("Create", main.hud).get_global_rect().get_center())
	check("a new island from the menu", await until(func() -> bool: return main.playing, 10.0))
	calm()
	var spot: Vector2 = main.me.position
	for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:      # at least two ways are open on any beach
		press(k, true)
		await wait(0.5)
		press(k, false)
		if k == KEY_W: check("walking moves you", main.me.position.distance_to(spot) > 5.0 or not main.island.walkable(spot + Vector2(0, -12)), main.me.position - spot)
	var tree: Dictionary = main.island.things.values().filter(func(t: Dictionary) -> bool: return t.kind == "tree")[0]
	await stand(tree.pos + Vector2(0, 24))
	hold_click(tree.pos + Vector2.UP * 8.0, true)
	await until(func() -> bool: return have("stick") >= 3, 4.0)
	hold_click(tree.pos, false)
	await hands_free()
	check("holding the button gathers", have("stick") >= 3, main.me.bag)
	main.me.bag.merge({"stone": 1, "fibre": 1, "berries": 2})
	press(KEY_C, true)
	press(KEY_C, false)
	await wait(0.3)
	check("C opens crafting", main.hud.open == "craft")
	main.mod.craft.craft_screen.focus_recipe("axe")
	await wait(0.6)
	await click(button("Make", main.mod.craft.craft_screen.side).get_global_rect().get_center())
	await wait(0.3)
	check("click makes the axe", have("axe") == 1 and main.me.hold == "axe", main.me.bag)
	main.hud.game.pin({"item": "berries"}, 0)
	press(KEY_1,true)
	press(KEY_1,false)
	await wait(.1)
	check("crafting protects the quick slots", have("berries") == 2)
	press(KEY_ESCAPE, true)
	press(KEY_ESCAPE, false)
	await wait(.18)
	press(KEY_Q, true)
	press(KEY_Q, false)
	await wait(0.2)
	check("Q puts it away", main.me.hold == "")
	press(KEY_1, true)
	press(KEY_1, false)
	Input.flush_buffered_events()
	await hands_free()
	check("1 eats berries", have("berries") == 1 and main.me.body.full > 5.0, main.me.body.full)
	press(KEY_ESCAPE, true)
	press(KEY_ESCAPE, false)
	await wait(0.3)
	check("Esc opens the menu", main.hud.pause.visible)
	await click(button("Leave", main.hud).get_global_rect().get_center())
	await wait(0.4)
	check("leaving goes back to the start", main.hud.menu.visible and not main.playing)
	await click(button("New world", main.hud).get_global_rect().get_center())
	await click(button("Create", main.hud).get_global_rect().get_center())
	check("and a second island works", await until(func() -> bool: return main.playing, 10.0) and main.me.bag.is_empty())
	print("[keys] failures: ", fails)
	main.stop()
	get_tree().quit(fails)

## What the island looks like, to compare before and after
func facts() -> Dictionary:
	var gone := {}
	for id: int in main.island.changed: gone[id] = main.island.changed[id][0]
	var fires := []
	for f: Thing in main.fires.values(): fires.append(f.position.round())
	var beasts := []
	for a: Actor in main.actors.values():
		if a.kind != "player": beasts.append([a.kind, a.dead, roundi(a.hp)])
	beasts.sort()
	var people := {}
	for a: Actor in main.players(): people[a.title] = [a.bag.duplicate(), a.position.round()]
	for w: String in main.left_behind: people[main.left_behind[w].title] = [main.left_behind[w].bag, main.left_behind[w].at.round()]
	return {"seed": main.world_seed, "days": main.days, "gone": gone, "fires": fires, "beasts": beasts, "people": people}

func compare(was: Dictionary) -> void:
	var now := facts()
	for k: String in was: check("same " + k, now[k] == was[k], "" if now[k] == was[k] else "%s  /  %s" % [was[k], now[k]])

## First run: host, let the friend settle in, then close the window like a person would
func save1() -> void:
	for i in Saves.all(): Saves.erase(i.n)
	main.host_game("Hosty", 777)
	calm()
	check("saved at once", Saves.all().size() == 1)
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 25.0))
	await common()
	var f: Actor = main.actors.values().filter(func(x: Actor) -> bool: return x.kind == "fernback")[0]
	main.animals.hurt(f, 99.0, main.me)
	main.days = 4
	main.clock = 0.62
	check("friend is ready", await until(func() -> bool: return main.players()[1].hold == "axe" and main.players()[1].bag.get("wood", 0) >= 2, 30.0))
	await wait(2.0)
	for a: Actor in main.actors.values(): a.set_meta("still", true)
	main.set_process(false)
	# One that grew from seed to its full size: it must not come back as a seedling
	var grown: int = Island.FIRST_SOWN + 5000
	main.island.sow(grown, "bush", main.me.position + Vector2(60, 0), 0.0)
	main.island.set_left(grown, Items.THINGS.bush.left)
	var was := facts()
	was["clock"] = main.clock
	var out := FileAccess.open("user://test_islands/expected", FileAccess.WRITE)
	out.store_var(was)
	out.close()
	print("[save1] failures: ", fails)
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()

## Second run: a new start of the game, using the button in the menu
func save2() -> void:
	await wait(0.6)
	var f := FileAccess.open("user://test_islands/expected", FileAccess.READ)
	var was: Dictionary = f.get_var()
	f.close()
	var clock: float = was.clock
	was.erase("clock")
	check("shown in the menu", button("Continue", main.hud) != null and Saves.all()[0].days == 4 and Saves.all()[0].friends == ["Buddy"], Saves.all())
	if DisplayServer.get_name() != "headless": await shot("menu_saved")
	main.hud.name_box.text = "Hosty"
	# Compare the save before the first simulation tick can change the island.
	main.set_process(false)
	await click(button("Continue", main.hud).get_global_rect().get_center())
	check("opens", await until(func() -> bool: return main.playing, 10.0))
	compare(was)
	check("same time of day", absf(main.clock - clock) < 0.01, main.clock)
	check("holds the axe", main.me.hold == "axe")
	main.set_process(true)
	check("friend is back", await until(func() -> bool: return main.players().size() == 2, 25.0))
	var a: Actor = main.players()[1]
	check("friend has their things and place", a.title == "Buddy" and a.bag == was.people.Buddy[0] and a.position.distance_to(was.people.Buddy[1]) < 60.0, a.bag)
	check("game goes on", await until(func() -> bool: return main.me.body.water < 99.5, 5.0))
	await wait(3.0)
	# damaged file: the spare is used
	main.stop()
	var path := Saves.path(1)
	var cut := FileAccess.get_file_as_bytes(path).slice(0, 200)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(cut)
	f.close()
	check("a damaged save falls back to the spare", Saves.read(1).get("days", 0) == 4)
	main.host_game("Hosty", 0, 1)
	check("and it opens", main.playing and have("axe") == 1, main.me.bag if main.me else "")
	main.stop()
	check("then the save is whole again", not Saves._read(path).is_empty())
	main.host_game("Hosty", 5)
	main.stop()
	check("a second island gets its own save", Saves.all().size() == 2 and Saves.read(1).seed == 777 and Saves.read(2).seed == 5)
	await wait(0.3)
	await click(button("Worlds", main.hud).get_global_rect().get_center())
	await click(button("Delete", main.hud).get_global_rect().get_center())      # the newest is on top
	var x := button("Delete for good", main.hud)
	check("delete asks first", x != null and Saves.all().size() == 2)
	await click(x.get_global_rect().get_center())
	check("then deletes only that one", Saves.all().size() == 1 and Saves.all()[0].n == 1)
	Saves.erase(1)
	print("[save2] failures: ", fails)
	get_tree().quit()

func friend1() -> void:
	await wait(4.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	await common()
	check("told when the host closes", await until(func() -> bool: return not main.playing, 50.0))
	print("[friend1] failures: ", fails)
	get_tree().quit()

func friend2() -> void:
	await wait(5.0)
	main.join_game("Buddy", "127.0.0.1")
	check("back with my axe", await until(func() -> bool: return main.playing and have("axe") == 1, 15.0))
	check("day 4 and both fires", main.days == 4 and main.fires.size() == 2, [main.days, main.fires.size()])
	check("told when the host closes", await until(func() -> bool: return not main.playing, 30.0))
	print("[friend2] failures: ", fails)
	get_tree().quit()

func erase() -> void:
	for i in Saves.all(): Saves.erase(i.n)
	for s: int in [11, 12]:
		main.host_game("Hosty", s)
		main.stop()
		await wait(1.1)
	await click(button("Worlds", main.hud).get_global_rect().get_center())
	await click(button("Delete", main.hud).get_global_rect().get_center())
	await shot("erase0")
	check("delete asks first", Saves.all().size() == 2)
	await click(button("Delete for good", main.hud).get_global_rect().get_center())
	check("then deletes only that one", Saves.all().size() == 1 and Saves.all()[0].n == 1, Saves.all())
	Saves.erase(1)
	print("[erase] failures: ", fails)
	get_tree().quit()

## Lives many days in a moment, to see whether the numbers make sense
func live(days: float, meals: Array, busy: float, from: Body = null) -> Body:
	var b := from if from else Body.new()
	var t := 0.0
	var next := 0.0
	while t < days * Body.DAY:
		if meals.size() > 0 and t >= next:
			next += Body.DAY / meals.size()
			var v: Array = Items.FOOD[meals[int(t / Body.DAY * meals.size() + 0.01) % meals.size()]]
			if b.can_eat(v[3]): b.eat(v[0], v[1], v[2], v[3])
		if b.water < 50.0: b.water = 100.0
		var phase := fmod(t, 60.0) / 60.0
		b.step(0.1, phase < 0.5, phase < busy * 0.4)
		if fmod(t, 1.0) < 0.1 and phase < busy: b.effort(1.0)
		t += 0.1
	return b

func say(b: Body) -> String:
	return "energy %d protein %d fat %.1f muscle %.1f | hits %d%% speed %d%% stamina %d%% | %s" % [b.energy, b.protein, b.fat, b.muscle, b.strength() * 100, b.speed() * 100, b.stamina(), ", ".join(b.news())]

func body() -> void:
	await wait(0.1)
	var meat := ["cooked_meat", "cooked_meat", "cooked_meat"]
	var good := live(5, meat + ["berries", "berries"], 0.5)
	check("active with meat: gains muscle", good.muscle > 31.0, say(good))
	var lazy := live(5, meat + meat, 0.0)
	check("lazy and overeating: gains fat, not muscle", lazy.fat > 11.0 and lazy.muscle <= 28.0, say(lazy))
	var veg: Array = []
	for i in 14: veg.append("berries")
	var berry := live(5, veg, 0.5)
	check("only berries: loses muscle", berry.muscle < 26.0 and berry.energy > 0.0, say(berry))
	var none := live(1, [], 0.2)
	check("a day without food: low, still alive", none.fat < 9.0 and none.energy < Body.HUNGRY and not none.starving(), say(none))
	var long := live(3, [], 0.2)
	check("three days without food: starving", long.starving() and long.muscle < 28.0, say(long))
	var weak := long.muscle
	var back := live(5, meat + ["berries", "berries"], 0.3, long)
	check("can recover from it", back.energy > 300.0 and back.muscle > weak + 2.0, say(back))
	var fit := live(25, meat + meat, 0.6)
	check("a long time: strong, within limits", fit.muscle > 36.0 and fit.muscle <= 48.0, say(fit))
	var c := Body.new()
	c.unpack(good.pack())
	check("saves and loads", absf(c.muscle - good.muscle) < 0.01 and absf(c.energy - good.energy) < 0.01)
	# an island from version 0.2 still opens
	main.host_game("Hosty", 9)
	var n: int = main.number
	main.stop()
	var d := Saves.read(n)
	d.host.erase("body")
	d.host.erase("camp")
	d.erase("world")
	d.things = [[5, 0, 50.0], [9, 1, 0.0]]
	d.host.at = Vector2(100, 100)
	d.host.merge({"food": 50.0, "water": 40.0})
	Saves.write(n, d)
	main.host_game("Hosty", 0, n)
	check("0.2 island opens", main.playing and absf(main.me.body.energy - 600.0) < 5.0 and absf(main.me.body.water - 40.0) < 1.0)
	check("on its own small island", not main.island is World and main.island.things.size() > 600 and main.island.things[5].left == 0 and main.island.things[9].left == 1, main.island.things.size())
	main.clock = 0.5      # plants need light, and every patch of land gets its turn
	check("things grow back there", await until(func() -> bool:
		if main.island.changed.has(5): main.island.changed[5][1] = 0.0
		return main.island.things[5].left > 0, 15.0))
	# running uses breath
	main.me.wind = 10.0
	main.set_process(false)
	for i in 40: main.walk(Vector2(0.01, 0) if i < 0 else Vector2(0.2, 0), true, 0.05)
	check("out of breath stops running", main.me.winded and not main.me.running, main.me.wind)
	for i in 100: main.walk(Vector2.ZERO, false, 0.05)
	check("resting brings it back", not main.me.winded and main.me.wind > 50.0, main.me.wind)
	main.set_process(true)
	main.stop()
	Saves.erase(n)
	print("[body] failures: ", fails)
	get_tree().quit()

## Several whole worlds seen from far away: are they different, connected and well watered?
func world() -> void:
	await wait(0.1)
	var jobs := {}
	var out := {}
	var lock := Mutex.new()
	for s: int in [4242, 777, 31337, 90210]:
		jobs[s] = WorkerThreadPool.add_task(func() -> void:
			var r := survey(s)
			lock.lock()
			out[s] = r
			lock.unlock())
	var all := Image.create(1000, 1000, false, Image.FORMAT_RGB8)
	var n := 0
	for s: int in jobs:
		while not WorkerThreadPool.is_task_completed(jobs[s]): await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(jobs[s])
		var r: Dictionary = out[s]
		check("seed %d" % s, r.reach > 0.80 and r.pond < 1500.0 and r.start.length() > 40000.0, "%d%% of the land can be walked to, first pond %d m away, start %s, land %d km2, climates %s" % [r.reach * 100, r.pond / Art.M, r.start.round(), r.km2, r.mix])
		all.blit_rect(r.image, Rect2i(0, 0, 500, 500), Vector2i(n % 2, n / 2) * 500)
		n += 1
	all.save_png("user://worlds.png")
	print("[world] failures: ", fails)
	get_tree().quit()

func survey(s: int) -> Dictionary:
	var w := World.new(s)
	var img := Image.create(500, 500, false, Image.FORMAT_RGB8)
	var step := w.edge * 2.0 / 500
	var open := {}
	var mix := {"cold": 0, "mild": 0, "dry": 0}
	for y in 500:
		for x in 500:
			var p := Vector2(x + 0.5, y + 0.5) * step - Vector2.ONE * w.edge
			var h := w.height(p)
			var c := Color(0.05, 0.17, 0.26).lerp(Color(0.10, 0.38, 0.42), clampf(h * 1.2 + 1.0, 0.0, 1.0)) if h < 0.0 else Color(0.75, 0.66, 0.48)
			if h >= 0.0:
				open[Vector2i(x, y)] = true
				var t := w.climate(p)
				mix["cold" if t > 0.38 else "dry" if t < -0.25 else "mild"] += 1
				if h > 0.09:
					c = Color(0.16, 0.24, 0.10) if w.wood(p) > 0.08 else Color(0.36, 0.42, 0.18)
					if t < -0.25: c = c.lerp(Color(0.66, 0.56, 0.26), 0.6)
					if t > 0.38: c = c.lerp(Color(0.92, 0.95, 1.0), 0.75)
				if absf(w.rivers.get_noise_2dv(p)) < 0.02: c = Color(0.15, 0.40, 0.52)
			img.set_pixel(x, y, c)
	var at := Vector2i(((w.start + Vector2.ONE * w.edge) / step).floor())
	var todo: Array[Vector2i] = []
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if open.has(at + Vector2i(dx, dy)): todo.append(at + Vector2i(dx, dy))
	var been := {}
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		if been.has(q) or not open.has(q): continue
		been[q] = true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]: todo.append(q + d)
	img.fill_rect(Rect2i(at - Vector2i(3, 3), Vector2i(7, 7)), Color.RED)
	var q3 := w.pond_near(w.start)
	return {"image": img, "reach": been.size() / float(open.size()), "pond": w.start.distance_to(Vector2(q3.x, q3.y)), "start": w.start, "km2": open.size() * pow(step / Art.M / 1000.0, 2.0), "mix": mix}

## Runs a long way and watches for hitches; takes a picture in every kind of land
func travel() -> void:
	main.host_game("Hosty", 4242)
	calm()
	main.set_process(true)
	await wait(1.0)
	check("chunks fit together in any order", same_twice())
	var from: Vector2 = main.me.position
	var worst := 0
	var slow := 0
	var frames := 0
	var last := Time.get_ticks_usec()
	var way := -from.normalized()
	for k in 1500:      # five times running speed
		main.me.position += way * 1000.0 * get_process_delta_time()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if k > 5:
			worst = maxi(worst, now - last)
			if now - last > 30000: slow += 1
			frames += 1
		last = now
		if k % 100 == 0: main.camera.position = main.me.position
	var view: Rect2i = main.scenery.around(main.me.position, Vector2.ZERO)
	var there := true
	for x in range(view.position.x, view.end.x):
		for y in range(view.position.y, view.end.y): there = there and main.scenery.shown.has(Vector2i(x, y))
	check("land is ready where you arrive", there)
	check("smooth", slow <= 5, "%d frames, worst %d ms, slower than 30 ms: %d, went %d m" % [frames, worst / 1000, slow, main.me.position.distance_to(from) / Art.M])
	check("old land is let go", main.scenery.shown.size() < 60 and main.spots.size() < 4500, [main.scenery.shown.size(), main.spots.size(), get_tree().get_node_count()])
	main.animals.refill = 0.0
	check("animals live here too", await until(func() -> bool: return main.animals.count("fernback", main.me.position) > 5, 10.0))
	main.island.forget([main.me.position])
	check("far land is forgotten", main.island.known.size() < 160, main.island.known.size())
	calm()
	if DisplayServer.get_name() != "headless":
		var w: World = main.island
		for want: Array in [["snow", func(p: Vector2) -> bool: return w.climate(p) > 0.5 and w.wood(p) > 0.0], ["dry", func(p: Vector2) -> bool: return w.climate(p) < -0.45], ["river", func(p: Vector2) -> bool: return absf(w.climate(p)) < 0.2 and w.river(p) > 0.2], ["rock", func(p: Vector2) -> bool: return w.height(p) > 0.70 and w.climate(p) < 0.2], ["forest", func(p: Vector2) -> bool: return w.wood(p) > 0.45 and absf(w.climate(p)) < 0.15]]:
			for i in 60000:
				var p: Vector2 = Vector2.from_angle(main.animals.rng.randf() * TAU) * main.animals.rng.randf() * World.REACH * 0.85
				if w.height(p) < 0.12 or not want[1].call(p): continue
				main.me.position = w.slide(p, Vector2(1, 0))
				main.camera.position = main.me.position
				main.scenery.fill(main.me.position)
				await wait(0.3)
				await shot("land_" + want[0])
				break
	main.stop()
	Saves.erase(main.number)
	print("[travel] failures: ", fails)
	get_tree().quit()

func same_twice() -> bool:
	var a := World.new(55)
	var b := World.new(55)
	var spot := a.start
	var list: Array[Vector2i] = []
	for x in range(-2, 3):
		for y in range(-2, 3): list.append(a.chunk_of(spot) + Vector2i(x, y))
	for c in list: a.need(c)
	list.reverse()
	for c in list: b.need(c)
	if a.things.size() != b.things.size() or a.things.size() < 100: return false
	for id: int in a.things:
		if not b.things.has(id) or a.things[id].pos != b.things[id].pos: return false
	return true

## Two players kilometres apart, then together again
func apart1() -> void:
	main.host_game("Hosty", 4242)
	calm()
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 15.0))
	var f: Actor = main.players()[1]
	check("friend starts beside me", f.position.distance_to(main.me.position) < 80.0)
	main.animals.refill = 0.0
	check("friend is far away", await until(func() -> bool: return f.position.distance_to(main.me.position) > 30000.0, 15.0), main.ways())
	var around := func(p: Vector2) -> int: return main.actors.values().filter(func(a: Actor) -> bool: return a.kind != "player" and not a.dead and a.position.distance_to(p) < Animals.GONE).size()
	var both := func() -> Array: return [around.call(f.position), around.call(main.me.position)]
	check("animals around both", await until(func() -> bool: return both.call().min() >= 5, 14.0), both.call())      # how many live there is up to the land
	check("friend gathers there", await until(func() -> bool: return f.bag.get("stick", 0) >= 4, 15.0), f.bag)
	var used: Array = main.island.changed.keys()
	main.scenery.waiting.clear()
	main.me.position = f.position + Vector2(30, 0)
	main.scenery.fill(main.me.position)
	await wait(1.0)
	check("I find the tree they emptied", used.any(func(id: int) -> bool: return main.spots.has(id) and main.spots[id].left == 0))
	await wait(2.0)
	main.stop()
	Saves.erase(main.number)
	print("[apart1] failures: ", fails)
	get_tree().quit()

func apart2() -> void:
	await wait(2.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 12.0))
	await wait(1.0)
	var p: Vector2 = main.island.land_near(main.animals.rng if main.animals else RandomNumberGenerator.new(), main.island.start * 0.4, 0.0, 3000.0)
	main.me.position = p
	main.scenery.fill(p)
	check("sees animals there", await until(func() -> bool: return main.actors.size() > 4, 15.0), main.actors.size())
	for i in range(20):
		main.island.need(main.island.chunk_of(p) + Vector2i(i % 5 - 2, i / 5 - 2))
	await gather("tree", "stick", 4)
	check("gathers there", have("stick") >= 4, main.me.bag)
	check("sees the host arrive", await until(func() -> bool: return main.actors[1].position.distance_to(main.me.position) < 200.0, 20.0))
	print("[apart2] failures: ", fails)
	await until(func() -> bool: return not main.playing, 10.0)
	get_tree().quit()
