extends "res://tests/bot.gd"
# parts: projects, save, host+join
## The simulation has separate tests. These go through the player's actions,
## including a friend joining an island after the sluice has been built.

func start() -> Vector2i:
	main.host_game("Miller", 4242)
	calm()
	var origin := RiverFlow.cell(main.island.start)
	for i in 1500:
		var c := origin + Vector2i(i % 41 - 20, i / 41 - 18)
		var p := RiverFlow.center(c)
		var dry := true
		for x in range(-2, 3):
			for y in range(-1, 2):
				var q := RiverFlow.center(c + Vector2i(x, y))
				if main.island.ground(q) not in [Island.GRASS, Island.FOREST] or not main.island.walkable(q) or main.island.frozen(q) or main.island.burns(q) or main.island.biome(q) == "tar" or main.island.level(q) != main.island.level(p):
					dry = false
					break
			if not dry: break
		if not dry or not main.mod.objects.near(p, 170.0).is_empty(): continue
		for id: int in main.island.near(p, 170.0): main.island.set_left(id, 0, 5000.0)
		main.me.position = p + Vector2(0, 38)
		main.me.goal = main.me.position
		return c
	check("found dry ground", false)
	return origin

func done() -> void:
	var n: int = main.number
	var host_here: bool = main.hosting
	main.stop()
	if host_here: Saves.erase(n)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

func pay(job: String) -> void:
	var need: Dictionary = main.mod.rivers.JOBS[job].need
	for item: String in need: main.give(main.me, item, need[item])

func work(job: String, c: Vector2i) -> void:
	main.me.busy = 0.0
	main.ask("river_work", [job, c])

func kind(c: Vector2i) -> String:
	return main.mod.rivers.flow.works.get(c, {}).get("kind", "")

func opened(c: Vector2i) -> bool:
	return main.mod.rivers.flow.works.get(c, {}).get("open", false)

func gate(c: Vector2i) -> void:
	main.give(main.me, "spade")
	work("channel", c)
	pay("sluice")
	work("sluice", c)
	check("sluice fits the channel", kind(c) == "sluice")

func projects() -> void:
	var c := start()
	await wait(0.2)
	var rivers: Module = main.mod.rivers
	var flow: RiverFlow = rivers.flow
	work("channel", c)
	check("cannot dig with bare hands", flow.works.is_empty())
	main.give(main.me, "digging_stick")
	var bag: Dictionary = main.me.bag.duplicate()
	for bad: Variant in [null, "dam", [], ["channel"], ["channel", Vector2.ZERO], ["river", c], ["channel", c + Vector2i(40, 0)]]:
		main.ask("river_work", bad)
	check("rejects invalid or remote sites", flow.works.is_empty() and main.me.bag == bag)
	check("Y opens Riverworks", main.hud.press(KEY_Y) and main.hud.open == "rivers")
	rivers.choose("channel")
	check("ready to dig", main.hud.open == "" and rivers.mode == "channel")
	var click_site := InputEventMouseButton.new()
	click_site.button_index = MOUSE_BUTTON_LEFT
	click_site.pressed = true
	check("click digs a channel", rivers.mouse(click_site, RiverFlow.center(c) - main.me.position) and kind(c) == "channel")
	check("a house cannot cover a dry cut", not main.mod.build.fits(main.me, "floor", RiverFlow.center(c), 0))
	check("escape puts the tool away", rivers.press(KEY_ESCAPE) and rivers.mode == "")
	main.ask("river_work", ["channel", c + Vector2i.LEFT])
	check("one job per action", flow.works.size() == 1)
	work("waterwheel", c)
	check("no free wheel", kind(c) == "channel")
	pay("waterwheel")
	bag = main.me.bag.duplicate()
	work("waterwheel", c)
	check("wheel built", kind(c) == "waterwheel")
	for k: String in rivers.JOBS.waterwheel.need:
		check("wheel uses " + k, bag[k] - have(k) == rivers.JOBS.waterwheel.need[k])
	work("ditch", c + Vector2i.LEFT)
	work("reservoir", c + Vector2i.RIGHT)
	check("separate drains and storage", kind(c + Vector2i.LEFT) == "ditch" and kind(c + Vector2i.RIGHT) == "reservoir")
	work("remove", c)
	check("taking the wheel down leaves other works intact", kind(c) != "waterwheel" and kind(c + Vector2i.LEFT) == "ditch")
	pay("dam")
	work("dam", c)
	check("dam requires a watercourse", kind(c) == "")
	work("dam", c + Vector2i.LEFT)
	check("dam closes the drain", kind(c + Vector2i.LEFT) == "dam" and flow.cells[c + Vector2i.LEFT].wall)
	pay("sluice")
	work("sluice", c + Vector2i.LEFT)
	check("gate replaces a dam section", kind(c + Vector2i.LEFT) == "sluice")
	done()

func save() -> void:
	var c := start()
	var w := c + Vector2i.RIGHT
	gate(c)
	var previous := opened(c)
	main.me.busy = 0.0
	await use_hands()
	check("E changes the gate", opened(c) != previous)
	work("channel", w)
	pay("weir")
	work("weir", w)
	check("weir built", kind(w) == "weir")
	var flow: RiverFlow = main.mod.rivers.flow
	if not flow.cells.has(w):
		done()
		return
	# Set precise values between ticks so the save check is independent of rain and season.
	flow.cells[w].water = 0.41
	flow.cells[w].silt = 0.072
	flow.cells[w].fish = 3.25
	var n: int = main.number
	main.stop()
	await wait(0.5)
	main.host_game("Miller", 0, n)
	flow = main.mod.rivers.flow
	check("gate position survives a restart", kind(c) == "sluice" and opened(c) != previous)
	var d: Dictionary = flow.cells.get(w, {})
	check("stored sediment and catch", kind(w) == "weir" and is_equal_approx(d.get("silt", 0.0), 0.072) and is_equal_approx(d.get("fish", 0.0), 3.25))
	var p := RiverFlow.center(w)
	check("restored channel affects the island", main.island.ground(p) == Island.RIVER and main.island.can_drink(p))
	main.me.position = p + Vector2(0, 18)
	main.me.busy = 0.0
	await use_hands()
	check("E takes only whole fish", have("river_fish") == 3 and is_equal_approx(d.get("fish", 0.0), 0.25))
	await wait(0.2)
	done()

# Run with graphics to exercise the river tools and their moving parts.
func models() -> void:
	var c := start()
	for id: int in main.island.near(RiverFlow.center(c), 180.0):
		main.island.cells[main.island.cell_of(main.island.things[id].pos)].erase(id)
	await wait(0.46)
	var rivers: Rivers = main.mod.rivers
	var flow := rivers.flow
	var wheel := c + Vector2i.RIGHT
	var weir := c + Vector2i(2, 0)
	flow.sync({c + Vector2i.LEFT: {"kind": "dam"}, c: {"kind": "sluice"}, wheel: {"kind": "waterwheel"}, weir: {"kind": "weir"}})
	flow.cells[weir].fish = 3.0
	flow.cells[wheel].water = 0.65
	flow.cells[wheel].flow = Vector2.RIGHT
	rivers.view._refresh()
	var nodes: Dictionary = rivers.view.sites
	check("river machines visible", nodes.size() == 4)
	if not nodes.has(wheel) or not nodes.has(c):
		done()
		return
	var runner: Node3D = nodes[wheel].get_child(1)
	var leaf: Node3D = nodes[c].get_child(1)
	var previous_angle := runner.rotation.x
	flow.cells[c].open = true
	rivers.view.step(0.21, "", Vector2.ZERO, false)
	check("the current turns the rotor", runner.rotation.x != previous_angle)
	check("the opening leaf rises", leaf.position.y > 0.3)
	main.give(main.me, "spade")
	pay("waterwheel")
	check("river menu", main.hud.press(KEY_Y))
	rivers.menu._select("waterwheel")
	await wait(0.32)
	await shot("settlement_rivers")
	rivers.choose("channel")
	await wait(0.22)
	var target := c + Vector2i(1, 1)
	var pointer := InputEventMouseMotion.new()
	pointer.position = main.screen_point(RiverFlow.center(target))
	get_viewport().push_input(pointer, true)
	# push_input injects the event without moving the desktop mouse.
	var hit: Vector2 = main.wild.pick(pointer.position, 0.0)
	rivers._survey(0.12, hit)
	check("earthwork placement preview", rivers.view.ghost != null and RiverFlow.cell(hit) == target and rivers.reason == "", [rivers.reason, hit, RiverFlow.center(target)])
	await shot("settlement_waterworks")
	var click := InputEventMouseButton.new()
	click.position = pointer.position
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	get_viewport().push_input(click, true)
	await wait(0.05)
	check("screen click creates a surveyed channel", kind(target) == "channel")
	for job: String in Rivers.JOBS:
		rivers.view.step(0.01, job, RiverFlow.center(c), true)
		var part_mesh: MeshInstance3D = rivers.view.ghost.get_child(0)
		check("model for " + job, part_mesh.mesh.get_aabb().has_volume())
	done()

func host() -> void:
	var c := start()
	gate(c)
	var before := opened(c)
	var joined := await until(func() -> bool: return main.players().size() == 2, 45.0)
	check("friend joined", joined)
	if joined:
		var guest: Actor = main.players()[1]
		main.give(guest, "spade")
		main.tell_stats(guest)
		check("friend operated the gate", await until(func() -> bool: return opened(c) != before, 15.0))
		check("friend's channel reached the host", await until(func() -> bool: return kind(c + Vector2i.RIGHT) == "channel", 15.0))
		work("remove", c)
		check("friend left after the update", await until(func() -> bool: return main.players().size() == 1, 15.0))
	done()

func join() -> void:
	await wait(3.0)
	# An initial connection can time out if the host is still loading its assets.
	for attempt in 2:
		main.join_game("Farmer", "127.0.0.1")
		await until(func() -> bool: return main.playing or not main.joining, 20.0)
		if main.playing: break
		await wait(1.0)
	var joined: bool = main.playing
	check("joined the mill", joined)
	if not joined:
		get_tree().quit()
		return
	var flow: RiverFlow = main.mod.rivers.flow
	check("late join includes works and water", flow.works.size() == 1 and not flow.cells.is_empty() and main.island.waterways == flow)
	if flow.works.is_empty():
		done()
		return
	var c: Vector2i = flow.works.keys()[0]
	check("the host's sluice is visible", kind(c) == "sluice")
	var before := opened(c)
	await stand(RiverFlow.center(c) + Vector2(0, 22))
	main.ask("use")
	check("friend sees the gate turn", await until(func() -> bool: return opened(c) != before))
	check("host supplied a spade", await until(func() -> bool: return have("spade") == 1))
	await wait(1.1)      # operating the gate occupies the survivor for 0.8 s
	main.ask("river_work", ["channel", c + Vector2i.RIGHT])
	check("host confirms the channel and removes the gate", await until(func() -> bool: return kind(c + Vector2i.RIGHT) == "channel" and kind(c) != "sluice", 12.0))
	done()
