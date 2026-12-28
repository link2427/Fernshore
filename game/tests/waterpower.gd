extends "res://tests/bot.gd"
# parts: machines, irrigation

# A straight river keeps the tests independent of small changes to world generation.
class Bank extends Island:
	func make(_seed: int) -> void: pass
	func height(_p: Vector2) -> float: return 0.5
	func natural_ground(p: Vector2) -> int: return Island.RIVER if RiverFlow.cell(p).y == 0 else Island.GRASS

func prepare() -> RiverFlow:
	main.host_game("Miller", 4242)
	main.set_process(false)
	main.clock = 0.5
	main.mod.sky.rain = 0.0
	main.mod.sky.year_part = 0.375
	var flow: RiverFlow = main.mod.rivers.flow
	flow.configure(Bank.new(1))
	return flow

func finish() -> void:
	main.stop()
	Saves.erase(main.number)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()

func place(kind: String, c: Vector2i) -> Dictionary:
	var id: int = main.mod.objects.add(kind, RiverFlow.center(c), {"done": true, "t": 0, "hp": 1.0})
	return main.mod.objects.all[id]

func machines() -> void:
	var flow := prepare()
	var build: Build = main.mod.build
	var bench := place("workbench", Vector2i(0, 1))
	var forge := place("forge", Vector2i(-1, 1))
	var loom := place("loom", Vector2i(1, 1))
	main.me.position = bench.pos
	main.give(main.me, "grain", 17)
	main.ask("build_mill", bench.id)
	check("still water cannot mill", have("grain") == 17 and not bench.data.has("q"))
	flow.sync({Vector2i.ZERO: {"kind": "waterwheel"}})
	flow.step(12.0, 0, 0.0)
	var power := build.wheel(bench)
	check("current reaches the bench", power > 0.0, power)
	var origin := RiverFlow.center(Vector2i.ZERO)
	for v: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.ONE.normalized()]:
		check("six metre shaft has equal range", main.mod.rivers.power(origin + v * 155.0) > 0.0 and main.mod.rivers.power(origin + v * 157.0) == 0.0)
	var upper := place("grain_mill", Vector2i(-1, 2))
	check("ground mill accepts a shaft", build.wheel(upper) == power)
	upper.data.level = 1
	check("wheel cannot drive through a loft", build.wheel(upper) == 0.0)
	if power <= 0.0:
		finish()
		return
	main.ask("build_mill", loom.id)
	main.ask("build_mill", place("workbench", Vector2i(24, 1)).id)
	check("only a workbench in reach", have("grain") == 17)
	main.ask("build_mill", bench.id)
	check("queued from the bag", have("grain") == 5 and bench.data.q.size() == 1)
	main.mod.craft.opened = bench.id
	main.hud.toggle_screen("craft")
	main.hud.update_screen()
	check("mill control on the bench", main.mod.craft.craft_screen.work.get_child_count() >= 3)
	main.hud.close_screen()
	var job: Dictionary = bench.data.q[0]
	main.clock += 3.0 / main.DAY
	var left := Build.remaining(job, build.now())
	var current: Vector2 = flow.cells[Vector2i.ZERO].flow
	flow.cells[Vector2i.ZERO].flow = Vector2.ZERO
	build._work(bench)
	main.clock += 30.0 / main.DAY
	build._work(bench)
	check("stalled mill keeps its progress", job.end == 0.0 and is_equal_approx(left, job.left) and left < job["for"])
	flow.cells[Vector2i.ZERO].flow = current
	build._work(bench)
	check("resumes at the current speed", is_equal_approx(job.end, build.now() + left / power))
	main.clock += (left / power + 1.0) / main.DAY
	build._work(bench)
	main.ask("build_out", bench.id)
	check("milled flour collected once", have("flour") == 12 and bench.data.q.is_empty())
	main.ask("build_mill", bench.id)
	main.give(main.me, "thread", 6)
	main.mod.craft.note_seen(main.me)
	main.mod.craft.opened = loom.id
	main.mod.craft.craft_screen.picked = "cloth"
	main.hud.toggle_screen("craft")
	check("preview accounts for the driven shuttle", is_equal_approx(main.mod.craft.craft_screen._power(main.me), power))
	main.ask("make", "cloth")
	main.hud.close_screen()
	build.put_in_line(forge, "iron_bloom", {"iron_bloom": 1}, 90.0)
	check("powered shuttle, bellows still need fuel", loom.data.q[0].end < build.now() + 30.0 and forge.data.q[0].end == 0.0)
	forge.data.burn = build.now() + 100.0
	build._work(forge)
	check("bellows speed a lit forge", forge.data.q[0].end < build.now() + 90.0)
	main.clock += 5.0 / main.DAY
	flow.sync({})
	build._work(forge)
	check("forge reverts to hand power", is_equal_approx(forge.data.q[0].end - build.now(), 90.0 - (1.0 + power) * 5.0))
	main.ask("build_unload", bench.id)
	main.ask("build_unload", bench.id)
	check("recover grain from a stalled batch once", have("grain") == 5 and bench.data.q.is_empty())
	finish()

func irrigation() -> void:
	var flow := prepare()
	var farm: Farm = main.mod.farm
	var nature: Nature = main.mod.nature
	var field := place("plot", Vector2i(0, 3))
	main.me.position = field.pos
	flow.sync({Vector2i(0, 1): {"kind": "channel"}, Vector2i(0, 2): {"kind": "channel"}})
	flow.step(60.0, 0, 0.0)
	main.give(main.me, "grain_seed")
	main.give(main.me, "waterskin_clean")
	farm._plant(main.me, field, "grain_seed")
	for i in 10: farm.grow(field, 0.1)
	check("irrigation grows the crop in dry weather", field.data.wet and field.data.get("grow", 0.0) > 0.1)
	check("no manual watering", farm._say(main.me, field) != "Water" and have("waterskin_clean") == 1)
	check("irrigation shown on the field", nature._field(field.pos) and nature.state.text == "Irrigated")
	var c: Vector2i = main.island.cell_of(field.pos)
	var wet := [0.2, 0.6, 0.3, 0.0]
	var dry := wet.duplicate()
	nature.skies[main.island.chunk_of(nature.middle(c))] = [0.0, 1.0]
	for i in 10: nature._live(c, wet, 20.0)
	flow.sync({RiverFlow.cell(nature.middle(c)): {"kind": "ditch"}})
	for i in 10: nature._live(c, dry, 20.0)
	check("ditch drains wild roots, channel feeds them", dry[0] < wet[0] and wet[0] > 0.3, [dry, wet])
	for i in 10: farm.grow(field, 0.1)
	check("dry field needs water again", not field.data.wet and farm._say(main.me, field) == "Water")
	finish()
