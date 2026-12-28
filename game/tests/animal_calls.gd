extends "res://tests/bot.gd"
# parts: voices, lures, banks

var animals: Animals
var calls: AnimalCalls
var at: Vector2

func _start() -> void:
	main.host_game("Listener", 4242)
	main.set_process(false)
	for a: Actor in main.actors.values():
		if a != main.me: main.drop_actor(a.id)
	animals = main.animals
	calls = animals.calls
	at = main.me.position
	main.mod.sky.force({"rain": 0.0, "storm": 0.0})

func _done() -> void:
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()

func voices() -> void:
	_start()
	var adult := animals.make("bellower", at + Vector2.RIGHT * 100.0)
	var calf := animals.make("bellower", at + Vector2.RIGHT * 450.0, 0.5)
	adult.mind.herd = 7
	calf.mind.herd = 7
	var asleep := animals.make("thornwall", at + Vector2.LEFT * 600.0)
	asleep.mind.do = "sleep"
	var hunter := animals.make("duskrunner", at + Vector2.UP * 300.0)
	hunter.mind.full = 20.0
	animals._count_all()
	calls.step(14.0)
	calls.social(calf)
	check("a calf separated from an adult calls", calls.recent.size() == 1 and calls.recent[0].meaning == "separation")
	check("the parent comes looking", adult.mind.do == "go" and adult.mind.to == calf.position)
	check("a hungry pack hunter eavesdrops", hunter.mind.heard == calf.position and hunter.mind.heard_for > 0.0)
	check("a warning can interrupt a contact call", calls.say(calf, "alarm", "duskrunner"))
	check("an alarm wakes a sleeping neighbour", asleep.mind.do != "sleep")
	check("other sentries do not drown it out", not calls.say(adult, "alarm", "duskrunner"))
	check("predator classes sound different", AnimalCalls.alarm_pitch("old_king") < AnimalCalls.alarm_pitch("tidejaw") and AnimalCalls.alarm_pitch("tidejaw") < AnimalCalls.alarm_pitch("duskrunner") and AnimalCalls.alarm_pitch("player") > AnimalCalls.alarm_pitch("duskrunner"))
	var accent: int = adult.mind.dialect
	var saved := animals.pack(adult)
	saved[1] = -adult.position
	saved[7].home = saved[1]
	var id := animals.next_id
	animals.put_back(saved)
	check("a returning animal keeps its dialect", main.actors[id].mind.dialect == accent and accent != AnimalCalls.dialect(saved[1]))
	saved[7].erase("dialect")
	id = animals.next_id
	animals.put_back(saved)
	check("older saves inherit a regional dialect", main.actors[id].mind.dialect == AnimalCalls.dialect(saved[1]))
	for meaning: String in AnimalCalls.MEANINGS:
		calls.step(45.0)
		check(meaning + " reaches listeners", calls.say(adult, meaning) and not calls.say(adult, meaning))
	_done()

func lures() -> void:
	_start()
	var adult := animals.make("fernback", at + Vector2(270, 10))
	var stranger := animals.make("fernback", at + Vector2(280, 10))
	var accent: int = adult.mind.dialect
	stranger.mind.dialect = (accent + 1) % 4
	var hungry := animals.make("duskrunner", at + Vector2(420, 10))
	hungry.mind.full = 22.0
	var full := animals.make("duskrunner", at + Vector2(60, 0))
	full.mind.full = 150.0
	var tame := animals.make("fernback", at + Vector2(100, 10))
	tame.mind.tame = {"owner": "Listener"}
	var far := animals.make("fernback", at + Vector2(1220, 10))
	far.mind.dialect = accent
	animals._count_all()
	check("no response to an invalid imitation", calls.imitate(main.me, "none", "offspring", accent, 1100.0) == 0)
	check("a local and a hungry predator investigate", calls.imitate(main.me, "fernback", "offspring", accent, 1100.0) == 2)
	check("both follow the sound, not the player", adult.mind.to == at and hungry.mind.to == at and hungry.mind.prey == 0)
	check("dialect, satiation, distance and tame orders matter", stranger.mind.do == "idle" and full.mind.do == "idle" and far.mind.do == "idle" and tame.mind.do == "idle")
	check("they ignore a repeated decoy", calls.imitate(main.me, "fernback", "offspring", accent, 1100.0) == 0)
	calls.step(22.0)
	main.mod.sky.force({"rain": 1.0, "storm": 0.0})
	check("rain shortens the hearing range", calls.imitate(main.me, "fernback", "separation", accent, 600.0) == 1)
	check("imitations do not count as field observations", calls.recent.is_empty())
	_done()

func banks() -> void:
	_start()
	var flow: RiverFlow = main.mod.rivers.flow
	var dry := RiverFlow.cell(at)
	var watered := dry + Vector2i.RIGHT * 6
	var bank := RiverFlow.center(watered)
	main.me.position = at + Vector2.UP * 1600.0
	var animal := animals.make("bellower", RiverFlow.center(dry))
	animal.mind.panic = 0.0
	animal.mind.wet = 65.0
	for c: Vector2i in [dry, watered]:
		var d := flow._survey(c)
		d.natural = c == dry
		d.kind = "" if c == dry else "channel"
		d.sea = false
		d.water = 0.0 if c == dry else 0.56
		flow.cells[c] = d
	flow._index()
	check("new course has a dry bank and a water source", flow.wetland(animal.position) < -0.25 and flow.water_target(animal.position) == bank)
	animals._live(animal, 0.2)
	animals._think(animal, 0.2)
	check("a displaced herbivore heads to the fresh water", animal.mind.has("crossing") and animal.mind.do == "go" and animal.mind.to.distance_to(bank) < 90.0, animal.mind.to)
	_done()
