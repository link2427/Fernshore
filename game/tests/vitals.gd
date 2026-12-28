extends "res://tests/medical.gd"
# parts: profile, rescue, atlas, scaling, weather
## --bot=vitals:profile, vitals:rescue, vitals:atlas, vitals:scaling, vitals:weather

func profile() -> void:
	start()
	var a: Actor = main.me
	var med: Medical = main.mod.medical
	var n: Nutrition = main.mod.nutrition
	var p := med.of(a)
	var d: Dictionary = p.adapt
	var b: Body = a.body
	var half := Body.new()
	var full := Body.new()
	half.hunger = 0.5
	full.step(10.0, true, true)
	half.step(10.0, true, true)
	check("hunger is linear", is_equal_approx(100.0 - half.water, (100.0 - full.water) * 0.5))
	main.mod.rules.choose("custom", {"hunger": 0.5})
	n.host_step(0.1)
	var water := b.water
	b.step(1.0, true, true)
	main.mod.rules.host_step(0.1)
	check("rules do not charge the body twice", absf(water - b.water - 0.16) < 0.001)
	var idle := Body.new()
	var rested := Body.new()
	rested.resting = true
	idle.step(60, false, false)
	rested.step(60, false, false)
	check("healthy rest conserves water and food", rested.water > idle.water and rested.energy > idle.energy)
	main.mod.rules.choose("standard")
	n.host_step(0.1)
	a.running = true
	a.moving = true
	p.feel = 3.0
	p.calm = 25.0
	for i in 225:
		b.effort(0.5)
		Medical.Vitals.step(a, p, 1.0, 0.9, 0.7, false, false)
	check("work trains lead arm, legs and endurance", d.limbs.right_arm > d.limbs.left_arm and d.limbs.left_leg > 0.2 and d.work > 0.2)
	check("cold and fear lead to adaptation", d.cold > 0.1 and d.nerve > 0.1 and d.heat == 0.0)
	check("work and weather leave marks", d.grime > 0.2 and d.mud > 0.4 and d.tan > 0.1)
	med.wound(a, "cut", "right_arm", 0.6)
	var before := med.strength(a)
	main.ask("medical_care", "left")
	check("switching hands spares the wound", d.left and a.traits.body_look.left and med.strength(a) > before)
	a.busy = 0.0
	a.bag.fibre = 2
	var w: Dictionary = p.wounds[0]
	var loss: float = w.bleed
	check("field wrap consumes fibre and slows a bleed", med.treat(a, a, "wrap", w.id) and w.bleed < 0.4 * loss and w.dress > 0 and not a.bag.has("fibre"))
	a.busy = 0.0
	check("remove wrap before cleaning", med.treat(a, a, "unwrap", w.id) and w.dress == 0.0)
	for i in 12: n.ate(a, "berries")
	for i in 25: n.sample(n.of(a), b, main.DAY / 24.0)
	check("history stays bounded", n.of(a).history.size() == 24 and n.of(a).meals.size() == 8)
	var saved: Dictionary = main.pack_player(a)
	var old: Dictionary = saved.duplicate(true)
	old.mods.medical.erase("adapt")
	old.mods.nutrition.erase("history")
	main.unpack_player(a, old)
	check("legacy records gain defaults", med.of(a).adapt.left == false and n.of(a).history.is_empty())
	main.unpack_player(a, saved)
	check("profile and meals survive a save", med.of(a).adapt.left and med.of(a).adapt.cold > 0.1 and n.of(a).history.size() == 24)
	done()

func rescue() -> void:
	start()
	var me: Actor = main.me
	var buddy: Actor = main.add_player(411, "River")
	var coop: Coop = main.mod.coop
	buddy.position = me.position + Vector2(20, 0)
	buddy.goal = buddy.position
	main.mod.rules.choose("custom", {"danger": 1.0, "injury": 0.0})
	main.harm(buddy, 500.0, false, {"kind": "bite"})
	check("danger can down at zero injury", coop.is_down(buddy) and not buddy.dead)
	main.ask("coop_x")
	check("carry downed ally", buddy.traits.get("carried") == me.id)
	var remaining: float = coop.downed[buddy.id]
	coop.host_step(10.0)
	check("carrying slows the clock", coop.downed[buddy.id] > remaining - 10.0)
	main.ask("coop_x")
	coop.use(me, {"do": "coop_help", "id": buddy.id})
	var saved: Variant = coop.save_player(buddy)
	coop.up(buddy)
	coop.load_player(buddy, saved)
	check("save retains rescue progress", buddy.traits.rescue > 0.0 and buddy.traits.down < 1.0)
	for i in 6:
		if coop.is_down(buddy): coop.use(me, {"do": "coop_help", "id": buddy.id})
	var p: Dictionary = main.mod.medical.of(buddy)
	check("revival enters recovery", not coop.is_down(buddy) and not buddy.traits.has("rescue") and p.adapt.aftercare == 60.0)
	p.sleep = 1
	Medical.Vitals.step(buddy, p, 5.0, 0.0, 0.0, false, false)
	check("rest halves recovery time", p.adapt.aftercare == 50.0)
	main.harm(buddy, 500.0, false, {"kind": "bite"})
	coop.host_step(Coop.DOWN + 1.0)
	check("expired rescue resolves at zero injury", buddy.dead and not coop.is_down(buddy))
	main.drop_actor(buddy.id)
	var id := 500
	for injury: float in [0.0, 1.0, 2.0]:
		main.mod.rules.choose("custom", {"danger": 1.0, "injury": injury})
		var ally: Actor = main.add_player(id, "Alder")
		main.harm(ally, 500.0, false, {"kind": "bite"})
		coop.host_step(17.0)
		coop.use(me, {"do": "coop_help", "id": ally.id})
		var packed: Dictionary = main.pack_player(ally)
		main.drop_actor(ally.id)
		coop.host_step(1.0)
		check("disconnect clears the old peer", not coop.downed.has(id) and not coop.causes.has(id))
		id += 1
		ally = main.add_player(id, "Alder")
		main.unpack_player(ally, packed)
		check("rejoin at %.0f%% retains time, cause and first aid" % (100 * injury), coop.is_down(ally) and coop.downed.get(id, 0.0) == 73.0 and coop.causes.get(id) == "bite" and ally.traits.rescue > 0)
		for step in 6:
			if coop.is_down(ally): coop.use(me, {"do": "coop_help", "id": id})
		check("rescue at %.0f%% restores movement" % (100 * injury), not ally.dead and main.can_move(ally) and not coop.is_down(ally))
		main.harm(me, 500.0, false, {"kind": "bite"})
		main.drop_actor(id)
		coop.host_step(Coop.DOWN + 0.1)
		check("abandoned at %.0f%% expires without another hit" % (100 * injury), me.dead and me.hp == 0.0 and not coop.is_down(me) and not coop.downed.has(me.id))
		main.revive(me)
		check("respawn clears incapacity", not me.dead and main.can_move(me))
		id += 1
	done()

func scaling() -> void:
	start()
	var me: Actor = main.me
	var wolf: Actor = main.add_actor(-801, "duskrunner", me.position + Vector2(14, 0))
	wolf.mind = main.animals.fresh_mind(70.0)
	wolf.mind.age = Species.GROWN
	wolf.mind.eyes = 3
	var standard := PackedFloat64Array()
	for factor: float in [1.0, 0.5, 1.5, 2.0, 0.0]:
		main.mod.rules.choose("custom", {"danger": factor, "hunger": factor})
		var b := Body.new()
		me.body = b
		me.hp = 100.0
		main.mod.medical.people[me.id] = Medical.fresh()
		main.mod.nutrition.people[me.id] = Nutrition.fresh()
		main.mod.nutrition.host_step(0.0)
		for tick in 60:
			b.step(Body.PACE, false, false)
			main.mod.rules.host_step(1.0)
			main.mod.nutrition.host_step(1.0)
		main.animals.rng.seed = 19842
		main.mod.medical.rng.seed = 19842
		main.animals._land(wolf, me)
		var values := PackedFloat64Array([100.0 - me.hp, 900.0 - b.energy, 100.0 - b.water, 60.0 - b.protein])
		if standard.is_empty(): standard = values
		for i in 4:
			var stat: String = ["Bite", "Energy", "Water", "Protein"][i]
			check("%s at %.0f%%" % [stat, 100.0 * factor], standard[i] > 0.0 and absf(values[i] - standard[i] * factor) < 0.002, values[i])
		check("one bite gives at most one wound", main.mod.medical.of(me).wounds.size() == (1 if factor > 0.0 else 0))
	done()

func weather() -> void:
	start()
	var med: Medical = main.mod.medical
	var sky: Weather = main.mod.sky
	var me: Actor = main.me
	var ally: Actor = main.add_player(611, "Ash")
	var dry := Vector2.INF
	var wet := Vector2.INF
	for x in range(-8, 9):
		for y in range(-8, 9):
			var at := Vector2(x, y) * 8700
			if not main.island.walkable(at) or main.island.ground(at) in [Island.SHALLOW, Island.RIVER]: continue
			var sample := sky.weather_at(at)
			if sample.rain > 0.8: wet = at
			elif sample.rain == 0.0 and sample.snow == 0.0: dry = at
			if wet.is_finite() and dry.is_finite(): break
		if wet.is_finite() and dry.is_finite(): break
	check("seed has dry and rainy land", wet.is_finite() and dry.is_finite())
	if wet.is_finite() and dry.is_finite():
		for swap in 2:
			me.position = wet if swap == 0 else dry
			ally.position = dry if swap == 0 else wet
			sky._look_around(1.0)
			for a: Actor in [me, ally]:
				var p := med.of(a)
				p.wet = 0.0
				med._heat(a, p, 4.0)
				check("each survivor samples their own precipitation", p.wet > 0.05 if a.position == wet else p.wet == 0.0, [a.title, p.wet])
				var local := sky.weather_at(a.position)
				var expected := med._feel(a, main.mod.build.shelter(a.position), local)
				check("local wind chill matches the front", absf(p.feel - expected) < 0.001)
		me.position = wet
		sky._look_around(1.0)
		ally.position = Island.cave.middle(1, Island.cave.first)
		var cave := sky.weather_at(ally.position)
		check("a cave has no wind or rain", cave.wind == Vector2.ZERO and cave.rain == 0.0 and cave.snow == 0.0)
		med._heat(ally, med.of(ally), 1.0)
		check("no indoor tanning underground", med.of(ally).sun == 0.0)
	done()

func atlas() -> void:
	start()
	var med: Medical = main.mod.medical
	var a: Actor = main.me
	var p := med.of(a)
	var n: Nutrition = main.mod.nutrition
	a.bag = {"bandage": 1, "hide_tunic": 1, "berries": 4, "cooked_meat": 1, "knife": 1}
	a.traits.look = {"beard": true}
	p.adapt.beard = 2.0
	p.adapt.cold = 0.38
	p.adapt.heat = 0.1
	p.adapt.work = 0.74
	p.adapt.limbs.right_arm = 0.72
	p.adapt.limbs.left_arm = 0.41
	p.adapt.limbs.right_leg = 0.34
	p.adapt.limbs.left_leg = 0.39
	p.adapt.tan = 0.44
	p.adapt.grime = 0.57
	p.marks.append(["chest", "scar", 0, 1])
	med.wound(a, "fracture", "left_leg", 0.4)
	med.wound(a, "cut", "right_arm", 0.4)
	for i in 22:
		a.body.energy = 1100 - (i % 9) * 86.0
		a.body.protein = 80 - (i % 14) * 2.1
		a.body.water = 100 - (i % 10) * 4.2
		n.sample(n.of(a), a.body, main.DAY / 24.0)
	n.ate(a, "berries")
	n.ate(a, "cooked_meat")
	main.hud.toggle_screen("health")
	await wait(0.6)
	var screen: HealthScreen = main.hud.inside
	var tabs: TabContainer = screen.get_child(0)
	var figure := screen.figure
	var front := figure.middle("left_leg")
	for k: String in Medical.PARTS: check(k + " selects the correct region", figure.at(figure.middle(k)) == k)
	screen.flip.pressed.emit()
	check("rear view mirrors the anatomy", figure.at(front) == "right_leg")
	screen.flip.pressed.emit()
	if DisplayServer.get_name() != "headless": await shot("vitals_atlas")
	screen.focus_effect("bleeding")
	check("bleeding opens the injured arm", screen.part == "right_arm" and button("Apply pressure", screen) != null)
	check("leg wound explains its speed penalty", screen.pace_note.text.contains("Leg injury"))
	var missing := button("Bind with fibre", screen)
	check("a missing wrap displays its requirement", missing != null and missing.disabled and missing.get_parent().get_child(1).text == "Needs 2 fibre")
	var dress := button("Dress", screen)
	check("selected wound offers a dressing", screen.part == "right_arm" and dress != null)
	if dress: dress.pressed.emit()
	check("treatment applies to selected arm", p.wounds[1].dress > 0.0)
	a.busy = 0.0
	screen.wardrobe.pressed.emit()
	var wear := button("Hide tunic", screen)
	if wear: wear.pressed.emit()
	screen.refresh()
	check("wardrobe equips from bag", a.traits.get("clothes", {}).get("body") == "hide_tunic")
	if DisplayServer.get_name() != "headless":
		await wait(0.35)
		await shot("vitals_gear")
	var off := button("Take off", screen)
	if off: off.pressed.emit()
	check("wardrobe returns equipment", a.bag.get("hide_tunic") == 1)
	tabs.current_tab = 1
	await wait(0.4)
	if DisplayServer.get_name() != "headless": await shot("vitals_nutrition")
	var food_button := button("Berries", screen)
	if food_button: food_button.pressed.emit()
	await hands_free()
	check("nutrition action eats from bag", a.bag.get("berries") == 3)
	tabs.current_tab = 2
	await wait(0.5)
	if DisplayServer.get_name() != "headless": await shot("vitals_physique")
	screen.hand.pressed.emit()
	check("changes lead hand from profile", p.adapt.left)
	a.busy = 0.0
	screen.grooming.beard.pressed.emit()
	check("shaving updates the body and appearance", p.adapt.beard < 1.0 and not a.traits.has("beard"))
	a.busy = 0.0
	a.bag.charcoal = 1
	med.sicken(a, "poison", 0.5)
	screen.focus_effect("poison")
	var cure := button("Take charcoal", screen)
	check("poison status opens the known remedy", tabs.current_tab == 0 and screen.part == "" and cure != null)
	if cure: cure.pressed.emit()
	check("direct treatment clears the ailment", not p.ill.has("poison"))
	screen.focus_effect("water")
	check("water status opens nutrition", tabs.current_tab == 1)
	done()
