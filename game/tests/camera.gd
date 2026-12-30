extends "res://tests/stride.gd"
# parts: turn, clicks
## The view and the mouse. show and speed need a window: --bot=camera:show saves a picture from many angles.

func push(which: MouseButton, down: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func slide(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by
	e.screen_relative = by
	e.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func place(p: Vector2) -> void:
	main.me.position = p
	main.me.goal = p
	main.camera.position = p

func set_view(yaw: float, pitch: float, zoom: float, first := false) -> void:
	var v: View = main.view
	v.first = first
	v.want_yaw = deg_to_rad(yaw)
	v.want_pitch = deg_to_rad(pitch)
	v.yaw = v.want_yaw
	v.pitch = v.want_pitch
	main.zoom = zoom
	main.camera.zoom = Vector2.ONE * zoom

func shot(name_of: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(Saves.dir)
	get_viewport().get_texture().get_image().save_png(Saves.dir.path_join("camera_%s.png" % name_of))

func done() -> void:
	main.stop()
	print("[camera] failures: ", fails)
	get_tree().quit()

## Pictures for the launcher, without the interface
func hero() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	main.hud.hide()
	main.mod.sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0}
	calm()
	var a: Actor = main.me
	a.bag = {"spear": 1}
	main.hold("spear")
	var i := 0
	for spot: Vector2 in [main.island.start, meadow()]:
		place(spot)
		main.clock = 0.44
		await wait(4.0)
		main.animals.make("bellower", spot + Vector2(-190, -230), 5.0)
		main.animals.make("bellower", spot + Vector2(-330, -300), 5.0)
		main.tell_all("fire", [900 + i, spot + Vector2(34, -10), 400.0])
		for look: Array in [[0.40, 150], [0.40, 190], [0.40, 235], [0.40, 20], [0.735, 150], [0.735, 20], [0.735, 270], [0.93, 190], [0.93, 20]]:
			main.clock = look[0]
			set_view(look[1], 11, 4.2)
			await wait(1.3)
			await shot("hero_%02d" % i)
			i += 1
	get_tree().quit()

## Frames a second once the land around has been made
func speed() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	main.clock = 0.40
	place(meadow())
	set_view(60, 13, 6.2)
	await wait(12.0)
	var f: Fog = main.mod.fog
	for k: Array in [["row", func() -> void: for x in Fog.N: f._measure(f.middle + Vector2i(x - 80, 20))], ["step", func() -> void: f.step(0.016)], ["look", func() -> void: f._look(f.high, f.spots, f.middle, main.me.position / Fog.CELL, 20.0, f._looks())]]:
		var t0 := Time.get_ticks_usec()
		for i in 20: k[1].call()
		print("[camera] fog %s %.2f ms" % [k[0], (Time.get_ticks_usec() - t0) / 20000.0])
	f._finish()
	for l: Array in [["overhead without fog", 0, 53, 2.3], ["low without fog", 200, 24, 2.6], ["overhead", 0, 53, 2.3], ["low", 200, 24, 2.6], ["shoulder", 60, 13, 6.2], ["eyes", 150, 2, 4.0]]:
		set_view(l[1], l[2], l[3], l[0] == "eyes")
		Prefs.set_it("fog", not l[0].contains("without"))
		await wait(2.0)
		var from := Engine.get_process_frames()
		var t := Time.get_ticks_usec()
		await wait(4.0)
		print("[camera] %s %.0f fps, %d draws, %.1f M triangles, process %.1f ms" % [l[0], (Engine.get_process_frames() - from) * 1e6 / (Time.get_ticks_usec() - t), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	get_tree().quit()

func turn() -> void:
	ready_field()
	main.set_process(true)
	calm()
	var a: Actor = main.me
	place(meadow())
	await wait(0.3)
	var v: View = main.view
	var mid := get_viewport().get_visible_rect().size * 0.5
	check("the game starts looking north from above", v.plain() and v.reach() == get_viewport().get_visible_rect().size / main.camera.zoom * 0.5)
	push(MOUSE_BUTTON_RIGHT, true, mid)
	slide(Vector2(2, 0))
	check("a small slip is still a click", not v.turning and v.want_yaw == 0.0)
	slide(Vector2(-PI * 0.5 / View.TURN - 2.0, -2000))
	check("holding the right button turns the view", v.turning and absf(v.want_yaw - PI * 0.5) < 0.05, v.want_yaw)
	check("down to the ground and no further", is_equal_approx(v.want_pitch, View.LOWEST))
	check("the pointer stays", v.cursor() == v.from and v.from != Vector2.ZERO)
	await wait(1.2)
	check("low down it is in perspective", v.depth() == 1.0 and is_equal_approx(v.pitch, View.LOWEST), v.pitch)
	push(MOUSE_BUTTON_RIGHT, false, mid)
	check("letting go ends it", not v.held and not v.turning)
	var spot := a.position
	press(KEY_W, true)
	await wait(0.6)
	press(KEY_W, false)
	var went := a.position - spot
	check("forward is where you look", went.x < -8.0 and absf(went.y) < 3.0, went)
	push(MOUSE_BUTTON_RIGHT, true, mid)
	check("the right button does not guard", not main.mod.hunt.brace)
	slide(Vector2(0, 4000))
	check("up to straight above", is_equal_approx(v.want_pitch, View.HIGHEST))
	push(MOUSE_BUTTON_RIGHT, false, mid)
	main.mod.build.pick("floor")
	push(MOUSE_BUTTON_RIGHT, true, mid)
	slide(Vector2(60, 0))
	push(MOUSE_BUTTON_RIGHT, false, mid)
	check("turning keeps what you are placing", main.mod.build.placing == "floor")
	push(MOUSE_BUTTON_RIGHT, true, mid)
	push(MOUSE_BUTTON_RIGHT, false, mid)
	check("a right click puts it away", main.mod.build.placing == "")
	var seen := []
	for i in View.KINDS.size():
		press(KEY_P, true)
		press(KEY_P, false)
		Input.flush_buffered_events()
		seen.append(v.kind)
	seen.sort()
	check("P goes through every view", seen == range(View.KINDS.size()), seen)
	v._take(3)
	await wait(1.0)
	for i in 14: v.wheel(1.12)
	check("the wheel goes in to your own eyes", v.first)
	v.wheel(1.0 / 1.12)
	check("and out again", not v.first)
	v.want_yaw = 0.0
	v._take(0)
	Prefs.set_it("view", 0)
	done()

func clicks() -> void:
	ready_field()
	main.set_process(true)
	calm()
	var a: Actor = main.me
	a.body.water = 100.0
	place(meadow())
	for id: int in main.island.near(a.position, 150.0): main.island.things[id].left = 0
	await wait(0.2)
	var pile: int = main.mod.objects.add("pile", a.position + Vector2(22, 8), {"bag": {"stone": 2}, "about": {}})
	press(KEY_E, true)
	await wait(0.3)
	press(KEY_E, false)
	check("E picks nothing up", a.hand_action.is_empty() and main.mod.objects.all.has(pile))
	await click(main.hud.game.on_screen(a.position + Vector2(-60, 0)))
	await hands_free()
	check("a click beside it still takes the nearest thing", have("stone") == 2, a.bag)
	var gate: int = main.mod.objects.add("wicket", a.position + Vector2(30, 0), {"t": 1, "done": true, "hp": 90.0, "level": 0})
	var other: int = main.mod.objects.add("pile", a.position + Vector2(-14, 6), {"bag": {"wood": 1}, "about": {}})
	await wait(0.2)
	await click(main.hud.game.on_screen(main.mod.objects.all[gate].pos + Vector2(0, -6)))
	check("a click on a gate opens it, although something else is nearer", a.hand_action.get("id") == gate, a.hand_action)
	await hands_free()
	main.mod.objects.remove(gate)
	main.mod.objects.remove(other)
	pile = main.mod.objects.add("pile", a.position + Vector2(16, 10), {"bag": {"stone": 1}, "about": {}})
	a.bag.spear = 1
	main.hold("spear")
	var beast := put("nestrobber", a.position + Vector2(44, 0))
	await wait(0.2)
	await click(main.hud.game.on_screen(beast.position))
	check("a click on an animal is a blow, not a pickup", main.mod.objects.all.has(pile) and a.hand_action.get("verb", "") != "object", a.hand_action)
	main.drop_actor(beast.id)
	done()

const LOOKS := [["home", 0, 53, 2.3], ["east", 90, 53, 2.3], ["north", 180, 53, 2.3], ["down", 40, 88, 1.7], ["tilt", 30, 38, 2.3],
	["low", 200, 24, 2.6], ["shoulder", 60, 13, 6.2], ["shoulder2", 240, 9, 6.2], ["ground", 330, 4, 4.0], ["eyes", 150, 2, 4.0], ["eyes_down", 150, 60, 4.0]]

func show() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	main.clock = 0.40
	main.mod.sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0}
	var a: Actor = main.me
	a.bag = {"spear": 1, "torch": 1, "axe": 1}
	main.hold("spear")
	place(meadow())
	for i in 3: main.animals.make(["bellower", "fernback", "duskrunner"][i], a.position + Vector2.from_angle(i * 2.1) * (120.0 + i * 60.0), 5.0)
	main.mod.objects.add("lodge" if Buildings.KINDS.has("lodge") and not Buildings.KINDS.lodge.has("parts") else "leanto", a.position + Vector2(-90, -60), {"t": 0, "done": true, "hp": 120.0, "q": [], "out": {}})
	await wait(3.0)
	for l: Array in LOOKS:
		set_view(l[1], l[2], l[3], l[0].begins_with("eyes"))
		await wait(1.4)
		await shot(l[0])
		print("[camera] ", l[0], " fps ", Engine.get_frames_per_second(), " chunks ", main.scenery.shown.size())
	main.clock = 0.98
	set_view(60, 10, 5.0)
	await wait(1.0)
	await shot("night")
	main.clock = 0.27
	await wait(1.0)
	await shot("dawn")
	place(main.island.start)
	main.clock = 0.45
	for l: Array in [["shore", 180, 12, 3.0], ["shore2", 0, 20, 2.0]]:
		set_view(l[1], l[2], l[3])
		await wait(3.0)
		await shot(l[0])
	print("[camera] pictures in ", ProjectSettings.globalize_path(Saves.dir), "  failures: ", fails)
	get_tree().quit()

## Pictures of the fog: --bot=camera:veil
func veil() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	main.clock = 0.42
	main.mod.sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "fog": 0.0}
	calm()
	await wait(2.0)
	var home: Vector2 = main.me.position
	var spot := meadow()
	place(home)
	set_view(0, 53, 2.3)
	await wait(1.5)
	await shot("veil_start")
	set_view(0, 53, 1.35)
	await wait(1.0)
	await shot("veil_wide")
	var mid := get_viewport().get_visible_rect().size * 0.5
	Input.warp_mouse(Vector2(mid.x * 1.95, mid.y))
	await wait(0.6)      # the jump itself must not count as a drag
	push(MOUSE_BUTTON_RIGHT, true, Vector2(mid.x * 1.95, mid.y))
	await wait(2.2)
	print("[camera] scouting ", main.view.scouting, " ", main.ahead)
	await shot("veil_scout")
	push(MOUSE_BUTTON_RIGHT, false, mid)
	await wait(1.5)
	await shot("veil_after")
	place(spot)
	set_view(200, 24, 2.6)
	await wait(2.5)
	await shot("veil_low")
	push(MOUSE_BUTTON_RIGHT, true, mid)
	await wait(2.5)
	await shot("veil_low_scout")
	push(MOUSE_BUTTON_RIGHT, false, mid)
	set_view(20, 12, 5.0)
	await wait(1.5)
	await shot("veil_shoulder")
	main.clock = 0.98
	set_view(0, 53, 1.35)
	await wait(1.5)
	await shot("veil_night")
	get_tree().quit()
