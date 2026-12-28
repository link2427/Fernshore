extends "res://tests/bot.gd"
# parts: lands, saves, year, boats, atlas, meet1+meet2, fires

func new_world(s: int) -> World3: return World3.new(s)

## A picture of whole archipelagos, and how much there is of everything
func maps() -> void:
	await wait(0.1)
	var side := 460
	for s: int in [4242, 777]:
		var t := Time.get_ticks_msec()
		var w := new_world(s)
		print("made in ", Time.get_ticks_msec() - t, " ms, start ", w.start, " ", w.biome(w.start))
		var img := Image.create(side, side, false, Image.FORMAT_RGB8)
		var step := 380000.0 / side
		var n := {}
		var rows := range(side)
		var colors := {}
		for k in World3.NAMES.size(): colors[k] = PAINT.get(World3.NAMES[k], Color.MAGENTA)
		var job := WorkerThreadPool.add_group_task(func(y: int) -> void:
			for x in side:
				var p := Vector2(x + 0.5, y + 0.5) * step - Vector2.ONE * 190000.0
				var h := w.height(p)
				var r := w.relief(p, h)
				var c: Color = colors[w.biome_number(p, h, r)] * (0.86 + 0.07 * floorf(r))
				if h < 0.0: c = c.lerp(Color(0.03, 0.12, 0.2), clampf(-h * 2.0, 0.0, 1.0))
				img.set_pixel(x, y, Color(c.r, c.g, c.b)), rows.size())
		WorkerThreadPool.wait_for_group_task_completion(job)
		for y in range(0, side, 3): for x in range(0, side, 3):
			var b := w.biome(Vector2(x + 0.5, y + 0.5) * step - Vector2.ONE * 190000.0)
			n[b] = n.get(b, 0) + 1
		var land := 0
		for b: String in n: if b != "sea": land += n[b]
		var out := []
		for b: String in n: out.append("%s %.1f" % [b, 100.0 * n[b] / land])
		print(", ".join(out))
		for m in w.marks:
			var q := Vector2i((m.pos + Vector2.ONE * 190000.0) / step)
			if m.kind != "isle": img.fill_rect(Rect2i(q - Vector2i(2, 2), Vector2i(4, 4)), Color.RED)
			print(m.name, " ", m.pos, " ", w.biome(m.pos))
		img.fill_rect(Rect2i(Vector2i((w.start + Vector2.ONE * 190000.0) / step) - Vector2i(2, 2), Vector2i(5, 5)), Color.WHITE)
		img.resize(side * 2, side * 2, Image.INTERPOLATE_NEAREST)
		img.save_png("user://arch_%d.png" % s)
	get_tree().quit()

const PAINT := {"beach": Color("d8c391"), "plains": Color("93a04c"), "forest": Color("3f5a2a"), "redwood": Color("6b3f26"), "snow": Color("e8eef5"), "alpine": Color("79c36b"), "glacier": Color("9fd4ee"),
	"swamp": Color("4a5030"), "mangrove": Color("2f7a5a"), "badlands": Color("b5552f"), "salt": Color("f3e3d6"), "tar": Color("1a1512"), "bamboo": Color("8fd13c"), "volcano": Color("444046"), "hot_springs": Color("36c6d0"),
	"coral": Color("37b3ab"), "sea": Color("2a6f8f"), "lava": Color("ff5a00")}

## A place well inside a kind of land
func place(w: World3, name: String, more := Callable()) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400000:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 172000.0
		if w.biome(p) != name: continue
		if name != "lava" and range(6).any(func(k: int) -> bool: return w.biome(p + Vector2.from_angle(k * TAU / 6.0) * (330.0 if name != "beach" else 50.0)) != name): continue
		if more.is_valid() and not more.call(p): continue
		for k in 40:
			var q := p + Vector2.from_angle(k * 2.4) * k * 12.0
			if w.walkable(q): return q
	return Vector2.INF

func go(p: Vector2) -> void:
	main.me.position = p
	main.me.goal = p
	main.camera.position = p
	main.camera.reset_smoothing()
	main.scenery.fill(p)
	main.me.hp = 100.0
	main.me.body.water = 90.0

## Pictures of everything. --bot=world3:shots, and more words after it: only those
func shots() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	calm()
	main.hud.game.hide()
	main.clock = 0.42
	var w: World3 = main.island
	var only: Array = Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("--only="))
	var list := {}
	for b: String in World3.NAMES.slice(0, 16) + ["lava"]: list[b] = [b]
	list["cliff"] = ["plains", func(p: Vector2) -> bool: return range(9).any(func(k: int) -> bool: return w.cliff(p + Vector2(0, -k * 25)) == 1) and absf(w.climate(p)) < 0.2]
	list["cliff2"] = ["forest", func(p: Vector2) -> bool: return range(9).any(func(k: int) -> bool: return w.cliff(p + Vector2(0, -k * 25)) == 1) and absf(w.climate(p)) < 0.2]
	list["cliff_red"] = ["badlands", func(p: Vector2) -> bool: return range(9).any(func(k: int) -> bool: return w.cliff(p + Vector2(0, -k * 25)) == 1)]
	list["fall"] = ["plains", func(p: Vector2) -> bool: return range(9).any(func(k: int) -> bool: return w.cliff(p + Vector2(0, -k * 25)) == 1 and w.river(p + Vector2(0, -k * 25)) > 0.1)]
	list["river"] = ["forest", func(p: Vector2) -> bool: return w.river(p) > 0.1]
	main.mod.sky.force({"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0, "dust": 0.0, "heat": 0.0, "cloud": 0.0})
	main.mod.sky._look_around(1.0)
	for k: String in list:
		if not only.is_empty() and k not in only[0].trim_prefix("--only=").split(","): continue
		var p: Vector2 = place(w, list[k][0], list[k][1] if list[k].size() > 1 else Callable())
		print(k, " ", p)
		if p == Vector2.INF: continue
		go(p)
		await wait(0.5)
		await shot("w_" + k)
	for m in w.marks:
		if not only.is_empty() and m.kind not in only[0].trim_prefix("--only=").split(","): continue
		if m.kind in ["isle", "springs", "tar"]: continue
		go(m.pos + Vector2(0, 150))
		await wait(0.5)
		await shot("w_mark_" + m.kind)
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()

func bare_world(s: int, clear_sky := true) -> void:
	main.host_game("Hosty", s)
	calm()
	if clear_sky: main.mod.sky.force({"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0, "dust": 0.0, "heat": 0.0, "cloud": 0.0})

func done() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

## Weather, seasons and events to look at
func skies() -> void:
	await wait(0.3)
	bare_world(4242)
	main.hud.game.hide()
	var sky: Weather = main.mod.sky
	var w: World3 = main.island
	main.clock = 0.45
	var forest := place(w, "forest", func(p: Vector2) -> bool: return absf(w.climate(p)) < 0.06 and w.river(p + Vector2(0, 200)) > 0.0)
	go(forest)
	for d: Array in [["spring", 1], ["summer", 7], ["autumn", 13], ["winter", 19]]:
		main.days = d[1]
		await wait(1.2)
		await shot("s_" + d[0])
	main.days = 7
	var clear := {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0, "dust": 0.0, "heat": 0.0, "cloud": 0.0, "wind": Vector2(0.4, 0.1)}
	for k: Array in [["rain", "forest", {"rain": 1.0, "cloud": 1.0}], ["storm", "beach", {"rain": 1.0, "storm": 1.0, "cloud": 1.0, "wind": Vector2(0.9, 0.2)}], ["fog", "swamp", {"fog": 1.0}],
			["blizzard", "snow", {"snow": 1.0, "storm": 0.9, "wind": Vector2(0.8, 0.3)}], ["dust", "badlands", {"dust": 1.0, "wind": Vector2(0.9, 0.1)}], ["heat", "salt", {"heat": 1.0}]]:
		go(place(w, k[1]))
		sky.force(clear.merged(k[2], true))
		sky._look_around(1.0)
		await wait(1.0)
		await shot("s_" + k[0])
	sky.force(clear)
	go(forest)
	sky._look_around(1.0)
	main.clock = 0.80
	await wait(0.6)
	await shot("s_evening")
	main.clock = 0.45
	sky.start_event("fire", forest + Vector2(-160, 0))
	await wait(14.0)
	await shot("s_fire")
	await wait(22.0)
	await shot("s_burned")
	print("burning ", sky.burning.size())
	go(place(w, "plains"))
	sky.start_event("eruption")
	main.clock += 0.12
	await wait(2.0)
	await shot("s_ash")
	sky.start_event("eclipse")
	main.clock += 0.03
	await wait(0.3)
	await shot("s_eclipse")
	sky.start_event("flood")
	main.clock += 0.2
	go(place(w, "plains", func(p: Vector2) -> bool: return w.river(p) > -0.4 and w.river(p) < 0.0))
	await wait(0.8)
	await shot("s_flood")
	main.clock = 0.95
	sky.start_event("meteors")
	sky.meteor_wait = 0.0
	await wait(1.0)
	await shot("s_meteor")
	for i in 60: sky._feet(main.me)
	done()

func boat_look() -> void:
	await wait(0.3)
	bare_world(4242)
	main.hud.game.hide()
	main.clock = 0.45
	var w: World3 = main.island
	var p := place(w, "coral")
	go(p)
	var n := 0
	for k: String in ["raft", "canoe", "sailboat"]:
		for t in 3:
			main.mod.objects.add(k, p + Vector2((t - 1) * 270.0 + n * 40, -170.0 + n * 170.0), {"turn": [0, 1, 6][t], "cargo": {}})
		n += 1
	await wait(0.6)
	var b: Dictionary = main.mod.objects.of("sailboat")[1]
	main.mod.boats._use(main.me, b)
	await wait(0.6)
	await shot("boats")
	main.mod.boats.leave(main.me)
	go(place(w, "sea", func(q: Vector2) -> bool: return w.height(q) < -0.3 and w.inland(q) > -9000.0))
	main.camera.zoom = Vector2(2.4, 2.4)
	await wait(0.6)
	await shot("swim")
	main.camera.zoom = Vector2.ONE * main.ZOOM
	main.hud.game.show()
	go(w.start)
	for i in 2500: Atlas.look_at(main.mod.map.mine, w.start * 0.8 + Vector2(cos(i * 0.4) * i * 9.0, sin(i * 0.4) * i * 7.0))
	main.me.bag["bark_map"] = 1
	main.ask("map_mark", [w.start + Vector2(900, 300), 0])
	main.ask("map_mark", [w.start + Vector2(-1900, 900), 1])
	main.hud.toggle_screen("map")
	await wait(1.5)
	await shot("map_near")
	main.hud.inside.get_child(0).zoom = 2
	main.hud.inside.get_child(0).queue_redraw()
	await wait(2.0)
	await shot("map_far")
	done()
