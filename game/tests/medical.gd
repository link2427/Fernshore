extends "res://tests/bot.gd"
# parts: wounds, ills, heat, sleeping, food, marks, pair1+pair2, keep1>keep2

func start(s := 4242) -> void:
	main.host_game("Hosty", s)
	calm()
	for a: Actor in main.actors.values():
		if a.kind != "player": main.drop_actor(a.id)

func done(keep := false) -> void:
	main.stop()
	if not keep: Saves.erase(main.number)
	print("[%s] failures: %d" % [part, fails])
	get_tree().quit()

## Lets the medical module live through some seconds at once
func pass_time(s: float, a: Actor = main.me) -> void:
	var t := 0.0
	while t < s:
		main.mod.medical.host_step(0.25)
		main.mod.nutrition.host_step(0.25)
		a.body.energy = maxf(a.body.energy, 700.0)
		a.body.water = maxf(a.body.water, 60.0)
		a.body.protein = maxf(a.body.protein, 30.0)
		t += 0.25

func wounds() -> void:
	start()
	var med: Medical = main.mod.medical
	var me: Actor = main.me
	main.harm(me, 12.0, true, {"kind": "claw", "part": "left_arm"})
	var p := med.of(me)
	check("a claw cuts", p.wounds.size() == 1 and p.wounds[0].kind == "cut" and p.wounds[0].part == "left_arm" and p.wounds[0].bleed > 0.0, p.wounds)
	check("health goes down as before", absf(me.hp - 88.0) < 1.5, me.hp)
	check("others see it", me.traits.wounds == {"left_arm": "cut"}, me.traits)
	check("weaker arm", main.strength(me) < me.body.strength() * 0.99)
	main.harm(me, 8.0, true, {"kind": "claw", "part": "belly"})
	med.wound(me, "puncture", "belly", 0.3)
	check("one blow, one wound, of the kind that is told", p.wounds.size() == 2 and p.wounds[1].kind == "puncture", p.wounds.size())
	p.wounds.pop_back()
	main.harm(me, 1.0, false, {"kind": "hunger"})
	check("hunger makes no wound", p.wounds.size() == 1)
	med.wound(me, "bite", "left_leg", 0.7)
	check("bad leg is slow and limps", med.speed(me) < 0.65 and me.traits.limp >= 0.5, med.speed(me))
	var w: Dictionary = p.wounds[1]
	var b: float = w.bleed
	check("pressing slows the blood", med.treat(me, me, "press", w.id) and w.bleed < b * 0.5)
	me.busy = 0.0
	me.bag = {"bandage": 2, "suture": 2, "splint": 1, "herb_marigold": 1, "herb_hemlock": 1}
	check("a bandage", med.treat(me, me, "bandage", "left_leg") and w.dress > 0.0 and me.traits.bandage == ["left_leg"], me.traits)
	me.busy = 0.0
	check("a second one is not wasted", not med.treat(me, me, "bandage", w.id) and me.bag.bandage == 1)
	w.back = true
	w.part = "chest"
	check("no stitching your own back", not med.treat(me, me, "suture", w.id))
	w.back = false
	for i in 6:
		me.busy = 0.0
		if not w.closed: main.give(me, "suture", 1)
		med.treat(me, me, "suture", w.id)
	check("but your own chest, with some luck", w.closed and w.bleed == 0.0)
	# herbs
	check("unknown herbs look alike", Items.NAMES.herb_hemlock == Items.NAMES.herb_yarrow)
	me.busy = 0.0
	med.treat(me, me, "herb_hemlock", "nowhere")
	check("hemlock poisons and is known now", p.ill.has("poison") and Items.NAMES.herb_hemlock == "Silvianthemum" and Items.NAMES.herb_yarrow != "Caloda", p.ill)
	var hp := me.hp
	pass_time(20.0)
	check("poison takes health", me.hp < hp, me.hp)
	# infection
	p.ill.clear()
	p.wounds.clear()
	me.hp = 100.0
	med.wound(me, "bite", "right_arm", 0.5, 0.6)
	w = p.wounds[0]
	pass_time(300.0)
	check("a dirty bite inflames", Medical.stage(w) >= 1, w.germs)
	pass_time(300.0)
	check("and rots, with fever", Medical.stage(w) >= 2 and p.ill.has("fever"), [w.germs, p.ill])
	me.busy = 0.0
	w.dirt = 0.0
	med.treat(me, me, "herb_marigold", w.id)
	check("marigold fights it", w.germs < 0.75 and p.known.has("herb_marigold"), w.germs)
	main.tell_all("fire", [1, me.position + Vector2(20, 0), 200.0])
	me.busy = 0.0
	check("cauterise at the fire", med.treat(me, me, "sear", w.id) and w.dirt == 0.0, w)
	p.wounds.clear()
	med.wound(me, "cut", "chest", 0.3, 0.0)
	me.bag.bandage = 1
	me.busy = 0.0
	med.treat(me, me, "bandage", "chest")
	pass_time(480.0)
	check("a clean dressed cut heals in a day", p.wounds.is_empty(), p.wounds)
	# bleeding out
	for k: String in ["left_leg", "right_leg", "belly", "left_arm"]: med.wound(me, "bite", k, 1.0, 0.0)
	pass_time(60.0)
	check("heavy bleeding", p.blood < 60.0, p.blood)
	for i in 60:
		if not me.dead: pass_time(4.0)
	check("kills", me.dead)
	check("then all is well again", await until(func() -> bool: return not me.dead, 9.0) and med.of(me).wounds.is_empty() and med.of(me).blood == 100.0)
	done()

func ills() -> void:
	start()
	var med: Medical = main.mod.medical
	var p := med.of(main.me)
	med.sicken(main.me, "food_poisoning", 0.6)
	var breath: float = main.most_breath(main.me)
	check("ill people tire", breath < 95.0, breath)
	pass_time(300.0)
	check("food poisoning passes", not p.ill.has("food_poisoning"), p.ill)
	med.sicken(main.me, "pneumonia", 0.5)
	p.wet = 0.0
	main.me.bag = {"chest_tea": 2}
	med.treat(main.me, main.me, "chest_tea")
	check("tea helps the chest", p.ill.get("pneumonia", 0.0) < 0.1, p.ill)
	med.sicken(main.me, "parasites", 0.3)
	pass_time(200.0)
	check("parasites stay", p.ill.has("parasites"))
	p.ill.clear()
	med.wound(main.me, "concussion", "head", 0.6)
	check("the HUD can list it", med.effects().any(func(e: Dictionary) -> bool: return e.name == "Injured"))
	check("concussion blurs", med.sight(main.me).blur > 0.4)
	med.knock(main.me, 3.0)
	check("fainted: no moving, no acting", not main.can_move(main.me) and not main.can_act(main.me) and main.me.traits.faint)
	check("comes round", await until(func() -> bool: return main.can_move(main.me), 6.0))
	done()

func heat() -> void:
	start()
	var med: Medical = main.mod.medical
	var p := med.of(main.me)
	pass_time(200.0)
	check("comfortable at the beach", absf(p.core - 37.0) < 0.3, [p.core, p.feel])
	main.mod.sky.set_script(load("res://tests/cold_sky.gd"))
	main.mod.sky.main = main
	p.wet = 1.0
	pass_time(120.0)
	check("freezing: shivering", p.core < 36.0, [p.core, p.feel])
	pass_time(400.0)
	check("frostbite", p.wounds.any(func(w: Dictionary) -> bool: return w.kind == "frostbite") or main.me.dead, p.wounds.size())
	p.wounds.clear()
	main.me.dead = false
	main.me.hp = 100.0
	main.tell_all("fire", [1, main.me.position + Vector2(15, 0), 400.0])
	var was: float = p.core
	pass_time(60.0)
	check("a fire warms", p.core > was + 0.5 and p.wet < 0.1, [was, p.core, p.feel])
	Items.add("test_coat", "Coat", {"clothes": {"warm": 14.0, "dry": 0.8, "slot": "body"}})
	var bare := med.feels(main.me)
	main.me.traits.clothes = {"body": "test_coat"}
	check("so does a coat", med.feels(main.me) > bare + 8.0, [bare, med.feels(main.me)])
	main.mod.sky.cold = 58.0
	pass_time(400.0)
	check("heatstroke", p.core > 39.5, p.core)
	done()

func sleeping() -> void:
	start()
	var med: Medical = main.mod.medical
	var p := med.of(main.me)
	p.tired = 60.0
	main.clock = 0.9
	press(KEY_Z, true)
	press(KEY_Z, false)
	check("Z sleeps", await until(func() -> bool: return p.sleep == 2, 2.0) and main.me.traits.has("sleep"))
	check("time runs faster", await until(func() -> bool: return Engine.time_scale > 4.0, 2.0))
	var day: int = main.days
	check("until the morning", await until(func() -> bool: return p.sleep == 0, 400.0) and main.days == day + 1 and p.tired < 10.0, [main.clock, p.tired])
	await wait(0.2)
	check("then as before", Engine.time_scale == 1.0 and main.can_move(main.me))
	main.clock = 0.5
	p.tired = 5.0
	main.ask("medical_sleep")
	check("rested by day: only sits down", p.sleep == 1 and main.me.traits.has("sit"))
	main.harm(main.me, 5.0, true, {"kind": "claw"})
	check("being hurt gets you up", p.sleep == 0)
	main.clock = 0.0
	p.calm = 80.0
	pass_time(120.0)
	check("afraid in the dark", p.calm < 60.0, p.calm)
	main.tell_all("fire", [1, main.me.position + Vector2(15, 0), 400.0])
	pass_time(120.0)
	check("not beside a fire", p.calm > 75.0, p.calm)
	done()

func food() -> void:
	start()
	var n: Nutrition = main.mod.nutrition
	var p := n.of(main.me)
	main.me.bag = {"berries": 3}
	var c: float = p.c
	await use_hands("eat", "berries")
	check("berries give vitamin C", p.c > c + 5.0, p.c)
	Items.add("test_hare", "Hare", {"food": [300.0, 40.0, 0.0, 20.0, 0.0], "nutrition": {"fat": 3.0}})
	for day in 5:
		for i in 4: n.ate(main.me, "test_hare")
		pass_time(main.DAY)
	check("only lean meat: no carbohydrates, the food is wasted", p.carbs <= 0.0 and n.wastes(p) and main.me.body.uses < 0.5, p)
	check("scurvy comes", main.mod.medical.of(main.me).ill.has("scurvy") or p.c < 12.0, p.c)
	p.c = 0.0
	pass_time(1.0)
	check("without vitamin C", main.mod.medical.of(main.me).ill.has("scurvy"))
	n.add(main.me, {"c": 60.0})
	pass_time(300.0)
	check("and goes", not main.mod.medical.of(main.me).ill.has("scurvy"), main.mod.medical.of(main.me).ill)
	main.me.body.fat = 25.0
	check("a heavy body is warm and tough", n.warm(main.me) > 3.0 and n.takes(main.me, "bite") < 0.9)
	main.me.body.fat = 9.0
	main.me.body.muscle = 21.0
	check("a lean one has breath", n.type(main.me).breath > 1.1)
	main.hud.toggle_screen("health")
	await wait(1.2)
	check("health screen opens", main.hud.open == "health" and main.hud.inside is HealthScreen)
	done()

func marks() -> void:
	start()
	var med: Medical = main.mod.medical
	var p := med.of(main.me)
	med.wound(main.me, "fracture", "left_leg", 0.6)
	p.wounds[0].bad = 0.001
	pass_time(10.0)
	check("an unset leg heals crooked", p.marks.size() == 1 and p.marks[0][1] == "limp" and med.speed(main.me) < 0.95, p.marks)
	med.wound(main.me, "cut", "chest", 0.7)
	p.wounds[0].bad = 0.001
	pass_time(5.0)
	med.host_tick()
	check("a deep cut leaves a scar", main.me.traits.scars.size() == 2, main.me.traits)
	main.harm(main.me, 500.0)
	check("alone, death is death", main.me.dead)
	check("marks stay", await until(func() -> bool: return not main.me.dead, 9.0) and med.of(main.me).marks.size() == 2)
	done()

# two players
func pair1() -> void:
	start()
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 20.0))
	var med: Medical = main.mod.medical
	var f: Actor = main.players()[1]
	await wait(1.0)
	main.me.position = f.position + Vector2(30, 0)
	med.wound(f, "bite", "chest", 0.6)
	med.of(f).wounds[0].back = true
	main.me.bag = {"suture": 2, "bandage": 1, "berries": 3}
	press(KEY_X, true)
	press(KEY_X, false)
	check("X opens the friend's screen", await until(func() -> bool: return main.hud.open == "friend", 3.0))
	await wait(1.2)
	var b: Button = button("Suture", main.hud.frame)
	check("with a button to stitch their back", b != null and not b.disabled)
	if b: b.pressed.emit()
	await wait(0.3)
	check("stitched", med.of(f).wounds[0].closed, med.of(f).wounds)
	main.ask("coop_give", [f.id, "berries", 2])
	check("shared berries", f.bag.get("berries", 0) == 2 and main.me.bag.berries == 1)
	main.hud.close_screen()
	# down and carried
	main.harm(f, 500.0)
	check("down, not dead", main.mod.coop.is_down(f) and not f.dead)
	await wait(0.6)
	press(KEY_X, true)
	press(KEY_X, false)
	check("carried", await until(func() -> bool: return f.traits.get("carried", 0) == 1, 2.0), f.traits)
	await stand(main.me.position + Vector2(-60, 0) if main.island.walkable(main.me.position + Vector2(-60, 0)) else main.me.position + Vector2(60, 0))
	check("comes along", f.position.distance_to(main.me.position) < 20.0, f.position - main.me.position)
	main.ask("coop_x")
	check("put down", not f.traits.has("carried") and not main.me.traits.has("carrying"))
	med.knock(f, 12.0)      # revival must clear both conditions before X can lift a log
	for i in 7:
		if not main.mod.coop.is_down(f): break
		await use_hands()
	check("revived", not main.mod.coop.is_down(f) and not f.dead and f.hp >= 15.0, f.hp)
	check("awake after revival", med.awake(f), f.traits)
	# a log
	var id: int = main.mod.objects.add("big_log", main.me.position + Vector2(20, 10), {"left": 8, "held": [], "turn": 0.0})
	main.ask("coop_x")
	check("one end", main.me.traits.get("hauling", 0) == id and main.mod.coop.speed(main.me) < 0.5)
	check("friend takes the other", await until(func() -> bool: return main.mod.objects.all[id].data.held.size() == 2, 6.0))
	check("faster with two", main.mod.coop.speed(main.me) > 0.7)
	main.ask("coop_x")
	check("friend lets go too", await until(func() -> bool: return main.mod.objects.all[id].data.held.is_empty(), 6.0))
	main.me.position = main.mod.objects.all[id].pos + Vector2(10, 5)
	check("sawing together", await until(func() -> bool:
		if have("wood") >= 3: return true
		if main.me.hand_action.is_empty(): main.ask("use")
		return false, 8.0), main.me.bag)
	await hands_free()
	# sleep and watch
	med.of(f).tired = 80.0
	med.of(f).calm = 90.0      # a nightmare would wake the friend before the predator does
	check("friend sleeps", await until(func() -> bool: return f.traits.has("sleep"), 15.0), f.traits)
	check("I keep watch, so time does not run", main.mod.coop.watcher(f) == main.me and Engine.time_scale == 1.0)
	var d: Actor = main.add_actor(-900, "duskrunner", f.position + Vector2(300, 0))
	d.mind = main.animals.fresh_mind(99.0)
	d.mind.prey = f.id
	d.mind["for"] = 99.0
	check("and wake them", await until(func() -> bool:
		if is_instance_valid(d): d.mind.prey = f.id
		return not f.traits.has("sleep"), 6.0))
	main.drop_actor(-900)
	main.ask("medical_sleep")
	med.of(main.me).sleep = 2
	med.of(f).tired = 80.0
	med.sleep(f)
	check("both asleep: time runs", await until(func() -> bool: return Engine.time_scale > 4.0, 3.0))
	await wait(16.0)
	done()

func pair2() -> void:
	await wait(2.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 12.0))
	check("sees own wound", await until(func() -> bool: return main.mod.medical.of(main.me).wounds.size() == 1, 10.0))
	check("sees being down", await until(func() -> bool: return main.me.traits.has("down"), 12.0) and not main.can_move(main.me))
	check("carried along", await until(func() -> bool: return main.me.traits.has("carried"), 6.0))
	check("up again", await until(func() -> bool: return not main.me.traits.has("down"), 15.0) and main.can_move(main.me))
	check("sees the host take a log", await until(func() -> bool: return main.actors[1].traits.has("hauling"), 6.0))
	main.me.position = main.mod.objects.of("big_log")[0].pos + Vector2(10, 10)
	await wait(0.4)
	main.ask("coop_x")
	check("I have the other end", await until(func() -> bool: return main.me.traits.has("hauling"), 3.0))
	check("host lets go", await until(func() -> bool: return not main.actors[1].traits.has("hauling"), 6.0))
	main.ask("coop_x")
	await until(func() -> bool: return not main.me.traits.has("hauling"), 3.0)
	for i in 6:
		if main.mod.objects.of("big_log").is_empty(): break
		await use_hands()
	check("got wood", have("wood") >= 2, main.me.bag)
	check("ready to sleep after sawing", await until(func() -> bool: return main.mod.medical.mine.tired > 60.0, 10.0))
	main.ask("medical_sleep")
	check("asleep", await until(func() -> bool: return main.me.traits.has("sleep"), 3.0) and not main.can_move(main.me), main.me.traits)
	check("time runs here too", await until(func() -> bool: return Engine.time_scale > 4.0, 12.0))
	check("and stops running", await until(func() -> bool: return not main.playing or Engine.time_scale == 1.0, 300.0))
	print("[pair2] failures: ", fails)
	await until(func() -> bool: return not main.playing, 60.0)
	get_tree().quit()

func keep1() -> void:
	for i in Saves.all(): Saves.erase(i.n)
	start()
	var med: Medical = main.mod.medical
	med.wound(main.me, "cut", "head", 0.5)
	med.sicken(main.me, "fever", 0.5)
	med.of(main.me).known.append("herb_mint")
	med.of(main.me).marks.append(["left_leg", "limp", 0, 1])
	main.mod.nutrition.of(main.me).c = 33.0
	main.mod.objects.add("big_log", main.me.position, {"left": 5, "held": [], "turn": 0.4})
	done(true)

func keep2() -> void:
	main.host_game("Hosty", 0, Saves.all()[0].n)
	var p: Dictionary = main.mod.medical.of(main.me)
	check("wounds, illness, marks and herbs are saved", p.wounds.size() == 1 and p.ill.has("fever") and p.marks.size() == 1 and p.known == ["herb_mint"], p)
	check("nutrition too", absf(main.mod.nutrition.of(main.me).c - 33.0) < 1.0)
	check("known herb has its name", Items.NAMES.herb_mint == "Celastrophyllum" and Items.NAMES.herb_willow != "Sapindopsis")
	check("the log is there", main.mod.objects.of("big_log").size() == 1)
	done()

func cost() -> void:
	start()
	for k: String in Medical.KINDS: main.mod.medical.wound(main.me, k, "belly", 0.4)
	for m: String in ["medical", "nutrition", "coop"]:
		for f: String in ["step", "host_step"]:
			var t := Time.get_ticks_usec()
			for i in 1000: main.mod[m].call(f, 0.0001)
			print("[cost] %s.%s %.1f us" % [m, f, (Time.get_ticks_usec() - t) / 1000.0])
	done()

## For looking at:  --bot=medical:look
func look() -> void:
	start()
	get_window().size = Vector2i(1280, 720)
	var med: Medical = main.mod.medical
	med.wound(main.me, "bite", "left_leg", 0.6, 0.5)
	med.wound(main.me, "fracture", "right_arm", 0.5)
	med.wound(main.me, "cut", "chest", 0.3)
	med.wound(main.me, "bruise", "belly", 0.3)
	med.sicken(main.me, "fever", 0.4)
	med.of(main.me).wounds[0].germs = 0.6
	med.of(main.me).marks.append(["left_arm", "scar", 0, 1])
	main.me.bag = {"bandage": 2, "suture": 1, "splint": 1, "herb_yarrow": 2, "herb_mint": 1, "fever_tea": 1}
	med.of(main.me).wounds[2].dress = 1.0
	main.mod.objects.add("big_log", main.me.position + Vector2(-70, 20), {"left": 5, "held": [], "turn": 0.4})
	var n := 0
	for h: String in Medical.HERBS:
		var t := Thing.new()
		t.setup(h, main.me.position + Vector2(-220 + n % 7 * 60, 70 + n / 7 * 50), 2, n * 11)
		main.entities.add_child(t)
		n += 1
	await wait(1.0)
	await shot("med_world")
	main.hud.toggle_screen("health")
	await wait(1.0)
	await shot("med_injuries")
	var tabs: TabContainer = main.hud.inside.get_child(0)
	tabs.current_tab = 1
	await wait(0.6)
	await shot("med_food")
	tabs.current_tab = 2
	await wait(0.6)
	await shot("med_build")
	main.hud.close_screen()
	med.of(main.me).wounds.clear()
	med.wound(main.me, "concussion", "head", 0.9)
	med.of(main.me).marks.append(["head", "eye", 0, 1])
	med.of(main.me).core = 33.0
	await wait(2.5)
	await shot("med_blur")
	done()
