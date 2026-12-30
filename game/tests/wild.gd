extends "res://tests/making.gd"
# parts: inputs

func inputs() -> void:
	await start()
	var a: Actor = main.me
	var b: Node = main.bindings
	b.open()
	b._reset()
	b._choose(KEY_B)
	press(KEY_G,true)
	press(KEY_G,false)
	await wait(.12)
	check("Rebinding swaps two occupied keys",b.physical(KEY_B) == KEY_G and b.action(KEY_B) == KEY_G)
	b.setup(main)
	check("Saved controls",b.label(KEY_B) == "G")
	b.close()
	await wait(.1)
	var near_tree := {}
	var next := INF
	for t: Dictionary in main.island.things.values():
		if t.kind == "tree" and t.pos.distance_to(a.position) < next:
			next = t.pos.distance_to(a.position)
			near_tree = t
	await stand(near_tree.pos + Vector2(0, 13))
	hold_click(near_tree.pos + Vector2.UP * 6.0, true)
	await until(func() -> bool: return have("stick") >= 2, 5.0)
	check("Held action repeats at the same tree",have("stick") >= 2)
	var other := {}
	for t: Dictionary in main.island.things.values():
		if t.kind == "tree" and t.pos.distance_to(a.position) > 120:
			other = t
			break
	var left: int = other.left
	await stand(other.pos + Vector2(0,12))
	hold_click(other.pos,false)
	check("Holding the button cannot harvest the next tree", other.left == left)
	await wait(.15)
	b.open()
	b._reset()
	b.close()
	await wait(.1)
	main.hud.toggle_screen("health")
	hold_click(other.pos,true)
	press(KEY_D,true)
	await wait(.15)
	check("Modal blocks movement and interaction",not a.moving and other.left == left)
	hold_click(other.pos,false)
	press(KEY_D,false)
	main.hud.close_screen()
	main.hud.toggle_pause()
	var saved_time: float = main.clock
	await wait(.15)
	check("Solo pause holds time",main.clock == saved_time)
	main.hud.toggle_pause()
	await wait(.2)
	check("Solo unpause",main.clock > saved_time)
	# Force the reliable traits packet to beat the first position snapshot.
	main._told("traits", [42, {"clothes": {"body": "fur_coat"}}])
	main.snapshot(main.clock, main.days, [[42, "player", a.position, 0.0, false, false, "", 90.0, "Guest", 10.0, 32.0]], PackedInt32Array(), false)
	check("Early clothing update survives a late position", main.actors[42].traits.get("clothes", {}).get("body") == "fur_coat")
	main.drop_actor(42)
	await done("inputs")

## Run with a real renderer, e.g. -- --bot=wild:show --port=51289.
func show() -> void:
	await wait(.3)
	main.host_game("Mara",4242)
	calm()
	var a: Actor = main.me
	var start := a.position
	main.clock = .385
	await wait(1.35)
	await shot("shore-01")
	check("3D terrain is attached", main.wild != null and main.wild.visible)
	check("Player model is in the world", main.wild.bodies.has(a.id))
	var p: Vector2 = start + Vector2(16,20)
	check("Picking round trips", main.wild.pick(main.screen_point(p), 0.0).distance_to(p) < .4)
	main.give(a,"torch")
	main.give(a,"spear")
	main.hold("spear")
	a.traits.offhand = "torch"
	main.tell_all("fire",[main.next_fire,start + Vector2(28, 29), 120.0])
	main.next_fire += 1
	main.mod.objects.add("canoe",start + Vector2(93, 96),{})
	for i in 5:
		var kind: String = ["leanto","drying_rack","chest","lamp","workbench"][i]
		if not Buildings.KINDS.has(kind): continue
		main.mod.objects.add(kind, start+Vector2(i*58-118,-60),{"t":0,"done":true,"hp":120.,"q":[],"out":{},"burn":190000.})
	await wait(.7)
	await shot("shore-02")
	main.clock = .971
	await wait(.65)
	await shot("shore-03")
	main.clock = .45
	for tab: String in ["bag","craft","health","journal","build","map"]:
		if not main.hud.screens.has(tab): continue
		main.hud.toggle_screen(tab)
		await wait(.45)
		await shot("shore-"+tab)
		main.hud.close_screen()
	main.hud.toggle_pause()
	main.bindings.open()
	await wait(.3)
	await shot("shore-controls")
	main.bindings.close()
	main.hud.toggle_pause()
	main.stop()
	await wait(.3)
	print("Renderer failures ",fails)
	get_tree().quit(fails)

func lodge() -> void:
	await wait(.2)
	await start()
	wise()
	main.animals.rng.seed = 4242
	var a: Actor = main.me
	var build: Build = main.mod.build
	var objects: Objects = main.mod.objects
	main.clock = .39
	main.mod.sky.force({"rain":0.0,"storm":0.0, "cloud":.1, "fog":.0})
	var point := meadow()
	await stand(point)
	main.scenery.fill(point)
	for id: int in main.island.things:
		var t: Dictionary = main.island.things[id]
		if t.pos.distance_to(point)<215 and t.left > 0: main.tell_all("left", [id,0])
	var anchor := build.snap("lodge", point, 0)
	for offset: Vector2 in [Vector2.ZERO,Vector2(0,40),Vector2(-52,0),Vector2(-52,40)]:
		if build.fits(a,"lodge",anchor+offset,0):
			anchor += offset
			break
	main.zoom = 1.65
	main.zooming = true
	main.ask("build_put", ["lodge",anchor,0,{},3])
	var sites := build.projects(a)
	check("Lodge commissioned", sites.size() == 1)
	await wait(1.25)
	await shot("shore-blueprint")
	if not sites.is_empty():
		var job: int = sites.keys()[0]
		give({"stick":100,"wood":260,"fibre":160,"big_leaf":70,"axe":1,"torch":1})
		for i in 24:
			if build.projects(a).is_empty(): break
			build.deliver(a, job)
		check("Materials reached all storeys",build.projects(a).is_empty())
		var stairs: Dictionary = objects.of("stairs")[0]
		a.bag = {"axe":1,"torch":1}
		main.hold("axe")
		await stand(stairs.pos + Vector2(18,125))
		main.tell_all("fire", [main.next_fire, a.position + Vector2(44,12), 150.0])
		main.next_fire += 1
		await wait(.8)
		await shot("shore-lodge")
		await stand(stairs.pos)
		await wait(.8)
		await shot("shore-interior")
		check("Cutaway",build.cutaway(objects.of("roof")[0]))
		build._use(a, stairs)
		await wait(1.5)
		check("Upstairs", a.traits.get("storey",0) == 1)
		await shot("shore-loft")
	main.stop()
	await wait(.5)
	get_tree().quit(fails)

func caverns() -> void:
	await wait(.15)
	await start()
	var c := Island.cave
	main.me.bag = {"torch":2,"glowcap":1}
	main.hold("torch")
	await stand(c.mouth(c.first) + Vector2(12,21))
	await wait(1.)
	await shot("shore-mouth")
	main.mod.caves.told("cave_go", c.landing(1,c.first,-1.0)+Vector2(10,30))
	await wait(.56)
	check("Enter cave",await until(func() -> bool: return main.mod.caves.going==Vector2.INF,12))
	await wait(1.5)
	await shot("shore-cave")
	check("Cave terrain loaded",main.wild.below and main.wild.terrain.tiles.size() > 0)
	main.stop()
	await wait(.3)
	get_tree().quit(fails)
