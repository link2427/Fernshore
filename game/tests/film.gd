extends "res://tests/stride.gd"
## A short film of the game, to show what is new. Not a test. Godot writes it with --write-movie.
## --bot=film:run, --bot=film:camp and --bot=film:drought

var caption: Label
var numbers: Label
var showing := false

func _process(_dt: float) -> void:
	if not showing or not main.me: return
	var d: Dictionary = main.mod.medical.of(main.me).adapt
	numbers.text = "Work burns energy and makes muscles sore:  energy %d   sore arm %.1f%%" % [main.me.body.energy, d.sore.right_arm * 100.0]

func clear_eyes() -> void:      # the one who watches is dead, so that nothing runs from them: without the look of it
	for k: String in ["gone", "low", "fear"]: main.mod.fx.look.set_shader_parameter(k, 0.0)

## Open ground, where feet can be seen
func open_field() -> Vector2:
	for want: String in ["beach", "badlands", "plains"]:
		for i in 4000:
			var p: Vector2 = main.island.start + Vector2.from_angle(i * 2.4) * (300.0 + i * 6.0)
			var free := true
			for x in range(-3, 9):
				for y in range(-4, 6):
					var q := p + Vector2(x, y) * 60.0
					if not main.island.walkable(q) or main.island.biome(q) != want: free = false
				if not free: break
			if not free: continue
			for x in range(-1, 3): for y in range(-1, 2):
				for id: int in main.island.near(p + Vector2(x * 260, y * 260), 230.0): if main.island.things[id].kind != "tuft": main.island.unsow(id)
			print("[film] ", want, " ", p)
			return p
	return meadow()

func titles() -> void:
	RenderingServer.frame_pre_draw.connect(clear_eyes)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	for i in 2:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 34 if i == 0 else 24)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 9)
		l.position = Vector2(44, 34 if i == 0 else 84)
		layer.add_child(l)
		if i == 0: caption = l
		else: numbers = l

func look_at_place(p: Vector2, close: float) -> void:
	main.me.position = p
	main.me.goal = p
	main.camera.position = p
	main.zoom = close
	main.camera.zoom = Vector2.ONE * close

func run() -> void:
	ready_field()
	var spot := open_field()
	titles()
	main.hud.game.hide()
	main.me.hide()
	main.animals.refill = 1e9
	main.me.dead = true
	main.me.back = 1e9
	look_at_place(spot, 2.0)
	main.set_process(true)
	caption.text = ""
	await wait(3.0)
	main.set_process(false)
	var dt := 1.0 / 30.0
	caption.text = "Running, turning and stopping now take effort"
	var prey := put("bellower", spot + Vector2(40, 0))
	var pack := []
	for i in 3: pack.append(put("duskrunner", spot + Vector2(-90 - i * 34, -34 + i * 32)))
	var way := 0.0
	for i in 270:
		way = 0.0 if i < 60 else 1.5 if i < 120 else PI if i < 185 else -1.7
		if i < 230: tick(prey, Vector2.from_angle(way), 95.0, dt)
		else: tick(prey, Vector2.ZERO, 0.0, dt)
		for k in 3:
			var b: Actor = pack[k]
			b.mind.do = "chase"
			var to: Vector2 = prey.position + Vector2.from_angle(prey.view + PI + (k - 1) * 0.8) * (64.0 + 14.0 * k)
			tick(b, to - b.position if i < 235 else Vector2.ZERO, clampf(b.position.distance_to(to) * 2.4, 30.0, 104.0), dt)
		look_at_place(main.me.position.lerp(prey.position + Vector2(0, 10), 0.10), 2.0)
		main.wild.set_process(true)
		await get_tree().process_frame
	for a: Actor in pack + [prey]: main.drop_actor(a.id)
	caption.text = "Heavy ones need longer to start, turn and stop"
	var king := put("old_king", spot + Vector2(-60, 40))
	look_at_place(king.position, 1.25)
	for i in 250:
		var s := Species.of("old_king")
		var go := i > 15 and i < 205
		tick(king, Vector2.RIGHT if i < 95 else Vector2(-0.8, 1.0) if i < 165 else Vector2(-1, -0.3) if go else Vector2.ZERO, s.walk * 1.4 if i < 50 else s.run, dt)
		if not go: king.moving = king.mind.v > 0.0
		look_at_place(main.me.position.lerp(king.position, 0.12), 1.25)
		await get_tree().process_frame
	print("[film] failures: 0")
	get_tree().quit()

## A hut, two people, a kill that goes limp and is taken apart, and a herd that keeps out of each other's way
func camp() -> void:
	ready_field()
	var spot := open_field()
	titles()
	main.hud.game.hide()
	main.animals.refill = 1e9
	look_at_place(spot, 3.4)
	main.set_process(true)
	for k: String in Items.ORDER: main.mod.craft.of(main.me).seen[k] = true
	for k: String in Catalogue.SKILLS: main.mod.craft.of(main.me).skills[k] = 0.4
	main.me.bag = {"digging_stick": 1, "axe": 1}
	var things := [["hut", Vector2(-30, -46)], ["firepit", Vector2(62, -52)], ["tanning_rack", Vector2(-108, 20)], ["bench", Vector2(104, -44)]]
	for r: Array in things:
		var b := main.mod.build as Module
		main.ask("build_put", [r[0], b.snap(r[0], spot + r[1], 0), 0, {}])
	for o: Dictionary in main.mod.objects.all.values():
		if not Buildings.KINDS.has(o.kind): continue
		o.data.left = {}
		main.mod.build._finish(o)
		if Buildings.KINDS[o.kind].has("burn"): o.data.burn = main.mod.build.now() + 400.0
		main.mod.objects.changed(o.id)
	var friend: Actor = main.add_player(2, "Bryn")
	friend.position = spot + Vector2(44, -14)
	friend.goal = friend.position
	main.me.bag = {"axe": 1}
	main.hold("axe")
	main.me.position = spot + Vector2(6, 2)
	main.me.goal = main.me.position
	caption.text = ""
	await wait(3.0)
	caption.text = "Hides, wattle and mud, stone and lashed poles"
	await wait(5.0)
	var a: Actor = main.animals.make("bellower", spot + Vector2(70, 44), 5.0)
	a.mind.stuck = 99.0
	await wait(1.0)
	caption.text = "The dead go limp, and blood lands on the ground"
	for i in 3:
		main.tell_all("hurt", [a.id, a.position + Vector2(-6, 2), 16, "cut", Vector2(-1, 0.4).rotated(i * 0.9)])
		await wait(0.35)
	main.animals._die(a, main.me)
	await wait(4.5)
	caption.text = "Meat, hide and bone come off piece by piece"
	main.me.position = a.position + Vector2(-20, 0)
	main.me.goal = main.me.position
	showing = true
	for i in 26:
		if a.mind.loot.is_empty(): break
		main.ask("use")
		await until(func() -> bool: return main.me.hand_action.is_empty(), 6.0)
		for n in 2: for k: String in a.mind.loot.keys():      # the film skips two cuts out of three
			a.mind.loot[k] -= 1
			if a.mind.loot[k] <= 0: a.mind.loot.erase(k)
			main.animals.ready(a)
			break
		if i > 6: break
	print("[film] opened ", a.traits.get("opened"))
	await wait(1.5)
	showing = false
	numbers.text = ""
	caption.text = "Hold the middle button to look further that way"
	var push := func(down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_MIDDLE
		e.pressed = down
		e.position = get_viewport().get_visible_rect().size * Vector2(0.97, 0.6)
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	push.call(true)
	await wait(2.4)
	push.call(false)
	await wait(1.6)
	main.drop_actor(a.id)
	caption.text = "Dinosaurs are solid: they push each other aside"
	main.me.dead = true
	main.me.back = 1e9
	main.me.hide()
	friend.hide()
	look_at_place(spot + Vector2(130, 130), 2.0)
	await wait(0.3)
	var herd := []
	for i in 5: herd.append(main.animals.make("bellower", main.me.position + Vector2.from_angle(i * 1.26) * 16.0, 5.0))
	herd.append(main.animals.make("mirehorn", main.me.position, 6.0))
	for b: Actor in herd: b.mind.tame = {}
	main.animals._count_all()
	await wait(6.0)
	print("[film] failures: 0")
	get_tree().quit()

func drought() -> void:
	main.host_game("Hosty", 4242)
	titles()
	var sky: Weather = main.mod.sky
	var n: Nature = main.mod.nature
	main.hud.game.hide()
	main.me.hide()
	main.me.dead = true
	main.me.back = 1e9
	for a: Actor in main.actors.values(): if a != main.me: main.drop_actor(a.id)
	main.animals.refill = 1e9
	var q: Vector3 = main.island.pond_near(main.island.start)
	var mid := Vector2(q.x, q.y)
	sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0, "cloud": 0.0, "dust": 0.0}
	sky.reserve = 0.72
	look_at_place(mid + Vector2(0, 20), 1.25)
	main.clock = 0.42
	caption.text = ""
	await wait(4.0)
	n._round()
	for c: Vector2i in n.active: n.cell(c)
	var herd := []
	for i in 9:
		var kind: String = ["fernback", "bellower", "fernback"][i % 3]
		var p := mid + Vector2.from_angle(i * 0.7) * (q.z + 60.0 + 22.0 * (i % 3))
		if not main.island.walkable(p): continue
		var a: Actor = main.animals.make(kind, p, 4.0)
		a.mind.home = p
		a.mind.herd = 5 + i % 3
		a.mind.wet = 34.0 + 7.0 * i
		a.mind.full = 30.0 + 10.0 * i
		a.mind.rest = 100.0
		herd.append(a)
	var days := 0.0
	const BOLT := 560
	const RAIN := 800
	for i in 1140:
		main.clock = 0.42 + 0.06 * sin(i * 0.004)
		var step := 1.0 if i <= 60 or i >= BOLT and i < RAIN else 9.5 if i < BOLT else 8.0
		if i == BOLT: sky._bolt(mid + Vector2(250, -60), 1.0)
		if i > BOLT and i < RAIN and i % 5 == 0:
			sky.host_step(0.4)
			sky._spread()
		if i >= RAIN and i % 4 == 0 and not sky.burning.is_empty():      # it burns down, and nothing new catches
			sky.host_step(1.0)
			sky._spread()
		if i == RAIN: sky.forced = {"rain": 0.9, "snow": 0.0, "storm": 0.0, "fog": 0.0}
		if i == RAIN + 190: sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0, "cloud": 0.1}
		days += step / main.DAY
		sky._basin(step)
		n.host_step(step)
		var alive := 0
		for a: Actor in herd:
			if not is_instance_valid(a) or a.dead: continue
			alive += 1
			var m := a.mind
			m.rest = 100.0
			var fast := 1.7 if i > 60 else 0.0
			m.full = maxf(-125.0, m.full - fast * 0.25)
			m.wet = maxf(0.0, m.wet - fast * 0.11)
			if m.full <= -120.0 or m.wet <= 0.0: a.hp -= fast * 0.0036 * Species.of(a.kind).hp
		var green := 0.0
		var many := 0
		for id: int in n.life:
			if main.island.things.has(id) and main.island.things[id].kind != "tree" and main.island.things[id].pos.distance_to(mid) < 900.0:
				green += n.life[id][1]
				many += 1
		var stand := 0
		for id: int in n.dead: if main.island.things.has(id) and main.island.things[id].kind == "tree" and main.island.things[id].pos.distance_to(mid) < 900.0: stand += 1
		var young := 0
		for id: int in main.island.sown: if main.island.sown[id][1].distance_to(mid) < 900.0: young += 1
		caption.text = "Life around the pool" if i < 60 else "No rain" if i < 250 else "The pool dries up, plants wither and animals starve" if i < BOLT else "Dry lightning starts a wildfire" if i < RAIN else "Rain puts it out" if i < RAIN + 90 else "Dead trees stay dead. Seeds come up around them"
		numbers.text = "Day %d    Water %d%%    Leaves %d%%    Animals %d    Dead trees %d    Seedlings %d" % [1 + int(days), roundi(sky.reserve * 100.0), roundi(100.0 * green / maxi(1, many)), alive, stand, young]
		if OS.has_environment("SHOTS") and i % 70 == 10: get_viewport().get_texture().get_image().save_png("user://dry_%04d.png" % i)
		look_at_place(mid + Vector2(0, 20), 1.25)
		await get_tree().process_frame
	print("[film] ", days, " failures: 0")
	get_tree().quit()

## Close look at animals falling, one after the other, in mid-stride
func falls() -> void:
	ready_field()
	var spot := open_field()
	titles()
	main.hud.game.hide()
	main.me.hide()
	main.animals.refill = 1e9
	main.me.dead = true
	main.me.back = 1e9
	look_at_place(spot, 3.0)
	main.set_process(true)
	await wait(1.5)
	main.set_process(false)
	caption.text = "The dead go limp"
	for kind: String in ["bellower", "old_king", "mirehorn"]:
		var a := put(kind, spot + Vector2(-60, 0))
		look_at_place(spot, 2.0 if kind == "old_king" else 3.0)
		for i in 135:
			if i < 30: tick(a, Vector2.RIGHT, Species.of(kind).walk * 1.6, 1.0 / 30.0)
			else:
				if i == 30: main.animals._die(a, null)
				a._process(1.0 / 30.0)
			main.wild.set_process(true)
			await get_tree().process_frame
		print("[film] ", kind, " died at frame ", Engine.get_frames_drawn() - 105)
		main.drop_actor(a.id)
	print("[film] failures: 0")
	get_tree().quit()

## Looking far with the right button
func far() -> void:
	ready_field()
	var spot := open_field()
	titles()
	caption.text = "Hold the middle button to look far"
	main.me.position = spot
	main.me.goal = spot
	look_at_place(spot, main.ZOOM)
	main.set_process(true)
	await wait(1.0)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_MIDDLE
	e.pressed = true
	e.position = get_viewport().get_visible_rect().size * Vector2(0.98, 0.5)
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.warp_mouse(e.position)
	for i in 150:
		await get_tree().process_frame
		if i % 30 == 0: print("[film] ahead ", main.ahead.round(), " fps ", Engine.get_frames_per_second())
	print("[film] failures: 0")
	get_tree().quit()

## A spear going in, a slow piece of butchering, and creeping up
func stab() -> void:
	ready_field()
	var spot := open_field()
	titles()
	var me: Actor = main.me
	me.position = spot
	me.goal = spot
	me.bag = {"spear": 1, "knife": 1}
	main.hold("spear")
	look_at_place(spot, 4.2)
	main.zoom = 4.2
	main.set_process(true)
	var a: Actor = main.animals.make("bellower", spot + Vector2(58, 4), 3.0)
	a.mind.stuck = 999.0
	a.face(Vector2.DOWN)
	a.aim = PI / 2.0
	caption.text = "stab"
	await wait(0.6)
	for i in 3:
		a.mind.wait = 99.0
		a.mind.panic = 0.0
		main.mod.hunt.again = 0.0
		main.ask("hit", a.position - me.position)
		for f in 30:
			await get_tree().process_frame
			a.mind.wait = 99.0
		print("[film] inside ", a.mind.inside, " hp ", a.hp)
	a.mind.inside = {"vessel": 0.8, "at": Vector2(0, 8)}
	main.animals._live(a, 0.1)
	await wait(1.5)
	caption.text = "butcher"
	main.animals._die(a, me)
	await wait(1.0)
	main.hold("knife")
	await wait(0.3)
	me.position = a.position + Vector2(-30, 6)
	me.goal = me.position
	main.mod.labour._start(me, {"do": "butcher", "id": a.id}, "work", a.position, 26.0)
	print("[film] stroke ", me.hand_action.get("duration"), " ", me.hand_action.get("strokes"))
	await wait(5.0)
	main.drop_actor(a.id)
	print("[film] failures: 0")
	get_tree().quit()

func creep() -> void:
	ready_field()
	var spot := open_field()
	titles()
	var me: Actor = main.me
	look_at_place(spot, 3.2)
	main.zoom = 3.2
	main.set_process(true)
	caption.text = "creep"
	if main.hud.open != "": main.hud.close_screen()
	var b: Actor = main.animals.make("fernback", spot + Vector2(130, -10), 3.0)
	b.mind.full = 20.0
	var e := InputEventKey.new()
	e.physical_keycode = KEY_CTRL
	e.pressed = true
	Input.parse_input_event(e)
	for i in 90:
		main.mod.sky.wind = Vector2(-0.6, 0.1)
		if i == 0: me.face(Vector2.RIGHT)
		if i == 40: b.mind.wary = 0.6
		if i == 65: b.mind.wary = 1.0
		await get_tree().process_frame
	print("[film] failures: 0")
	get_tree().quit()

## Every way an animal attacks
func assault() -> void:
	ready_field()
	var spot := open_field()
	titles()
	main.hud.game.hide()
	main.set_process(true)
	if main.hud.open != "": main.hud.close_screen()
	await wait(0.4)
	main.set_process(false)
	main.me.position = spot + Vector2(34, 4)
	main.me.goal = main.me.position
	for e: Array in [["palecrest", "kick", 4.2], ["duskrunner", "pounce", 3.4], ["mirehorn", "hook", 2.6], ["old_king", "snap", 1.9]]:
		caption.text = e[0] + " " + e[1]
		var a: Actor = main.animals.make(e[0], spot + Vector2(-70 if e[1] == "pounce" else -40, 0), 5.0)
		a.face(Vector2.RIGHT)
		main.camera.position = spot
		main.camera.zoom = Vector2.ONE * e[2]
		a.set_process(false)
		for i in 8:
			a._process(0.05)
		var long: float = main.animals.Assault.long(e[1], a)
		print("[film] ", caption.text, " at ", Engine.get_frames_drawn(), " for ", roundi(long * 30.0))
		main._told("swing", [a.id, e[1], long, 1.0])
		for i in roundi(long * 30.0) + 3:
			var u := i / (long * 30.0)
			if u > 0.24 and u < 0.6: a.position.x += {"snap": 1.6, "pounce": 8.0, "hook": 1.8}.get(e[1], 0.0)
			a._process(1.0 / 30.0)
			main.wild.set_process(true)
			await get_tree().process_frame
		main.drop_actor(a.id)
	print("[film] failures: 0")
	get_tree().quit()
