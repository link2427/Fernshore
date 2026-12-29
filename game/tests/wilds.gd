extends "res://tests/bot.gd"
# parts: ages1, ages2, ages3, famine, extinct, arrive, line, same, world
## Nothing appears just because the game needs it: life out of sight goes on by birth, hunger, hunters, age and moving on.

var w: Wilds
var days := 0.0

func open(world: int, far := 5600.0) -> void:
	seed(world)
	main.host_game("Hosty", world)
	main.set_process(false)
	for m: Module in main.mod.values(): m.set_process(false)
	for a: Actor in main.actors.values(): if a != main.me: main.drop_actor(a.id)
	w = main.animals.wilds
	main.animals.rng.seed = world
	main.animals.stored.clear()
	w.packed.clear()
	w.whole = false
	var c := Vector2i((main.me.position / Animals.SQUARE).floor())
	for x in range(-20, 21):
		for y in range(-20, 21): if Vector2(x, y).length() * Animals.SQUARE < far: w.people(c + Vector2i(x, y))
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
	open(world, 13000.0)
	main.mod.sky.reserve = 0.8
	var first := w.census()
	var made: int = main.animals.next_herd
	print("[%s] day 0 %s" % [part, first])
	var least := 1 << 30
	var most := 0
	var t0 := Time.get_ticks_msec()
	for i in 12:
		pass_days(10.0)
		var c := w.census()
		least = mini(least, mini(total(c, "plants"), total(c, "meat") * 4))
		most = maxi(most, total(c))
		if i % 3 == 2: print("[%s] day %d plants %d meat %d  %s" % [part, days, total(c, "plants"), total(c, "meat"), c])
	var why := {}
	for k: String in w.lost:
		var q := Species.base(k.get_slice(" ", 0)) + " " + k.get_slice(" ", 1)
		why[q] = why.get(q, 0) + w.lost[k]
	print("[%s] born %d moved %d %d ms lost %s" % [part, w.born, w.moved, Time.get_ticks_msec() - t0, why])
	var gone := 0
	for k: String in w.lost: gone += w.lost[k]
	check("every one is accounted for", total(first) + w.born - gone == total(w.census()), [total(first), w.born, gone, total(w.census())])
	check("no herd came from nowhere", main.animals.next_herd == made)
	check("grazers and hunters carry on for a hundred and twenty days", least >= 12, least)
	check("and do not flood the land", most < total(first) * 3, [total(first), most])
	check("they were born, moved on and died of different things", w.born > 200 and w.moved > 50 and w.lost.keys().any(func(k: String) -> bool: return k.ends_with(" eaten")) and w.lost.keys().any(func(k: String) -> bool: return k.ends_with(" age")))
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
			# they are looked for every 3 seconds, and we come 240 closer in each
			if a.position.distance_to(main.me.position) < Wilds.WAKE - 240.0 * 3.0 - 30.0 and a.mind.age > 0.1: near.append([a.kind, a.position.distance_to(main.me.position)])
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

## Whoever you meet again is the one you met before
func same() -> void:
	main.host_game("Hosty", 4242)
	main.me.dead = true
	main.me.back = 1e9
	w = main.animals.wilds
	await wait(1.0)
	var from: Vector2 = main.me.position
	var who := {}
	for a: Actor in main.actors.values(): if a.kind != "player": who[a.mind.uid] = [a.kind, a.mind.male, a.mind.herd, a.traits.get("tone", 0)]
	check("everybody has an identity", who.size() > 8 and not who.has(0), who.size())
	var corpse: Actor = main.actors.values().filter(func(a: Actor) -> bool: return a.kind != "player")[0]
	var cid: int = corpse.mind.uid
	var lay := corpse.position
	main.animals._die(corpse, null)
	corpse.meat = 1
	main.me.position = from + Vector2(9000, 0)
	main.animals.refill = 0.0
	await wait(1.5)
	check("they are not around me any more", not main.actors.values().any(func(a: Actor) -> bool: return a.kind != "player" and who.has(a.mind.uid) and a.position.distance_to(main.me.position) > Animals.GONE))
	var number: int = main.number
	main.save()
	main.stop()
	main.host_game("Hosty", 0, number)
	main.me.position = from
	main.animals.refill = 0.0
	await wait(1.5)
	var again := 0
	var wrong := []
	for a: Actor in main.actors.values():
		if a.kind == "player" or not who.has(a.mind.uid): continue
		again += 1
		if who[a.mind.uid] != [a.kind, a.mind.male, a.mind.herd, a.traits.get("tone", 0)]: wrong.append([who[a.mind.uid], a.kind])
	check("they are all there after a walk and a reload", again >= who.size() - 2, [again, who.size()])
	check("and still themselves", wrong.is_empty(), wrong)
	var body: Array = main.actors.values().filter(func(a: Actor) -> bool: return a.kind != "player" and a.mind.uid == cid)
	check("the carcass lies where it fell", body.size() == 1 and body[0].dead and body[0].position.distance_to(lay) < 60.0, body.size())
	await done()

## The whole world is alive, and that costs little
func world() -> void:
	main.host_game("Hosty", 4242)
	main.set_process(false)
	w = main.animals.wilds
	w.look_ahead([main.me.position])
	var t0 := Time.get_ticks_msec()
	while not w.queue.is_empty(): w.people(w.queue.pop_back())
	while not w.whole: w.fill(200000)
	var filled := Time.get_ticks_msec() - t0
	var all := w.census()
	check("the whole world has its animals", total(all) > 30000 and all.size() >= 12, [total(all), all, filled])
	for r: Vector2i in main.animals.stored: w.looked[r] = w.now()
	main.clock += 0.1
	t0 = Time.get_ticks_usec()
	var worst := 0
	var long := 0
	for r: Vector2i in main.animals.stored.keys():
		var t1 := Time.get_ticks_usec()
		w.live(r)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
		if Time.get_ticks_usec() - t1 > 8000: long += 1
	var each := (Time.get_ticks_usec() - t0) / 1000.0
	check("all of them live on for little work", each < 5400.0, "%d regions, %.0f ms every 90 s, worst %.1f ms, %d over 8 ms" % [main.animals.stored.size(), each, worst / 1000.0, long])
	t0 = Time.get_ticks_msec()
	main.save()
	var saved := Time.get_ticks_msec() - t0
	check("saving is quick", saved < 700, [saved, FileAccess.get_file_as_bytes(Saves.path(main.number)).size() / 1000])
	var before := total(w.census())
	var number: int = main.number
	main.stop()
	t0 = Time.get_ticks_msec()
	main.host_game("Hosty", 0, number)
	main.set_process(false)
	check("everybody is still there", main.animals.wilds.whole and absi(total(main.animals.wilds.census()) - before) < 60, [before, total(main.animals.wilds.census()), Time.get_ticks_msec() - t0])
	await done()
