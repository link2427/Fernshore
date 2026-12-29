extends "res://tests/bot.gd"
# parts: ages1, ages2, ages3, famine, extinct, arrive, line
## Nothing appears just because the game needs it: life out of sight goes on by birth, hunger, hunters, age and moving on.

var w: Wilds
var days := 0.0

func open(world: int) -> void:
	seed(world)
	main.host_game("Hosty", world)
	main.set_process(false)
	for m: Module in main.mod.values(): m.set_process(false)
	for a: Actor in main.actors.values(): if a != main.me: main.drop_actor(a.id)
	w = main.animals.wilds
	main.animals.rng.seed = world
	main.animals.stored.clear()
	w.look_ahead([main.me.position])
	while not w.queue.is_empty(): w.people(w.queue.pop_back())
	for r: Vector2i in main.animals.stored: w.looked[r] = w.now()

func done() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

## n days for everybody nobody is near
func pass_days(n: float) -> void:
	for i in int(n / 0.1):
		days += 0.1
		main.clock += 0.1
		if main.clock >= 1.0:
			main.clock -= 1.0
			main.days += 1
			main.mod.sky._season()
		for r: Vector2i in main.animals.stored.keys(): w.live(r)

func total(c: Dictionary, eats := "") -> int:
	var n := 0
	for k: String in c: if eats == "" or (Species.of(k).eats == "plants") == (eats == "plants"): n += c[k]
	return n

func ages1() -> void: await _ages(4242)
func ages2() -> void: await _ages(77)
func ages3() -> void: await _ages(9001)
func _ages(world: int) -> void:
	open(world)
	main.mod.sky.reserve = 0.8
	var first := w.census()
	var made: int = main.animals.next_herd
	print("[%s] day 0 %s" % [part, first])
	var least := 1 << 30
	var most := 0
	var t0 := Time.get_ticks_msec()
	for i in 12:
		pass_days(5.0)
		var c := w.census()
		least = mini(least, mini(total(c, "plants"), total(c, "meat") * 4))
		most = maxi(most, total(c))
		if i % 3 == 2: print("[%s] day %d plants %d meat %d  %s" % [part, days, total(c, "plants"), total(c, "meat"), c])
	print("[%s] born %d moved %d %d ms lost %s" % [part, w.born, w.moved, Time.get_ticks_msec() - t0, w.lost])
	var gone := 0
	for k: String in w.lost: gone += w.lost[k]
	check("every one is accounted for", total(first) + w.born - gone == total(w.census()), [total(first), w.born, gone, total(w.census())])
	check("no herd came from nowhere", main.animals.next_herd == made)
	check("grazers and hunters carry on for sixty days", least >= 12, least)
	check("and do not flood the land", most < total(first) * 3, [total(first), most])
	check("they were born, moved on and died of different things", w.born > 50 and w.moved > 5 and w.lost.keys().any(func(k: String) -> bool: return k.ends_with(" eaten")) and w.lost.keys().any(func(k: String) -> bool: return k.ends_with(" age")))
	await done()

func famine() -> void:
	open(77)
	main.mod.sky.reserve = 0.8
	pass_days(3.0)
	var before := w.census()
	main.mod.sky.reserve = 0.0
	pass_days(6.0)
	var after := w.census()
	check("a long drought empties the land", total(after) < total(before) * 0.5, [before, after, w.lost])
	await done()

func extinct() -> void:
	open(4242)
	main.mod.sky.reserve = 0.8
	for l: Array in main.animals.stored.values():
		for e: Array in l.duplicate(): if Species.base(e[1][0]) == "fernback": l.erase(e)
	pass_days(20.0)
	check("a kind that is gone stays gone", w.census().get("fernback", 0) == 0, w.census())
	main.set_process(true)
	main.animals.refill = 0.0
	await wait(8.0)
	check("also where people are", main.animals.count("fernback", main.me.position) == 0)
	var n := 0
	for a: Actor in main.actors.values(): if a.kind != "player": n += 1
	check("the others are there when you come", n > 3, n)
	await done()

## Whoever comes into view was somewhere else before
func arrive() -> void:
	main.host_game("Hosty", 4242)
	main.days = 5
	main.me.dead = true
	main.me.back = 1e9
	var seen := {}
	var near := []
	var from: Vector2 = main.me.position
	await wait(14.0)
	for a: Actor in main.actors.values(): seen[a.id] = true
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 32000:      # faster than anybody rides
		main.me.position = from + Vector2((Time.get_ticks_msec() - t0) * 0.24, 0)
		main.me.goal = main.me.position
		await get_tree().process_frame
		for a: Actor in main.actors.values():
			if a.kind == "player" or seen.has(a.id): continue
			seen[a.id] = true
			if a.position.distance_to(main.me.position) < 1500.0 and a.mind.age > 0.1: near.append([a.kind, a.position.distance_to(main.me.position)])
	print("[arrive] met ", seen.size(), " waiting for people ", w)
	check("nobody steps out of thin air", near.is_empty(), near)
	check("there is life on the way", seen.size() > 25, seen.size())
	await done()

## The king is followed by his own family, or by nobody
func line() -> void:
	open(4242)
	var h: Hunt = main.mod.hunt
	var old: String = h.king.name
	h.king.kin = [[5.0, true], [0.5, false]]
	h.king.dead = 0.5
	for i in 6: h._king(0.5)
	check("his son follows him", h.king.name != old and h.king.dead <= 0.0 and absf(h.king.mind.age - 5.0) < 0.1 and h.king.kin.size() == 1, h.king)
	h.king.kin = [[0.5, false]]
	h.king.dead = 0.5
	h._king(1.0)
	check("a young one has to grow up first", h.king.dead > 0.0)
	h.king.kin = []
	for i in 4000: h._king(5.0)
	check("without heirs there is no king", h.king.dead > 0.0)
	await done()
