extends "res://tests/bot.gd"
# parts: lessons, kit, watch+scout

func _setup() -> Acoustics:
	main.host_game("Overlook", 4242)
	main.set_process(false)
	for a: Actor in main.actors.values():
		if not a.person(): main.drop_actor(a.id)
	return main.mod.acoustics

func _done() -> void:
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()

func lessons() -> void:
	var ear := _setup()
	var animal: Actor = main.animals.make("fernback", main.me.position + Vector2(900, 0))
	ear.hear(animal, "alarm", 1, "duskrunner", 800.0)
	check("beyond earshot", ear.mine.notes.is_empty())
	for i in Acoustics.LEARN:
		ear.hear(animal, "alarm", 1, "duskrunner", 1700.0)
		check("a learned alarm identifies the hunter", ear.mine.recent[0][4] == ("duskrunner" if i == 2 else ""))
	check("dialects learned separately", Acoustics.count(ear.mine, "fernback", 0, "alarm") == 0)
	check("hearing direction", ear.mine.recent[0][3] == "E")
	animal.position = main.me.position + Vector2(100, 0)
	ear.hear(animal, "separation", 1, "", 900.0)
	check("close study", Acoustics.count(ear.mine, "fernback", 1, "separation") == 2)
	for k: String in ["thornwall", "fernback", "bellower", "old_king"]:
		var caller: Actor = main.animals.make(k, animal.position)
		for meaning: String in Acoustics.MEANINGS:
			ear.hear(caller, meaning, 1, "", 900.0)
			ear.hear(caller, meaning, 1, "", 900.0)
	check("bounded history, permanent notes", ear.mine.recent.size() == 16 and ear.mine.notes.size() == 4)
	var saved: Dictionary = main.pack_player(main.me)
	ear.clear()
	main.unpack_player(main.me, saved)
	check("lessons persist", Acoustics.count(ear.mine, "fernback", 1, "separation") == 6)
	for k: String in Acoustics.KIT: main.give(main.me, k)
	var hud: Hud = main.hud
	for room: Vector2 in [Vector2(853, 480), Vector2(1280, 720)]:
		hud.game.size = room
		hud.press(KEY_N)
		var page: UICallBook = hud.inside
		for i in 3:
			page.tabs.current_tab = i
			await wait(0.22)
			check("tab %d fits %s" % [i, room], Rect2(Vector2.ZERO, room).encloses(hud.frame.get_rect()), hud.frame.get_rect())
			if DisplayServer.get_name() != "headless" and room.x == 1280: await shot("calls_%d" % i)
		hud.press(KEY_ESCAPE)
	hud.press(KEY_K)
	await wait(0.22)
	var chosen: String = hud.inside.chosen
	hud.inside._voice()
	check("field guide opens species page", hud.open == "calls" and hud.inside.species == chosen)
	hud.close_screen()
	_done()

func kit() -> void:
	var ear := _setup()
	main.ask("acoustics_signal", "Retreat")
	check("no imaginary horn", ear.playing.is_empty())
	main.me.bag = {"bone": 5, "hide": 1, "reed": 3, "stick": 2, "fibre": 6}
	for k: String in Acoustics.KIT:
		main.ask("make", [k, {}])
		check("make " + k, have(k) == 1 and UI.has_icon(k))
	check("consumed materials", main.me.bag.size() == 4, main.me.bag)
	main.ask("use_item", "hunting_horn")
	check("bag opens instruments", main.hud.open == "calls")
	main.hud.close_screen()
	for bad: Variant in [null, "wrong", ["fernback"], ["fernback", 1.5, "offspring"], ["fernback", 8, "alarm"], ["fake", 1, "separation"]]:
		main.ask("acoustics_lure", bad)
	main.ask("acoustics_lure", ["fernback", 1, "offspring"])
	check("no forged or unlearned calls", ear.playing.is_empty())
	main.ask("acoustics_signal", "Retreat")
	main.ask("acoustics_signal", "Gather")
	check("one signal at a time", ear.playing[1].signal == "Retreat")
	ear.host_step(0.65)
	ear.host_step(0.65)
	check("retreat has three blasts", ear.playing[1].beat == 3)
	ear.host_step(2.0)
	var caller: Actor = main.animals.make("fernback", main.me.position + Vector2(180, 0))
	caller.mind.dialect = 1
	main.animals._count_all()
	for i in 2: ear.hear(caller, "offspring", 1, "", 600.0)
	main.ask("acoustics_lure", ["fernback", 0, "offspring"])
	check("cannot copy another dialect", ear.playing.is_empty())
	main.ask("acoustics_lure", ["fernback", 1, "offspring"])
	check("a mimicked call draws a herd mate", caller.mind.do == "go" and caller.mind.to == main.me.position)
	check("practice never teaches calls", ear.mine.recent.size() == 2)
	_place()
	check("chimes use the kit", have("bone_chime") == 0 and main.mod.objects.of("bone_chime").size() == 1)
	var o: Dictionary = main.mod.objects.of("bone_chime")[0]
	main.mod.objects.step(1.0)
	ear.host_tick()
	check("herbivore leaves chimes quiet", ear.rings.is_empty())
	var hunter: Actor = main.animals.make("duskrunner", o.pos)
	main.animals._count_all()
	ear.host_tick()
	check("wild predator rings chimes", ear.rings.has(o.id) and main.mod.objects.nodes[o.id].is_processing())
	main.mod.objects.use(main.me, {"do": "object", "id": o.id})
	check("take down and reuse", have("bone_chime") == 1 and not main.mod.objects.all.has(o.id))
	_place()
	var id: int = main.mod.objects.of("bone_chime")[0].id
	var chain := [id]
	for i in range(1, Acoustics.HOPS + 2):
		chain.append(main.mod.objects.add("bone_chime", o.pos + Vector2.RIGHT * 300.0 * i))
	ear.hear(hunter, "alarm", 0, "old_king", 1500.0)
	check("wild alarm triggers chimes", ear.rings.has(id))
	ear.host_tick()
	check("linked posts relay one hop at a time", ear.rings.has(chain[1]) and not ear.rings.has(chain[2]))
	for i in Acoustics.HOPS: ear.host_tick()
	check("relay is bounded", ear.rings.has(chain[-2]) and not ear.rings.has(chain[-1]) and ear.relay.is_empty())
	await wait(0.3)
	_done()

func _place() -> void:
	for i in 8:
		main.me.aim = TAU * i / 8.0
		main.me.busy = 0.0
		main.ask("use_item", "bone_chime")
		if have("bone_chime") == 0: break

func watch() -> void:
	var ear := _setup()
	main.give(main.me, "bone_chime")
	_place()
	check("friend arrives", await until(func() -> bool: return main.players().size() == 2, 24.0))
	var visitor: Actor = main.players()[1]
	var caller: Actor = main.animals.make("bellower", visitor.position + Vector2(80, 0))
	for i in 2: ear.hear(caller, "separation", 2, "", 800.0)
	main.give(visitor, "hunting_horn")
	main.tell_stats(visitor)
	check("host receives flank", await until(func() -> bool: return ear.playing.has(visitor.id) and ear.playing[visitor.id].signal == "Flank", 12.0))
	check("host sees caller bearing", main.hud.game.toasts.known.keys().any(func(k: String) -> bool: return k.begins_with("Flank · Scout · ")))
	await wait(0.8)
	_done()

func scout() -> void:
	await wait(2.8)
	main.join_game("Scout", "127.0.0.1")
	check("friend hears calls", await until(func() -> bool: return main.playing and have("hunting_horn") == 1, 20.0))
	check("client has one copy per event", Acoustics.count(main.mod.acoustics.mine, "bellower", 2, "separation") == 4)
	check("pre-existing warning post", main.mod.objects.of("bone_chime").size() == 1)
	main.ask("acoustics_signal", "Flank")
	await wait(1.0)
	if main.playing: main.stop()
	get_tree().quit()
