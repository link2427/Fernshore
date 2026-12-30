extends "res://tests/making.gd"
# parts: recovery, intent, version_host+version_guest

func recovery() -> void:
	await start()
	var folder := Saves.dir
	var n: int = main.number
	main.give(main.me, "stone", 2)
	check("saved before fault", main.save())
	# A regular file cannot be used as a directory. Use an isolated bot save.
	Saves.dir = Saves.path(n)
	main.give(main.me, "stone", 5)
	main.stop()
	await wait(.15)
	check("failed leave keeps the live island", main.playing and main.hosting and have("stone") == 7 and main.paused())
	var cancel := button("Cancel",main.hud.top)
	check("can cancel a failed leave", cancel != null)
	if cancel: cancel.pressed.emit()
	await wait(.12)
	check("cancelling returns to the session", main.playing and not main.paused())
	main._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await wait(.1)
	var discard := button("Quit without saving",main.hud.top)
	check("close request also waits for a decision", discard != null and main.playing and not main.quitting)
	press(KEY_ESCAPE,true)
	press(KEY_ESCAPE,false)
	await wait(.15)
	main.stop()
	await wait(.12)
	Saves.dir = folder
	check("previous file intact", Saves.read(n).host.bag.stone == 2)
	var retry := button("Retry",main.hud.top)
	if retry: retry.pressed.emit()
	await wait(.3)
	check("retry saves and returns to menu", not main.playing and main.hud.menu.visible)
	if main.playing:
		await done("recovery")
		return
	main.host_game("Hosty",0,n)
	await wait(.3)
	check("last action survives reload",have("stone") == 7)
	Saves.dir = Saves.path(n)
	main.give(main.me, "stone", 1)
	main.stop()
	await wait(.1)
	discard = button("Leave without saving",main.hud.top)
	if discard: discard.pressed.emit()
	await wait(.15)
	Saves.dir = folder
	check("discard leaves last good save", not main.playing and Saves.read(n).host.bag.stone == 7)
	await done("recovery")

func intent() -> void:
	await start()
	var a: Actor = main.me
	var spot: Vector2 = a.position
	give({"berries": 2, "spear": 1, "fishing_rod": 1})
	main.hold("spear")
	main.hud.game.pin({"item":"berries"},0)
	for page: String in ["pause","bag","craft","journal"]:
		if page == "pause": main.hud.toggle_pause()
		else: main.hud.toggle_screen(page)
		await wait(.18)
		for key: Key in [KEY_1, KEY_ALT, KEY_SPACE, KEY_D]:
			press(key,true)
			await wait(.06)
			press(key,false)
		await wait(.25)
		check(page+" suppresses actions", have("berries") == 2 and a.position.distance_to(spot) < .4 and a.hand_action.is_empty() and not main.mod.hunt.active.has(a.id) and a.wind > 95)
		if page == "pause": main.hud.toggle_pause()
		else: main.hud.close_screen()
		await wait(.1)
	main.hold("fishing_rod")
	var q: Vector3 = main.island.pond_near(spot)
	var found := false
	for i in 70:
		var p := Vector2(q.x, q.y + i*3.0)
		if not main.island.walkable(p) or not main.island.can_drink(p): continue
		await stand(p)
		for id: int in main.island.near(p, 65.0): main.island.things[id].left = 0
		if main.in_reach(a).get("do") == "food_line":
			found = true
			break
	check("reached a fishing bank",found)
	if found:
		hold_click(a.position,true)
		await wait(1.7)
		hold_click(a.position,false)
		check("hold casts only once", main.mod.food.lines.has(a.id))
		main.mod.food.lines.clear()
		a.traits.erase("line")
		main.hold("")
		a.body.water = 100.0
		check("no drink at full hydration", main.in_reach(a).get("do") != "drink")
		a.body.water = 43.0
		check("warn before drinking",main.in_reach(a).get("say","").contains("untreated"))
		hold_click(a.position,true)
		await wait(2.0)
		hold_click(a.position,false)
		check("one click drinks once", a.body.water > 59.0 and a.body.water < 62.0, a.body.water)
	await done("intent")

func version_host() -> void:
	var joined := []
	main.multiplayer.peer_connected.connect(func(id: int) -> void: joined.append(id))
	await start()
	check("guest reached host", await until(func() -> bool: return not joined.is_empty(), 20.0))
	check("incompatible guest disconnected",await until(func() -> bool: return main.multiplayer.get_peers().is_empty(), 12.0))
	check("version check precedes character creation",main.players().size() == 1 and main.left_behind.is_empty())
	await done("version_host")

func version_guest() -> void:
	await wait(3.0)
	main.multiplayer.connected_to_server.disconnect(main.send_hello)
	main.multiplayer.connected_to_server.connect(func() -> void: main.ask("hello", ["Player", "0.6"]))
	main.join_game("Player","127.0.0.1")
	var back := await until(func() -> bool: return not main.joining, 8.0)
	check("returns to menu before timeout", back and not main.playing and main.hud.menu.visible)
	var words: String = main.hud.status.text
	check("explains both versions", words.contains("0.6") and words.contains(main.VERSION), words)
	get_tree().quit(fails)
