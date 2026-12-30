extends "res://tests/world3.gd"
# parts: endless, around, reload

func _init() -> void: sort_ = 4

func new_world(s: int) -> World3: return World4.new(s)

## Pictures of a whole world and of the country people wash up in
func charts() -> void:
	await wait(0.1)
	for s: int in [4242, 777, 90210]:
		var t := Time.get_ticks_msec()
		var w: World4 = new_world(s)
		print(s, " made in ", Time.get_ticks_msec() - t, " ms, ", w.marks.size(), " marks, start ", w.start, " ", w.biome(w.start), " ", w.climate(w.start))
		_chart(w, Vector2.ZERO, World4.REAL, "world_%d" % s)
		_chart(w, w.start, 90000.0, "home_%d" % s)
		_chart(w, w.start, 14000.0, "near_%d" % s)
	get_tree().quit()

func _chart(w: World3, middle: Vector2, half: float, name: String) -> void:
	var side := 640
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	var step := half * 2.0 / side
	var colors := {}
	for k in World3.NAMES.size(): colors[k] = PAINT.get(World3.NAMES[k], Color("2a7f9f") if k == World3.LAKE else Color.MAGENTA)
	var lock := Mutex.new()
	var n := {}
	var top := [0.0]
	var job := WorkerThreadPool.add_group_task(func(y: int) -> void:
		var row := {}
		var high := 0.0
		for x in side:
			var p := middle + Vector2(x + 0.5, y + 0.5) * step - Vector2.ONE * half
			var h := w.height(p)
			var r := w.relief(p, h)
			var b := w.biome_number(p, h, r)
			row[b] = row.get(b, 0) + 1
			high = maxf(high, r)
			var c: Color = colors[b]
			if h < 0.0: c = c.lerp(Color(0.02, 0.09, 0.17), clampf(-h * 0.75, 0.0, 1.0))
			else:
				var q := p - Vector2.ONE * minf(step * 1.5, 700.0)
				c *= clampf(0.95 + (r - w.relief(q, w.height(q))) * 0.35, 0.45, 1.6)
				if step < 700.0 and w.river(p) > 0.0: c = Color("2f7fb0")
			img.set_pixel(x, y, Color(c.r, c.g, c.b))
		lock.lock()
		top[0] = maxf(top[0], high)
		for b: int in row: n[b] = n.get(b, 0) + row[b]
		lock.unlock(), side)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var land_ := 0
	for b: int in n: if b != World3.SEA and b != World3.CORAL: land_ += n[b]
	var out := []
	for b: int in n: if b != World3.SEA: out.append("%s %.1f" % [World3.NAMES[b], 100.0 * n[b] / maxi(land_, 1)])
	print("  ", name, ": sea %.0f%%, top %.1f, " % [100.0 - 100.0 * land_ / (side * side), top[0]], ", ".join(out))
	for m: Dictionary in w.marks:
		var q := Vector2i((m.pos - middle + Vector2.ONE * half) / step)
		if half < 200000.0: img.fill_rect(Rect2i(q - Vector2i(2, 2), Vector2i(4, 4)), Color.RED)
	img.fill_rect(Rect2i(Vector2i((w.start - middle + Vector2.ONE * half) / step) - Vector2i(3, 3), Vector2i(7, 7)), Color.WHITE)
	img.save_png("user://w4_%s.png" % name)

## The land goes on in every direction, fits together, and holds everything there is to find
func endless() -> void:
	await wait(0.1)
	var a: World4 = new_world(55)
	var b: World4 = new_world(55)
	check("the same world every time", str(a.marks) == str(b.marks) and a.start == b.start and a.marks.size() > 300, a.marks.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var found := {}
	var sea := 0
	var top := 0.0
	var deep := 0.0
	for i in 40000:
		var p := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * World4.REAL
		var h := a.height(p)
		var t := a.relief(p, h)
		top = maxf(top, t)
		deep = minf(deep, h)
		var n: String = World3.NAMES[a.biome_number(p, h, t)]
		if n in ["sea", "coral"]: sea += 1
		found[n] = p
	for m in a.marks: found[a.biome(m.pos)] = m.pos
	check("much more sea than land", sea > 24000 and sea < 33000, sea / 400.0)
	check("mountains and depths, and none beyond what can be drawn", top > 9.0 and top <= World4.PEAK and deep < -1.1 and deep > -1.6, [top, deep])
	check("every kind of land", World3.NAMES.slice(0, 18).all(func(n: String) -> bool: return found.has(n)), World3.NAMES.slice(0, 18).filter(func(n: String) -> bool: return not found.has(n)))
	var kinds := {}
	var ids := {}
	for n: String in found:
		var at := a.chunk_of(found[n])
		for x in range(-1, 2):
			for y in range(-1, 2):
				var list := a.things_of(at + Vector2i(x, y))
				if x == 0 and y == 0: check("%s comes out the same twice" % n, str(list) == str(b.things_of(at)))
				for t: Array in list:
					kinds[t[1].kind] = 1
					if ids.has(t[0]) and ids[t[0]] != t[1].pos or a.chunk_of(t[1].pos) != at + Vector2i(x, y) or t[0] >= Island.FIRST_SOWN: fails += 1
					ids[t[0]] = t[1].pos
	check("no two things share a number", fails == 0, ids.size())
	check("everything to gather", World3Kinds.things().keys().all(func(k: String) -> bool: return kinds.has(k)), World3Kinds.things().keys().filter(func(k: String) -> bool: return not kinds.has(k)))
	for c: Vector2i in [a.chunk_of(a.start), Vector2i(-1100, 900), Vector2i(1200, -1190)]:
		var one: Image = a.work(c).image
		var two: Image = a.work(c + Vector2i(1, 0)).image
		check("chunks fit at %s" % c, range(Island.SAMPLES).all(func(y: int) -> bool: return one.get_pixel(Island.SAMPLES - 1, y).is_equal_approx(two.get_pixel(0, y))))
	for i in 200:
		var u := rng.randf_range(-World4.REAL, World4.REAL)
		if a.inland(Vector2(World4.REAL, u)) > -20000.0 or a.inland(Vector2(u, World4.REAL)) > -20000.0: fails += 1
	check("open ocean where the world closes", fails == 0)
	for s: int in [4242, 777, 90210, 12, 31337]:
		var w: World4 = new_world(s)
		check("a beach to start on, seed %d" % s, w.start != Vector2.ZERO and w.biome(w.start) == "beach" and w.walkable(w.start) and w.inland(w.heart()) > 0.0 and w.start.distance_to(Vector2(w.pond_near(w.start).x, w.pond_near(w.start).y)) < 2600.0, w.start)
	var parts := []
	var out := {}
	var lock := Mutex.new()
	for k in 12:
		parts.append(WorkerThreadPool.add_task(func() -> void:
			var r := reach_part(a, k)
			lock.lock()
			out[k] = r
			lock.unlock()))
	for j: int in parts: WorkerThreadPool.wait_for_task_completion(j)
	check("one can walk nearly everywhere", out.values().min() > 0.7 and out.values().reduce(func(x: float, y: float) -> float: return x + y) / 12.0 > 0.9, out)
	print("[endless] failures: ", fails)
	get_tree().quit()

## Sailing over the edge, animals that sleep behind you, and caves under a far country
func around() -> void:
	bare_world(4242)
	var w: World4 = main.island
	var wilds: Wilds = main.animals.wilds
	check("a new game is a whole world", w.sort == 4)
	var t0 := Time.get_ticks_msec()
	main.set_process(false)
	wilds.look_ahead([main.me.position])
	while not wilds.queue.is_empty(): wilds.people(wilds.queue.pop_back())
	while not wilds.whole: wilds.spread(200000)
	var all: int = wilds.census().values().reduce(func(x: int, y: int) -> int: return x + y)
	check("far more animals than an island had", all > 45000, [all, main.animals.stored.size(), Time.get_ticks_msec() - t0])
	var regions: Array = main.animals.stored.keys()
	for r: Vector2i in regions: wilds.looked[r] = wilds.now()
	main.clock += 0.3
	t0 = Time.get_ticks_usec()
	var worst := 0
	for r: Vector2i in regions:
		var t1 := Time.get_ticks_usec()
		wilds.live(r)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
	print("[around] a third of a day for all of them: %.0f ms in %d regions, worst %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0, regions.size(), worst / 1000.0])
	t0 = Time.get_ticks_msec()
	main.save()
	print("[around] saved in %d ms, %d kB" % [Time.get_ticks_msec() - t0, FileAccess.get_file_as_bytes(Saves.path(main.number)).size() / 1000])
	# far away they sleep, and they are the same ones when somebody comes back
	var near_: Vector2i = main.animals.region(main.me.position)
	var who := {}
	for r: Vector2i in main.animals.stored: for e: Array in main.animals.stored[r]: if not e[1][3]: who[e[1][7].uid] = e[1][0]
	var from: Vector2 = main.me.position
	wilds.close.clear()
	wilds.plan([from + Vector2(-700000, 0)])
	check("nobody near, nobody awake", main.animals.stored.is_empty() and wilds.asleep.size() > 500, [main.animals.stored.size(), wilds.asleep.size()])
	wilds.plan([from])
	var t := {}
	for r: Vector2i in wilds.asleep.keys(): wilds.rouse(r)
	for r: Vector2i in main.animals.stored: for e: Array in main.animals.stored[r]: if not e[1][3]: t[e[1][7].uid] = e[1][0]
	check("they wake up as who they were", t == who, [t.size(), who.size()])
	main.set_process(true)
	await go(Vector2(World4.REAL - 40.0, 1234.0))
	main.me.position = Vector2(World4.REAL + 5.0, 1234.0)
	main.me.goal = main.me.position
	await wait(0.2)
	check("over the edge is the other side", main.me.position.x < -World4.REAL + 400.0 and absf(main.me.position.y - 1234.0) < 300.0, main.me.position)
	var c: Cave = Island.cave
	for l in [1, 2, 3]:
		var q: Vector2i = c.first if l < 3 else Vector2i.ZERO
		check("caves on level %d" % l, c.level(c.landing(l, q, 0.0)) == l and w.biome(c.landing(l, q, 0.0)).begins_with("cave"))
	var far := Vector2i.ZERO
	for x in range(-130, 130): if far == Vector2i.ZERO and c.mouth(Vector2i(x, 60)) != Vector2.INF: far = Vector2i(x, 60)
	check("far countries have caves too", far != Vector2i.ZERO and c.level(c.landing(1, far, 0.0)) == 1, far)
	done()

func reload() -> void:
	bare_world(4242)
	var number: int = main.number
	var at: Vector2 = main.me.position
	main.animals.wilds.look_ahead([at])
	for i in 60: main.animals.wilds.spread(20000)
	var n: int = main.animals.wilds.filled.size()
	main.save()
	main.stop()
	main.host_game("Hosty", 0, number)
	check("the same world opens again", main.island is World4 and main.island.start.distance_to(at) < 200.0 and main.animals.wilds.filled.size() >= n and n > 5, [n, main.animals.wilds.filled.size()])
	done()

## Pictures of the land itself. Needs a window
func see(p: Vector2, name: String, hour := 0.45) -> void:
	await go(p)
	main.clock = hour
	await wait(2.6)
	get_viewport().get_texture().get_image().save_png("user://w4_%s.png" % name)

func looks1() -> void: await _looks(["beach", "forest", "alpine", "badlands"])
func looks2() -> void: await _looks(["plains", "bamboo", "swamp", "snow"])
func looks3() -> void: await _looks(["redwood", "sea", "coral", "mangrove"])
func looks4() -> void: await _looks(["salt", "river", "border", "range"])
func _looks(which: Array) -> void:
	bare_world(4242)
	main.me.hide()
	for a: Actor in main.actors.values(): if a != main.me: main.drop_actor(a.id)
	main.hud.game.hide()
	main.zoom_by(0.75)
	var w: World4 = main.island
	for b: String in which:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 60000:
			var p := w.start + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 160000.0
			var fits := false
			match b:
				"river": fits = w.river(p) > 0.25 and w.biome(p) in ["forest", "plains"]
				"border": fits = w.biome(p) == "badlands" and w.biome(p + Vector2(420, 0)) in ["forest", "plains"]
				"range": fits = w.level(p) == 6 and w.level(p + Vector2(0, -500)) >= 8 and w.climate(p) < 0.2
				"sea": fits = w.biome(p) == "sea" and w.height(p) < -0.6
				_: fits = w.biome(p) == b and w.biome(p + Vector2(300, 0)) == b and (b == "coral" or w.walkable(p))
			if not fits: continue
			await see(p, b)
			break
	get_tree().quit()
