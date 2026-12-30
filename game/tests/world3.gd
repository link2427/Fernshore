extends "res://tests/bot.gd"
# parts: lands, hook, saves, year, boats, atlas, meet1+meet2, fires

var sort_ := 3      # tests/world4.gd runs some of this in a whole world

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
		if name in ["sea", "lake"]: return p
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
	main.host_game("Hosty", 4242, 0, {"world": 3})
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
		if "--slow" in OS.get_cmdline_user_args():
			await wait(1.5)
			var t := Time.get_ticks_usec()
			for i in 90: await get_tree().process_frame
			print("  frames a second ", 90e6 / (Time.get_ticks_usec() - t), "  script ms ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, "  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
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
	main.host_game("Hosty", s, 0, {"world": sort_})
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
	go(place(w, "sea", func(q: Vector2) -> bool: return w.height(q) < -0.3 and w.climate(q) < 0.2 and w.inland(q) > -9000.0))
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

# ------------------------------------------------------------ tests
## The same land in any order and on any computer, and all of it can be reached
func lands() -> void:
	await wait(0.1)
	var a := new_world(55)
	var b := new_world(55)
	check("landmarks", a.marks.size() >= 18 and str(a.marks) == str(b.marks) and a.start == b.start, a.marks.size())
	var list: Array[Vector2i] = []
	for m in a.marks + [{"pos": a.start}]: for x in 2: list.append(a.chunk_of(m.pos) + Vector2i(x, x))
	for c in list: a.need(c)
	list.reverse()
	var jobs := []
	var got := {}
	var lock := Mutex.new()
	for c in list: jobs.append(WorkerThreadPool.add_task(func() -> void:
		var r := b.work(c)
		lock.lock()
		got[c] = r
		lock.unlock()))
	for j: int in jobs: WorkerThreadPool.wait_for_task_completion(j)
	for c in list: b.learn(c, got[c].things)
	check("things are the same in another order and on other threads", a.things.size() > 1200 and a.things == b.things, [a.things.size(), b.things.size()])
	var twice := {}
	var kinds := {}
	for id: int in a.things:
		twice[id] = true
		kinds[a.things[id].kind] = kinds.get(a.things[id].kind, 0) + 1
		if a.cliff(a.things[id].pos) != 0: fails += 1
	check("nothing stands in a cliff", fails == 0)
	print(kinds)
	# chunks fit together: the last column of one is the first of the next
	var c0 := a.chunk_of(a.start)
	var one: Image = a.work(c0).image
	var two: Image = a.work(c0 + Vector2i(1, 0)).image
	check("chunks fit", range(Island.SAMPLES).all(func(y: int) -> bool: return one.get_pixel(Island.SAMPLES - 1, y).is_equal_approx(two.get_pixel(0, y))))
	# every biome and every new thing exists
	var found := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 60000:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 175000.0
		found[a.biome(p)] = p
	for m in a.marks: found[a.biome(m.pos)] = m.pos
	check("every kind of land", World3.NAMES.slice(0, 18).all(func(n: String) -> bool: return found.has(n)), World3.NAMES.slice(0, 18).filter(func(n: String) -> bool: return not found.has(n)))
	for n: String in found:
		var at := a.chunk_of(found[n])
		for x in range(-1, 2): for y in range(-1, 2): for t: Array in a.things_of(at + Vector2i(x, y)): kinds[t[1].kind] = 1
	check("everything new to gather", World3Kinds.things().keys().all(func(k: String) -> bool: return kinds.has(k)), World3Kinds.things().keys().filter(func(k: String) -> bool: return not kinds.has(k)))
	# cliffs block, and there are ways up: from most spots one can walk to most others nearby
	for s: int in [4242, 777, 90210]:
		var w := new_world(s)
		var parts := []
		var out := {}
		for k in 10:
			parts.append(WorkerThreadPool.add_task(func() -> void:
				var r := reach_part(w, k)
				lock.lock()
				out[k] = r
				lock.unlock()))
		for j: int in parts: WorkerThreadPool.wait_for_task_completion(j)
		var worst := 1.0
		var sum := 0.0
		for k: int in out:
			worst = minf(worst, out[k])
			sum += out[k] / out.size()
		check("one can get everywhere, seed %d" % s, sum > 0.93 and worst > 0.7, "%d%% on average, %d%% at worst" % [sum * 100, worst * 100])
		check("a beach to start on", w.biome(w.start) == "beach" and w.walkable(w.start) and w.start.distance_to(Vector2(w.pond_near(w.start).x, w.pond_near(w.start).y)) < 2600.0)
	print("[lands] failures: ", fails)
	get_tree().quit()

## Of the open ground in a square of 6000 units: how much belongs to one piece
func reach_part(w: World3, k: int) -> float:
	const N := 150
	const STEP := 40.0
	var rng := RandomNumberGenerator.new()
	rng.seed = k + 11
	var from := Vector2.ZERO
	for i in 500:
		from = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 80000.0
		if w.inland(from) > 9000.0 and w.height(from) > 0.1: break
	var open := {}
	for y in N: for x in N:
		if w.walkable(from + Vector2(x, y) * STEP): open[Vector2i(x, y)] = true
	var best := 0
	var all := open.size()
	while not open.is_empty():
		var todo: Array = [open.keys()[0]]
		open.erase(todo[0])
		var n := 0
		while not todo.is_empty():
			var q: Vector2i = todo.pop_back()
			n += 1
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if open.erase(q + d): todo.append(q + d)
		best = maxi(best, n)
	return best / maxf(1.0, all)

## Saved islands of all three sorts open again, with what happened there
func saves() -> void:
	for i in Saves.all(): Saves.erase(i.n)
	bare_world(31)
	var w: World3 = main.island
	check("new games are archipelagos", main.island is World3 and main.island.sort == 3)
	main.mod.objects.add("raft", main.me.position + Vector2(60, 0), {"turn": 3, "cargo": {"wood": 5}})
	main.me.bag = {"wood": 1, "stick": 1, "fibre": 2}
	main.ask("make", "bark_map")
	check("made a map", have("bark_map") == 1, main.me.bag)
	main.ask("map_mark", [Vector2(500, 600), 2])
	main.days = 15
	await wait(0.1)
	main.mod.sky._light([main.mod.sky.cell(w.start * 0.97)])
	main.tell_all("sky_steps", {main.me.position: 0.8})
	main.mod.sky.start_event("migration")
	await wait(0.4)
	var burned: float = main.mod.sky.memory.at(w.start * 0.97, Memory.BURN)
	var seen: int = main.mod.map.mine.seen.size()
	var n: int = main.number
	var trail: Vector2 = main.me.position
	main.stop()
	check("everything is forgotten in the menu", main.mod.map.mine.seen.is_empty() and main.mod.sky.memory.pictures.is_empty())
	main.host_game("Hosty", 0, n)
	check("opens as an archipelago", main.island is World3 and main.island.start == w.start)
	var sky: Weather = main.mod.sky
	check("remembers fire and feet", burned > 0.5 and absf(sky.memory.at(w.start * 0.97, Memory.BURN) - burned) < 0.02 and sky.memory.at(trail, Memory.TROD) > 0.7)
	check("the same season and event", sky.season == Weather.AUTUMN and sky.event == "migration", [sky.season, sky.event])
	check("the map", main.mod.map.mine.seen.size() == seen and main.mod.map.mine.marks == [[Vector2(500, 600), 2]] and seen > 5, seen)
	check("the raft and its cargo", main.mod.objects.of("raft").size() == 1 and main.mod.objects.of("raft")[0].data.cargo.wood == 5)
	main.stop()
	for sort: int in [1, 2]:
		var d := Saves.read(n)
		d.world = sort
		d.host.at = (Island.new(31) if sort == 1 else World.new(31)).start
		d.things = []
		d.erase("mods")
		d.host.erase("mods")
		Saves.write(n, d)
		main.host_game("Hosty", 0, n)
		check("sort %d opens" % sort, main.playing and main.island.sort == sort and not main.island is World3)
		await wait(0.6)
		check("and has weather and seasons", sky.temperature(main.me.position) > -40.0 and main.island.biome(main.me.position) != "")
		main.me.position = main.island.start
		main.walk(Vector2(0.3, 0.1), false, 0.05)
		main.save()
		check("and stays what it is", Saves.read(n).world == sort)
		main.stop()
	Saves.erase(n)
	print("[saves] failures: ", fails)
	get_tree().quit()

## Seasons, weather and what they do
func year() -> void:
	bare_world(4242, false)
	var sky: Weather = main.mod.sky
	var w: World3 = main.island
	var temps := []
	var seasons := []
	for d: int in [1, 7, 13, 19]:
		main.days = d
		main.clock = 0.5
		await wait(0.1)
		seasons.append(sky.season)
		temps.append(sky._air(w.start, 0.0))
	check("four seasons", seasons == [0, 1, 2, 3], seasons)
	check("summer is warm, winter is cold", temps[1] > temps[0] + 4.0 and temps[3] < temps[0] - 4.0, temps)
	var q := Vector3.INF
	for m in w.marks: if q == Vector3.INF and w.climate(m.pos) > 0.15 and w.climate(m.pos) < 0.32 and m.kind != "isle": q = w.pond_near(m.pos)
	if q != Vector3.INF:
		var p := Vector2(q.x, q.y)
		check("one can walk on a frozen pond in winter", w.frozen(p) and w.walkable(p), w.climate(p))
		main.days = 7
		await wait(0.1)
		check("but not in summer", not w.frozen(p) and not w.walkable(p))
	# weather changes, and is a function of the time alone
	var rainy := 0
	var snowy := 0
	var stormy := 0
	for d in 96:
		main.days = 1 + d / 4
		main.clock = d % 4 * 0.25
		sky._season()
		var h: Dictionary = sky.weather_at(w.start)
		if h.rain > 0.3: rainy += 1
		if h.storm > 0.4: stormy += 1
		if sky.weather_at(Vector2(0, -60000)).snow > 0.3: snowy += 1
	check("it rains sometimes, and snows in the north", rainy > 5 and rainy < 55 and snowy > 5 and stormy > 1, [rainy, snowy, stormy])
	main.days = 3
	sky.force({"rain": 1.0})
	check("weather can be asked for", sky.weather_at(w.start).rain == 1.0)
	sky.force({})
	# trodden paths
	await stand(w.start)
	var at: Vector2 = main.me.position
	main.me.moving = true
	for i in 14:
		sky._feet(main.me)
		main.tell_all("sky_steps", sky.steps.duplicate())
	check("feet make a path", sky.memory.at(at, Memory.TROD) > 0.6, sky.memory.at(at, Memory.TROD))
	for i in 30: sky.memory.fade()
	check("which grows over", sky.memory.at(at, Memory.TROD) < 0.1)
	# lava burns
	var hot: Vector2 = w.raised.filter(func(m: Dictionary) -> bool: return m.kind == "volcano")[0].pos
	main.me.position = hot
	main.me.goal = hot
	check("lava burns", await until(func() -> bool: return main.me.hp < 80.0, 6.0), main.me.hp)
	var meteor := sky._meteorite({"data": {"left": 3}})
	check("meteorite has a surface and shadow", meteor.get_child(0).texture.diffuse_texture != null and meteor.get_child(1).texture.diffuse_texture != null)
	meteor.free()
	for k: String in Weather.LENGTH:
		sky.start_event(k, place(w, "forest") if k == "fire" else Vector2.INF)
		check("event " + k, sky.event == k)
	await wait(0.2)
	sky.end_event()
	check("and it ends", sky.event == "")
	done()

func fires() -> void:
	bare_world(4242)
	var sky: Weather = main.mod.sky
	main.days = 7
	await wait(0.2)
	sky.force({"rain": 0.0, "wind": Vector2(0.5, 0.0), "storm": 0.0, "snow": 0.0})
	var p := place(main.island, "forest", func(q: Vector2) -> bool: return main.island.climate(q) < 0.0)
	go(p)
	main.me.position = p + Vector2(-900, 0)
	await wait(0.1)
	sky.reserve = 0.9
	sky._look_around(1.0)
	check("wet land does not carry a fire", sky.tinder() < 0.05)
	sky.reserve = 0.05      # after a long drought
	sky.ignite(p)
	check("it catches fire", sky.burning.size() == 1)
	check("and spreads", await until(func() -> bool: return sky.burning.size() > 6, 25.0), sky.burning.size())
	check("nothing green is left", main.island.near(sky.middle(sky.cell(p)), 45.0).all(func(id: int) -> bool: return main.island.things[id].left == 0 or main.island.things[id].kind == "rock" or main.mod.nature.leaf_of(id) < 0.1))
	main.me.position = p
	check("ground is burned and does not burn twice", sky.memory.at(p, Memory.BURN) > 0.6 and sky.can_burn(p) == 0.0)
	sky.force({"rain": 1.0, "storm": 0.0})
	sky._look_around(1.0)
	check("rain puts it out", await until(func() -> bool: return sky.burning.is_empty(), 35.0), sky.burning.size())
	done()

func boats() -> void:
	bare_world(4242)
	var w: World3 = main.island
	var b: Boats = main.mod.boats
	main.me.bag = {"wood": 20, "fibre": 20, "berries": 3}
	var sea := place(w, "coral", func(q: Vector2) -> bool: return w.inland(q) < -2000.0 and w.inland(q) > -3000.0)
	go(sea)
	await wait(0.2)
	main.ask("make", "raft")
	check("a raft in the water", main.mod.objects.of("raft").size() == 1 and have("wood") == 12 and have("raft") == 0, main.me.bag)
	var o: Dictionary = main.mod.objects.of("raft")[0]
	await stand(o.pos)
	check("E boards it", main.in_reach(main.me).get("say", "") == "Board raft", main.in_reach(main.me))
	await use_hands()
	check("aboard", b.aboard(main.me) == o.id)
	main.ask("boats_put", "wood")
	check("cargo", have("wood") == 0 and o.data.cargo.wood == 12 and b.load_of(o) > 2.0)
	main.ask("boats_take", "wood")
	var at: Vector2 = o.pos
	b.want = Vector2(-1, 0)
	await wait(2.5)
	check("it goes where one steers", o.pos.x < at.x - 60.0 and absf(o.pos.y - at.y) < 70.0, o.pos - at)
	check("and I with it", main.me.position.distance_to(o.pos) < 60.0)
	b.want = Vector2.ZERO
	# wind and sails
	check("sails: best from the side, poor against the wind", b.pull(Vector2.UP, Vector2(0.6, 0)) > 0.5 and b.pull(Vector2.LEFT, Vector2(0.6, 0)) < 0.12 and b.pull(Vector2.RIGHT, Vector2(0.6, 0)) > 0.3)
	await use_hands()
	check("and out again, swimming", b.aboard(main.me) == 0 and main.mod.objects.of("raft")[0].pos.distance_to(o.pos) < 5.0)
	var out := place(w, "sea", func(q: Vector2) -> bool: return w.height(q) < -0.3 and w.climate(q) < 0.0)
	go(out)
	main.me.wind = 60.0
	await wait(1.0)
	check("swimming costs breath", b.swims(main.me) and main.me.wind < 60.0 and main.me.traits.has("swim"), main.me.wind)
	check("and is slow", b.speed(main.me) < 0.5)
	main.me.wind = 1.0
	check("who has no breath left drowns", await until(func() -> bool: return main.me.hp < 90.0, 6.0), main.me.hp)
	# a boat on land has to be dragged
	var dry := place(w, "plains")
	go(dry)
	var id: int = main.mod.objects.add("canoe", dry + Vector2(30, 0), {"turn": 0, "cargo": {}})
	await wait(0.7)
	await use_hands()
	check("dragged over land", main.me.traits.get("drag", 0) == id, main.in_reach(main.me))
	check("land stops a boat", not b.floats(dry))
	done()

func atlas() -> void:
	bare_world(4242)
	var m: Atlas = main.mod.map
	await wait(0.3)
	var n: int = m.mine.seen.size()
	check("sees what is near", n > 5 and m.seen(main.me.position) and not m.seen(main.me.position + Vector2(5000, 0)))
	main.hud.toggle_screen("map")
	check("no map, nothing to see", main.hud.inside is Label)
	main.hud.close_screen()
	main.me.bag["bark_map"] = 1
	main.hud.toggle_screen("map")
	await wait(1.0)
	var v: BarkMap = main.hud.inside.get_child(0)
	check("it draws", v.tiles.size() > 10, v.tiles.size())
	go(main.me.position * 0.93)
	await wait(0.3)
	check("walking adds to it", m.mine.seen.size() > n)
	var k := Atlas.unpack(Atlas.pack(m.mine))
	check("packs and unpacks", k.seen == m.mine.seen)
	main.ask("map_mark", [Vector2(5, 6), 1])
	main.ask("map_mark", [Vector2(5, 6), -1])
	main.ask("map_mark", "nonsense")
	main.ask("map_mark", [Vector2.INF, 1])
	check("marks come and go", m.mine.marks.is_empty())
	main.hud.close_screen()
	done()

## Two players: the same weather and events, a boat together, a map given away
func meet1() -> void:
	main.host_game("Hosty", 4242, 0, {"world": 3})
	calm()
	main.days = 13
	await wait(0.1)
	main.mod.sky.start_event("migration")
	main.tell_all("sky_steps", {Vector2(100, 100): 0.9})
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 25.0))
	var f: Actor = main.players()[1]
	main.me.bag = {"bark_map": 2}
	var w: World3 = main.island
	Atlas.look_at(main.mod.map.mine, Vector2(7000, 7000))
	main.ask("map_mark", [Vector2(7000, 7000), 4])
	main.ask("map_copy", f.id)
	check("map given", f.bag.get("bark_map", 0) == 1 and have("bark_map") == 1, f.bag)
	var sea := place(w, "coral", func(q: Vector2) -> bool: return w.inland(q) < -2000.0 and w.inland(q) > -3000.0)
	go(sea)
	var id: int = main.mod.objects.add("canoe", sea, {"turn": 0, "cargo": {}})
	f.goal = sea
	main.tell(f.id, "put", sea)
	await wait(1.0)
	await use_hands()
	check("I steer", main.mod.boats.aboard(main.me) == id)
	check("friend came aboard", await until(func() -> bool: return main.mod.boats.aboard(f) == id, 10.0))
	var at: Vector2 = main.me.position
	main.mod.boats.want = Vector2(-1, 0)
	await wait(4.0)
	main.mod.boats.want = Vector2.ZERO
	check("we travel together", main.me.position.distance_to(at) > 150.0 and f.position.distance_to(main.me.position) < 90.0, [main.me.position - at, f.position - main.me.position])
	main.mod.sky.start_event("eclipse")
	check("friend left", await until(func() -> bool: return main.players().size() == 1, 20.0))
	done()

func meet2() -> void:
	await wait(3.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	var sky: Weather = main.mod.sky
	await wait(0.5)
	check("same land, season, event and path", main.island is World3 and sky.season == Weather.AUTUMN and sky.event == "migration" and sky.memory.at(Vector2(100, 100), Memory.TROD) > 0.5, [sky.season, sky.event])
	check("got a map", await until(func() -> bool: return have("bark_map") == 1 and main.mod.map.seen(Vector2(7000, 7000)), 15.0))
	check("with marks", main.mod.map.mine.marks.size() == 1)
	check("boat is there", await until(func() -> bool: return main.mod.objects.of("canoe").size() == 1 and main.in_reach(main.me).get("say", "") == "Board canoe" and main.mod.boats.aboard(main.actors[1]) != 0, 15.0), main.in_reach(main.me))
	main.ask("use")
	check("aboard", await until(func() -> bool: return main.mod.boats.aboard(main.me) != 0, 5.0))
	var at: Vector2 = main.me.position
	check("carried along", await until(func() -> bool: return main.me.position.distance_to(at) > 100.0, 10.0), main.me.position - at)
	check("the eclipse is seen", await until(func() -> bool: return sky.event == "eclipse", 10.0))
	print("[meet2] failures: ", fails)
	get_tree().quit()

func speedtest() -> void:
	await wait(0.1)
	var w := new_world(4242)
	var o := World.new(4242)
	var c := w.chunk_of(w.start) + Vector2i(-6, 0)
	for k: Array in [["old things", func() -> void: o.things_of(c)], ["old work", func() -> void: o.work(c)], ["things", func() -> void: w.things_of(c)], ["work", func() -> void: w.work(c)],
			["walkable x1000", func() -> void: for i in 1000: w.walkable(w.start * 0.9 + Vector2(i, i))], ["biome x1000", func() -> void: for i in 1000: w.biome(w.start * 0.9 + Vector2(i, i))],
			["height x1000", func() -> void: for i in 1000: w.height(w.start * 0.9 + Vector2(i, i))], ["relief x1000", func() -> void: for i in 1000: w.relief(w.start * 0.9 + Vector2(i, i), 0.3)]]:
		var t := Time.get_ticks_usec()
		for i in 3: k[1].call()
		print(k[0], "  ", (Time.get_ticks_usec() - t) / 3000.0, " ms")
	get_tree().quit()

## Where the time goes on a long run
func hitch() -> void:
	main.host_game("Hosty", 4242, 0, {"world": 3})
	await wait(1.0)
	main.set_process(false)
	var way: Vector2 = -main.me.position.normalized()
	var most := {}
	var sum := {}
	for k in 600:
		var dt := 1.0 / 60.0
		main.me.position += way * 1000.0 * dt
		if k % 30 == 0: main.camera.position = main.me.position
		for p: Array in [["sky", func() -> void: main.mod.sky.step(dt)], ["mods", func() -> void: for m: Module in main.mod.values(): if m.key != "sky": m.step(dt)], ["host", func() -> void: main._host_step(dt)],
				["me", func() -> void: main._my_step(dt)], ["scenery", func() -> void: main.scenery.step(main.me.position)]]:
			var t := Time.get_ticks_usec()
			p[1].call()
			t = Time.get_ticks_usec() - t
			most[p[0]] = maxi(most.get(p[0], 0), t)
			sum[p[0]] = sum.get(p[0], 0) + t
		await get_tree().process_frame
	for k: String in most: print(k, "  worst ", most[k] / 1000.0, " ms, usual ", sum[k] / 600000.0)
	done()

## Stands in for the caves, to try the place where they plug in
class FakeCave extends RefCounted:
	func zone(p: Vector2) -> bool: return p.x > 200000.0 and p.x < 400000.0
	func ends_near(_p: Vector2, _far: float) -> Array: return []
	func deep(p: Vector2) -> float: return sin(p.x * 0.006) + sin(p.y * 0.008 + p.x * 0.002) + 0.7
	func ground_height(_p: Vector2) -> float: return 0.5
	func wood(_p: Vector2) -> float: return -1.0
	func wet(p: Vector2) -> float: return 1.0 - p.distance_to(Vector2(300420, 180)) / 120.0
	func climate(_p: Vector2) -> float: return 0.0
	func walkable(p: Vector2) -> bool: return deep(p) > 0.0
	func land(p: Vector2) -> String:
		if deep(p) <= 0.0: return "cave_wall"
		if p.distance_to(Vector2(299700, 200)) < 110.0: return "cave_lava"
		return "cave_crystal" if p.y < -60.0 else "cave_moss" if p.x > 300200.0 else "cave_floor"
	func things_of(c: Vector2i) -> Array: return [[World3.thing_id(c, 3), {"kind": "rock", "pos": (Vector2(c) + Vector2(0.5, 0.5)) * 800.0, "left": 4, "climate": 0.0}]]

func hook() -> void:
	bare_world(4242)
	var w: World3 = main.island
	var p := Vector2(300000, 0)
	Island.cave = null
	check("no caves yet: only sea there", w.biome(p) == "sea" and not w.walkable(p) and w.things_of(w.chunk_of(p)).is_empty())
	Island.cave = FakeCave.new()
	check("caves answer in their zone", w.biome(p).begins_with("cave") and w.level(w.start) == 0)
	go(p)
	check("their things are known by one id", w.near(Vector2(300400, 400), 60.0).size() == 1)
	check("no weather down there", main.mod.sky.weather_at(p).rain == 0.0)
	if DisplayServer.get_name() != "headless":
		main.hud.game.hide()
		main.clock = 0.99
		await wait(1.0)
		await shot("cave_look")
	Island.cave = null
	main.scenery.clear()
	done()
