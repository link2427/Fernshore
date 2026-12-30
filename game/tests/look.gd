extends "res://tests/bot.gd"
# parts: gallery, poses, play, walk, marks, voices, mix, dress1+dress2
## The interface, the people, effects and sound. Pictures: run windowed, --bot=look:gallery and so on; add --size=2560x1440 for a bigger window.

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var s := a.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(int(s[0]), int(s[1]))
			tag = "_" + s[1]
	super()
var tag := ""

func pic(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await wait(0.35)
	await shot("look_" + n + tag)

func open_land(near: Vector2) -> Vector2:
	for i in 500:
		var p: Vector2 = main.island.land_near(main.animals.rng, near, 60.0, 1500.0)
		if main.island.ground(p) == Island.GRASS and main.island.near(p, 90.0).is_empty() and main.island.near(p, 330.0).size() > 6: return p
	return near

## Every part of the interface once
func gallery() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	calm()
	Items.add("look_thing", "Mystery", {"weight": 1.5, "about": "Nobody knows."})
	var said := []
	var hit := func(what: Variant = "press") -> void: said.append(what)
	var grid := UI.items([{"item": "berries", "n": 12}, {"item": "axe", "wear": 0.8, "chosen": true}, {"item": "spear", "wear": 0.15}, {"item": "torch", "locked": true}, {"item": "look_thing", "n": 3, "key": "4"}, {"item": ""}, {"item": ""}, {"item": ""}], hit, 4)
	var rows := UI.column([UI.row_button("axe", "Axe", "Ready", hit, UI.badge("2 kg", UI.QUIET, "load"), true), UI.row_button("spear", "Spear", "Needs 2 sticks", hit, UI.picture("lock", 16, UI.QUIET)), UI.row_button("friend", "Buddy", "", hit, UI.badge("Host", UI.GOOD))], 4)
	(rows.get_child(1) as UIRow).disabled = true
	var box: LineEdit = UI.search(hit)
	var left := UI.column([
		UI.section("Buttons", UI.flow([UI.button("Craft", hit, "main", "craft"), UI.button("Open", hit), UI.button("Later", hit, "quiet"), UI.button("Delete", hit, "danger", "trash"), UI.icon_button("settings", hit)])),
		UI.section("Items", grid), UI.section("List", rows), UI.section("Prompt", UI.row([UI.prompt("Click", "Milk goat"), UI.key("Tab"), UI.badge("New", UI.WARN)]))], 16)
	var step: Array = [0]
	var meter: UIMeter = UI.meter("health", 72, 100.0, Color.TRANSPARENT, "72")
	var right := UI.column([
		UI.section("Values", UI.column([meter, UI.meter("water", 30, 100.0, Color.TRANSPARENT, "30%"), UI.stat("time", "Pulse", "88"), UI.stat("load", "Load", "24.5 kg", UI.WARN)])),
		UI.section("Fields", UI.column([UI.field("Volume", UI.slider(0.6, 0.0, 1.0, hit)), UI.field("Shake", UI.toggle(true, hit)), UI.field("Hunger", UI.choice(["Mild", "Normal", "Harsh"], 1, hit)), UI.field("Amount", UI.stepper(3, 0, 9, func(n: int) -> void: step[0] = n)), box])),
		UI.section("Round", UI.row([UI.gauge("health", Color.TRANSPARENT, 58), UI.gauge("stamina"), UI.gauge("water"), UIEffect.new("cold")])),
		UI.empty("No friends yet", "friends")], 16)
	var g: Array = right.find_children("*", "UIGauge", true, false)
	if g.is_empty(): g = right.get_child(2).get_child(1).get_children().filter(func(n: Node) -> bool: return n is UIGauge)
	g[0].put(0.62)
	g[1].put(0.18)
	(right.get_child(2).get_child(1).get_child(3) as UIEffect).put("cold", "Freezing", 0.8, [["warmth", "33.1 °C"]])
	main.hud.add_screen("gallery", {"title": "Parts", "sign": "bag", "build": func() -> Control: return UI.tabs([["All", UI.split(left, right)], ["Empty", UI.empty("Nothing here", "bag")]])})
	main.hud.toggle_screen("gallery")
	await wait(0.3)
	check("the window is open", main.hud.open == "gallery" and main.hud.frame.is_visible_in_tree())
	var stage: Rect2 = Rect2(Vector2.ZERO, main.hud.game.size)
	check("and fits on the screen", stage.encloses(main.hud.frame.get_rect()), main.hud.frame.get_rect())
	var t: UIToasts = main.hud.game.toasts
	var before := t.get_child_count()      # the island may already have announced a species
	main.hud.note("+1 Stick")
	main.hud.note("+2 Stick")
	main.hud.note("+1 Stone")
	main.hud.note("Buddy has joined.")
	check("the same things add up", t.get_child_count() == before + 3 and t.known["Stick"].count.text == "+3", t.known.keys())
	await pic("gallery")
	await click(button("Craft", main.hud.frame).get_global_rect().get_center())
	check("a button works", said == ["press"], said)
	await click(rows.get_child(0).get_global_rect().get_center())
	check("a row works", said.size() == 2)
	await click(rows.get_child(1).get_global_rect().get_center())
	check("a greyed out row does not", said.size() == 2)
	await click(grid.slots[0].get_global_rect().get_center())
	check("a slot says which item", said.back() == "berries", said)
	await click(right.get_child(1).get_child(1).get_child(3).get_child(1).get_child(2).get_global_rect().get_center())
	check("the stepper steps", step[0] == 4, step)
	for n: String in ["health", "stamina", "energy", "water", "protein", "warmth", "blood", "sleep", "sick", "bleeding", "wet", "cold", "heat", "broken_bone", "load", "wind", "time", "sun", "moon", "rain", "snow", "friend", "danger", "lock", "search", "close", "left", "right"]:
		if not UI.has_icon(n): check("there is a sign for " + n, false)
	check("an unknown name gets a plain mark", UI.icon("no such thing") != null and not UI.has_icon("no such thing"))
	var tip: Control = UI.item_tip("berries")
	check("a tooltip can be made", tip.get_child_count() > 2)
	tip.free()
	var yes := []
	var d := UI.confirm("Delete island 3?", "Delete", func() -> void: yes.append(1), "It cannot be brought back.")
	await wait(0.2)
	await pic("dialog")
	check("a question keeps the player still", main.hud.typing())
	await click(button("Delete", d).get_global_rect().get_center())
	check("yes does it", yes == [1] and not is_instance_valid(d))
	main.hud.close_screen()
	main.me.bag = {"axe": 1, "spear": 1, "torch": 1}
	main.hud.game.tool_wheel()
	if main.hud.game.wheel:
		main.hud.game.wheel.set_process(false)
		main.hud.game.wheel.at = 1
		main.hud.game.set_process(false)
		await pic("wheel")
		main.hud.game.wheel.pick()
		main.hud.game.set_process(true)
	check("the wheel takes the tool in hand", main.me.hold == "axe", main.me.hold)
	for s: Vector2 in [Vector2(1280, 720), Vector2(960, 540), Vector2(2400, 1000)]:      # it all stays on the screen, whatever its size
		main.hud.game.size = s
		main.hud.toggle_screen("craft")
		await wait(0.1)
		check("crafting fits in %s" % s, Rect2(Vector2.ZERO, s).encloses(main.hud.frame.get_rect()), main.hud.frame.get_rect())
		main.hud.close_screen()
	print("[gallery] failures: ", fails)
	get_tree().quit()

## All movements, clothes, tools and marks
func poses() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	calm()
	main.clock = 0.42
	var at := open_land(main.island.start)
	main.me.position = at + Vector2(0, 150)
	main.camera.position = at
	main.set_process(false)
	main.camera.zoom = Vector2(2.6, 2.6)
	main.camera.position = at
	main.camera.reset_smoothing()
	main.scenery.fill(at)
	main.hud.game.hide()
	for n in main.entities.get_children(): if n is Thing: n.hide()
	var all := []
	for a: Actor in main.actors.values(): if a != main.me: a.hide()
	var sets := [
		{}, {"moving": true}, {"moving": true, "running": true}, {"traits": {"crouch": true}}, {"traits": {"crouch": true}, "moving": true}, {"traits": {"crawl": true}, "moving": true}, {"traits": {"swim": true}}, {"traits": {"climb": true}},
		{"traits": {"carry": "axe"}}, {"traits": {"sleep": true}}, {"do": "stagger"}, {"do": "eat"}, {"traits": {"dodge": true}}, {"hold": "spear", "traits": {"aim": true}}, {"hold": "bow", "traits": {"aim": true}}, {"traits": {"faint": 1.0}},
		{"traits": {"sit": true}}, {"dead": true}, {"swing": 0.9, "hold": "axe"}, {"swing": 0.5, "hold": "axe"}, {"swing": 0.1, "hold": "axe"}, {"hold": "torch"}, {"hold": "stone_pick"}, {"hold": "bronze_hammer"},
		{"traits": {"clothes": {"body": "fur_coat", "head": "fur_hood", "legs": "hide_trousers"}}}, {"traits": {"clothes": {"body": "bone_armour", "head": "bone_helmet", "back": "leather_pack"}}}, {"traits": {"clothes": {"head": "straw_hat", "back": "basket"}}}, {"traits": {"clothes": {"body": "leather_shirt", "head": "leather_cap", "back": "quiver"}}, "hold": "bow"},
		{"traits": {"wounds": ["left_arm", "right_leg", "chest", "head"]}}, {"traits": {"bandage": ["left_arm", "right_leg", "chest", "head"]}}, {"traits": {"splint": ["left_leg", "right_arm"]}}, {"traits": {"mud": 0.8, "wet": 1.0}},
		{"traits": {"beard": 2}, "look": {"skin": 1, "hair": 0, "tone": 3, "beard": true}}, {"traits": {"beard": 4}, "look": {"skin": 4, "hair": 0, "tone": 1, "beard": true}}, {"look": {"skin": 5, "hair": 5, "tone": 1, "cloth": 4}}, {"look": {"skin": 2, "hair": 2, "tone": 4, "cloth": 2}},
		{"fat": 30.0}, {"muscle": 44.0}, {"fat": 5.0, "muscle": 18.0}, {"traits": {"burnt": 1.0}}, {"traits": {"pale": 1.0}}]
	for i in sets.size():
		var s: Dictionary = sets[i]
		var a: Actor = main.add_player(100 + i, "P%d" % i)
		a.position = at + Vector2((i % 11 - 5) * 42.0, (i / 11 - 1.5) * 62.0 + 14.0)
		a.goal = a.position
		a.turn = [1, 2, 3, 0, 2, 5, 1, 6][i % 8]
		a.view = a.turn * PI / 4.0
		a.traits = s.get("traits", {}).duplicate()
		if s.has("look"): a.traits.look = s.look
		a.hold = s.get("hold", "")
		a.moving = s.get("moving", false)
		if s.get("running", false):
			a.local = true
			a.running = true
			a.aim = 1.0
		a.dead = s.get("dead", false)
		a.body.fat = s.get("fat", 9.0)
		a.body.muscle = s.get("muscle", 28.0)
		all.append([a, s])
	var until := Time.get_ticks_msec() + 1500      # time to flow into the pose
	while Time.get_ticks_msec() < until:
		for e: Array in all:
			if e[1].has("swing"): e[0].swing = e[1].swing + 0.1
			if e[1].has("do"): e[0].play(e[1].do, 5.0)
			if e[1].has("moving"):
				e[0].go = 1.0
				e[0].run = 1.0 if e[1].has("running") else 0.0
			e[0].walk = 0.3
		await get_tree().process_frame
	var want := {0: "", 2: "run", 3: "crouch", 4: "sneak", 5: "crawl", 6: "swim", 7: "climb", 8: "carry", 9: "sleep", 10: "stagger", 11: "eat", 12: "dodge", 13: "aim", 14: "draw", 15: "faint", 16: "sit", 17: "dead", 18: "hit"}
	for i: int in want: if want[i] != "" and all[i][0].pose != want[i]: check("pose " + want[i], false, all[i][0].pose)
	check("every pose is chosen", true)
	check("a fur coat is a layer", all[24][0].layers.has("coat") and all[24][0].layers.coat.visible and all[24][0].layers.hat.visible)
	check("an unknown tool has a stand-in", all[23][0].held_kind() == "hammer" and (all[23][0].held.visible or all[23][0].held_behind.visible))
	check("bandages know their place", all[29][0].limb("right_leg").size() == 3)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await shot("look_poses" + tag)
	var a: Actor = all[0][0]
	a.aim = 0.0
	await until(func() -> bool: return absf(angle_difference(a.view, 0.0)) < 0.02)
	a.aim = 2.6
	var ways := {}
	var jump := 0.0
	var last := a.view
	for i in 400:
		# process_frame fires before Actor._process. This turn uses the current
		# step's dt, which can differ substantially from the next frame's.
		var step_time := get_process_delta_time()
		await get_tree().process_frame
		jump = maxf(jump, absf(angle_difference(last, a.view)) / maxf(step_time, 0.001))
		last = a.view
		ways[a.way16] = true
		if absf(angle_difference(a.view, a.aim)) < 0.02: break
	check("turns all the way round smoothly", ways.size() >= 7 and jump < 14.0, [ways.size(), jump])
	print("[poses] failures: ", fails)
	get_tree().quit()

## The signs while playing
func play() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	calm()
	await wait(0.6)
	var hud: Hud = main.hud
	check("no meters while all is well", not hud.game.meters.Water.gauge.visible and not hud.game.meters.Protein.gauge.visible)
	await pic("calm")
	main.me.bag = {"berries": 4, "raw_meat": 2, "axe": 1, "spear": 1, "torch": 1, "stick": 9, "stone": 6}
	main.hold("spear")
	main.me.body.water = 18.0
	main.me.body.energy = 240.0
	main.me.hp = 41.0
	main.me.wind = 60.0
	main.mod.medical.wound(main.me, "cut", "left_arm", 0.5)
	main.mod.medical.of(main.me).wet = 0.8
	hud.refresh()
	check("berries and meat on 1 and 3, tools from 4", hud.game.places[0] == "berries" and hud.game.places[2] == "raw_meat" and hud.game.places[3] == "axe", hud.game.places)
	press(KEY_4, true)
	press(KEY_4, false)
	await wait(0.2)
	check("4 takes the axe", main.me.hold == "axe", main.me.hold)
	hud.game.pin({"item": "torch"}, 8)
	check("dragging gives a tool a place of its own", hud.game.places[8] == "torch")
	main.me.bag.erase("torch")
	hud.refresh()
	check("which it keeps when it is gone", hud.game.places[8] == "torch" and hud.game.slots[8].disabled)
	main.me.bag.torch = 1
	hud.game.pinned.clear()
	hud.game._keep()
	await wait(0.5)
	check("a dry throat shows", hud.game.meters.Water.gauge.visible and hud.game.meters.Health.gauge.visible)
	check("so does what is wrong", hud.game.effects.get_children().filter(func(c: Control) -> bool: return c.visible).size() >= 3)
	var at := open_land(main.island.start)
	main.me.position = at
	var f: Actor = main.add_player(77, "Buddy")
	f.position = at + Vector2(80, 30)
	f.goal = f.position
	f.hp = 60.0
	f.traits = {"clothes": {"body": "fur_coat", "head": "fur_hood", "back": "leather_pack"}, "look": {"skin": 3, "hair": 2, "tone": 0}}
	f.hold = "bow"
	var far: Actor = main.add_player(78, "Robin")
	far.position = at + Vector2(-2600, 700)
	far.goal = far.position
	main.tell_all("fire", [1, at + Vector2(40, -30), 200.0])
	main.camera.position = at
	for w in ["+1 Stick", "+2 Stick", "+1 Raw meat", "Buddy has joined."]: hud.note(w)
	main.tell_all("hurt", [main.me.id, main.me.position, 12])
	await wait(0.5)
	check("the click is explained at the target", hud.game.prompt.visible and main.hint != "", main.hint)
	await pic("play")
	await pic("play2")
	await wait(0.6)
	await pic("play3")
	for s: String in ["craft", "bag", "health", "look"]:
		hud.toggle_screen(s)
		await wait(0.2)
		check("window " + s, hud.open == s)
		await pic("screen_" + s)
	hud.close_screen()
	main.ask("fx_look", {"skin": 2, "hair": 99, "tone": "red", "cloth": 1, "beard": true, "more": "x"})
	check("a made up appearance is put right", main.me.traits.look.skin == 2 and main.me.traits.look.hair < 6 and not main.me.traits.look.has("tone") and not main.me.traits.look.has("more"), main.me.traits.look)
	main.clock = 0.98
	main.me.body.water = 90.0
	main.hold("torch")
	await wait(0.8)
	await pic("night")
	main.harm(main.me, 500.0)
	await wait(1.2)
	check("with a friend near you go down first", hud.game.over.visible and hud.game.over_title.text == "You are down", hud.game.over_title.text)
	main.harm(main.me, 500.0, true, {"kind": "too late"})
	await wait(1.2)
	check("death is shown", hud.game.over.visible and hud.game.over_title.text == "You died", hud.game.over_title.text)
	await pic("dead")
	print("[play] failures: ", fails)
	get_tree().quit()

## Marks, sparks and moods
func marks() -> void:
	await wait(0.3)
	main.host_game("Hosty", 4242)
	calm()
	main.clock = 0.45
	var fx: Fx = main.mod.fx
	var at := open_land(main.island.start)
	main.me.position = at
	main.camera.position = at
	main.camera.zoom = Vector2(2.4, 2.4)
	main.tell_all("fire", [1, at + Vector2(40, 30), 300.0])
	await wait(0.6)
	for i in 7: for k: String in ["footprint", "claw", "blood", "scorch", "ring"]: fx.mark(k, at + Vector2(-230 + i * 24, -90 + 44 * ["footprint", "claw", "blood", "scorch", "ring"].find(k)), Vector2.RIGHT)
	var n := 0
	for k: String in Fx.BURSTS:
		fx.burst(k, at + Vector2(-20 + n % 5 * 55, -110 + n / 5 * 60), Vector2.UP, 2.0)
		n += 1
	fx.burst("nothing like it", at)
	fx.everywhere("burst", "spark", at)
	await wait(0.1)
	if DisplayServer.get_name() != "headless":
		await shot("look_marks" + tag)
		var t := Time.get_ticks_usec()
		for i in 300: fx.burst("smoke", at)
		print("[marks] 300 bursts take ", (Time.get_ticks_usec() - t) / 1000.0, " ms")
	for m: Array in [["low", {"hp": 8.0}], ["fear", {}], ["blur", {}], ["cold", {}], ["heat", {}]]:
		for k: String in ["fear", "blur", "cold", "heat"]: fx.feel(k, 1.0 if k == m[0] else 0.0)
		main.me.hp = m[1].get("hp", 100.0)
		if DisplayServer.get_name() != "headless":
			await wait(2.2)
			await shot("look_mood_" + m[0] + tag)
	check("soil is known", fx.soil(at) in ["grass", "leaves", "sand", "snow", "stone"], fx.soil(at))
	main.days += 1
	await wait(1.2)
	check("a beard grows", main.me.traits.get("beard", 0) == 1, main.me.traits)
	check("and is saved", fx.save_player(main.me)[1] == 1)
	print("[marks] failures: ", fails)
	get_tree().quit()

## Check the imported sounds even when the test runs without an audio device.
func voices() -> void:
	await wait(0.2)
	var bank: SoundBank = main.mod.sound.bank
	bank.load_all()
	var dump := "--dump" in OS.get_cmdline_user_args()
	for n: String in SoundBank.SHOTS:
		var variants: Array = bank.shots.get(n, [])
		check(n + " variants loaded", not variants.is_empty() and variants.size() == SoundBank.SHOTS[n], variants.size())
		for i in variants.size():
			var wav := variants[i] as AudioStreamWAV
			if not wav or wav.format != AudioStreamWAV.FORMAT_16_BITS or wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
				check(n + " is a single 16-bit sound", false, i)
				continue
			var data := wav.data
			var audible := false
			for j in range(0, data.size(), 2):
				if absi(data.decode_s16(j)) > 128:
					audible = true
					break
			if not audible: check(n + " can be heard", false, i)
			if dump: wav.save_to_wav("user://snd_%s%s.wav" % [n, "" if i == 0 else "_%d" % (i + 1)])
	for n: String in SoundBank.LOOPS:
		var amb := bank.loops.get(n) as AudioStreamOggVorbis
		check(n + " repeats", amb != null and amb.loop and amb.get_length() > 0.0)
	for n: String in SoundBank.MUSIC:
		var cue := bank.music.get(n) as AudioStreamOggVorbis
		check(n + " plays once", cue != null and not cue.loop and cue.get_length() > 0.0)
	check("the full species catalogue is registered", Species.ALL.size() == Fossils.ALL.size())
	var missing: Array[String] = []
	for k: String in Species.ALL:
		for action: String in ["call", "roar", "growl", "hurt", "die"]:
			var cue := action + "_" + k
			if not bank.shots.has(bank.resolve(cue)) or bank.pitch_for(cue) <= 0.0: missing.append(cue)
	check("every animal has all five vocal cues", missing.is_empty(), missing.slice(0, 5))
	check("a larger raptor has a deeper call", bank.resolve("call_pbdb_138548") == bank.resolve("call_duskrunner") and bank.pitch_for("call_pbdb_138548") < bank.pitch_for("call_duskrunner"))
	check("unknown animals stay silent", bank.resolve("call_missing").is_empty())
	check("voices differ", bank.resolve("call_fernback") != bank.resolve("call_duskrunner"))
	check("lighting a fire plays once", bank.resolve("fire") == "ignite" and bank.shots.has("ignite"))
	main.mod.sound.play("no such sound")
	print("[voices] failures: ", fails)
	get_tree().quit()

## Exercise the same players under the dummy audio driver, including before and after an island.
func mix() -> void:
	await wait(0.2)
	var sound: Sound = main.mod.sound
	sound._start_audio()
	UI.sound("click")
	await wait(0.3)
	UI.sound("click")
	check("clicks work twice in the menu", sound.flat.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.stream == sound.bank.shots.click[0]))
	check("surf behind the menu", sound.loops.waves.playing)
	main.host_game("Hosty", 4242)
	main.set_process(false)
	var here: Vector2 = main.me.position
	sound.play("step_sand", here + Vector2(1600, 0))
	check("distant footsteps are culled", sound.arrivals.is_empty() and not sound.players[0].left.playing)
	sound.play("step_sand", here)
	check("first step plays", sound.players[0].left.stream in sound.bank.shots.step_sand)
	sound.play("call_fernback", here + Vector2(700, 0))
	check("the distant call is still travelling", sound.arrivals.size() == 1 and not sound.players[1].left.playing)
	sound.step(0.05)
	check("the call takes longer than 50 ms", sound.arrivals.size() == 1)
	sound.step(0.04)
	var call_voice := sound.players[1]
	check("first call has arrived from the right", call_voice.left.stream in sound.bank.shots.coo and call_voice.right.volume_linear > call_voice.left.volume_linear)
	check("head shadows the left ear", call_voice.left_filter.cutoff_hz < call_voice.right_filter.cutoff_hz)
	check("direct and reflected sound are separate", call_voice.left.bus != call_voice.bounce.bus and call_voice.bounce.playing)
	check("interface stays dry", sound.flat[0].bus == &"Sound")
	main.camera.zoom *= 2.0
	sound.play("call_fernback", here - Vector2(700, 0))
	sound.step(0.1)
	check("a simultaneous call from the left survives", sound.players[2].pan < -0.5 and call_voice.pan > 0.5)
	var mover: Actor = main.animals.make("pbdb_96488", here - Vector2(85, 0))
	sound.everywhere("growl_" + mover.kind, mover.position, 1.0, 1.0, mover.id)
	var moving := sound.players[3]
	check("actor starts left of the listener", moving.actor == mover.id and moving.pan < -0.5)
	mover.position = here + Vector2(60, 0)
	sound.step(0.15)
	check("the same call passes the listener", moving.pan > 0.5 and moving.motion > 1.0)
	var flyer: Actor = main.animals.make("skyrake", here)
	main.mod.fx._walks(flyer)
	check("a grounded bird starts a stride", main.mod.fx.steps.has(flyer.id))
	flyer.traits.alt = 1
	flyer.position += Vector2(40, 0)
	main.mod.fx._walks(flyer)
	check("an airborne bird leaves no footsteps", not main.mod.fx.steps.has(flyer.id))
	var edge := main.mod.build.snap("door", here, 1) as Vector2
	var door: int = main.mod.objects.add("door", edge, {"done": true, "t": 1, "open": false, "hp": 1.0})
	main.mod.build._index(true)
	var west := edge - Vector2(18, 0)
	var east := edge + Vector2(18, 0)
	var closed := sound.field.paths.obstruction(main, west, east)
	main.mod.objects.all[door].data.open = true
	check("an open doorway transmits more sound", closed > sound.field.paths.obstruction(main, west, east) + 0.2, closed)
	main.mod.objects.remove(door)
	var floor_at: Vector2 = main.mod.build.snap("floor", here, 0)
	var boards: int = main.mod.objects.add("floor", floor_at, {"done": true, "t": 0, "hp": 1.0})
	main.mod.build._index(true)
	check("boards replace the ground sound", main.mod.fx.soil(floor_at) == "wood")
	main.mod.objects.remove(boards)
	main.mod.build._index(true)
	main.tell_all("fire", [1, here, 100.0])
	sound.step(0.1)
	check("nearby fire feeds ambience", sound.fires[0].left.playing and AudioServer.get_bus_send(AudioServer.get_bus_index(sound.fires[0].left.bus)) == &"Island Ambience L")
	check("fire reflections share the ambience control", AudioServer.get_bus_send(AudioServer.get_bus_index(sound.fires[0].bounce.bus)) == &"Ambience")
	main.tell_all("fire", [2, here + Vector2(85, 0), 100.0])
	sound.step(0.1)
	check("a second fire is audible on the right", sound.fires[1].right.playing and sound.fires[1].pan > 0.5)
	main.tell_all("fire", [2, here + Vector2(85, 0), 0.0])
	main.tell_all("fire", [1, here, 0.0])
	sound._loops(2.0)
	check("extinguished fire stops", not sound.fires[0].left.playing)
	sound.near.danger = 0.0
	sound._music(8.0)
	check("exploration music", sound.score.playing and sound.score.bus == &"Music")
	sound.near.danger = 1.0
	sound._music(2.0)
	check("threat interrupts the score", sound.danger.playing and not sound.score.playing)
	sound.play("roar_old_king", here + Vector2(8000, 0))
	check("the king's call travels across the island", not sound.arrivals.is_empty())
	main.me.position = Island.cave.middle(1, Island.cave.first)
	sound.step(0.1)
	check("cave selects a stone space and clears distant sounds", sound.field.room in ["Passage", "Hall"] and sound.arrivals.is_empty())
	sound.play("stone", main.me.position)
	check("a strike excites the cave", sound.players[0].bounce.bus in [&"Island Passage", &"Island Hall"] and sound.players[0].bounce.volume_linear > 0.2)
	main.stop()
	check("leaving stops the island mix", not sound.danger.playing and sound.players.all(func(v: IslandAcoustics.Voice) -> bool: return not v.left.playing and not v.bounce.playing))
	await wait(0.2)
	check("surf returns to the menu", sound.loops.waves.playing and not sound.fires[0].left.playing)
	print("[mix] failures: ", fails)
	main.request_quit()

## A friend sees what you wear and how you look
func dress1() -> void:
	main.host_game("Hosty", 31)
	calm()
	var joined := await until(func() -> bool: return main.players().size() == 2, 25.0)
	check("friend came", joined)
	if not joined:
		get_tree().quit(1)
		return
	main.ask("fx_look", {"skin": 4, "hair": 2, "tone": 1, "cloth": 5, "beard": false})
	main.give(main.me, "fur_coat")
	main.ask("craft_wear", "fur_coat")
	# The client changes appearance only after seeing the coat. Wait for
	# its reply before closing this island, even during a slow first load.
	var id: int = main.players()[1].id
	check("I see the friend's choice", await until(func() -> bool:
		var f: Actor = main.actors.get(id)
		return f != null and f.traits.get("look", {}).get("skin", -1) == 1 and f.traits.look.get("tone") == 3, 24.0))
	main.stop()
	get_tree().quit()

func dress2() -> void:
	await wait(3.0)
	main.join_game("Buddy", "127.0.0.1")
	var joined := await until(func() -> bool: return main.playing, 15.0)
	check("in the world", joined)
	if not joined:
		get_tree().quit(1)
		return
	check("the host's look arrives", await until(func() -> bool:
		var h: Actor = main.actors.get(1)
		return h != null and h.traits.get("look", {}).get("skin", -1) == 4))
	check("and the coat", await until(func() -> bool:
		var h: Actor = main.actors.get(1)
		return h != null and h.layers.has("coat") and h.layers.coat.visible, 4.0))
	if main.playing:
		main.ask("fx_look", {"skin": 1, "hair": 1, "tone": 3, "beard": true})
		await until(func() -> bool: return not main.playing, 8.0)
	get_tree().quit()

## Tracks behind those who walk, the menus, and how long a frame takes
func walk() -> void:
	await wait(0.5)
	await pic("menu")
	main.host_game("Hosty", 4242)
	calm()
	main.clock = 0.40
	var at: Vector2 = main.me.position
	for i in 40000:
		var p: Vector2 = main.island.start + Vector2(main.animals.rng.randf_range(-1, 1), main.animals.rng.randf_range(-1, 1)) * 7000.0
		if main.mod.fx.soil(p) == "sand" and range(24).all(func(k: int) -> bool: return main.mod.fx.soil(p + Vector2(k * 12.5, sin(k * 0.3) * 20.0)) == "sand"):
			at = p
			break
	main.camera.zoom = Vector2(2.4, 2.4)
	main.me.position = at
	main.camera.position = at
	main.set_process_unhandled_input(false)
	for i in 110:
		var to: Vector2 = at + Vector2(i * 2.6, sin(i * 0.063) * 20.0)
		main.me.position = to
		main.me.pace = 160.0
		await get_tree().process_frame
	check("the ground is sand", main.mod.fx.soil(main.me.position) == "sand", main.mod.fx.soil(main.me.position))
	if main.mod.fx.on: check("tracks are left", main.mod.fx.pools.footprint.next >= 8, main.mod.fx.pools.footprint.next)
	await pic("walk")
	if main.mod.fx.on:
		var t := Time.get_ticks_usec()
		var n := Engine.get_process_frames()
		await wait(3.0)
		print("[walk] ", snappedf((Time.get_ticks_usec() - t) / 1000.0 / (Engine.get_process_frames() - n), 0.01), " ms a frame, ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " ms of it the processor")
	main.hud.toggle_pause()
	await wait(0.3)
	await pic("pause")
	print("[walk] failures: ", fails)
	get_tree().quit()
