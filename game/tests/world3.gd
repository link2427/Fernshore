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
		if name != "lava" and range(6).any(func(k: int) -> bool: return w.biome(p + Vector2.from_angle(k * TAU / 6.0) * 330.0) != name): continue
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
	list["fall"] = ["forest", func(p: Vector2) -> bool: return range(9).any(func(k: int) -> bool: return w.cliff(p + Vector2(0, -k * 25)) == 1 and w.river(p + Vector2(0, -k * 25)) > 0.1)]
	list["river"] = ["forest", func(p: Vector2) -> bool: return w.river(p) > 0.1]
	main.mod.sky.force({"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0, "dust": 0.0, "heat": 0.0, "cloud": 0.0})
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
