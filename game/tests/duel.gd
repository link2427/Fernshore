extends "res://tests/beasts.gd"
# parts: moves, edges, guard, shafts, breaks, mounted, recovery
## Test actual host requests, contact timing, and persistence of projectiles.

func equip(item: String) -> void:
	main.me.bag[item] = 1
	main.me.hold = item
	main.me.wind = 100.0
	main.me.busy = 0.0
	main.mod.hunt.again = 0.0

func target(kind: String, at: Vector2) -> Actor:
	var animal := put(kind, at)
	animal.mind.wait = 999.0
	animal.mind.stuck = 0.0
	animal.turn = 0
	return animal

## One move from beginning to end: [health lost, how far the body went]
func _move(kind: String, move: String, at: Vector2, away := Vector2.ZERO) -> Array:
	var animals: Animals = main.animals
	var p: Actor = main.me
	var a := put(kind, Vector2.ZERO)
	a.face(Vector2.RIGHT)
	a.mind.wait = 1e9
	p.position = a.position + at.normalized() * (at.length() + animals.wide(a) + 9.0)
	p.goal = p.position
	p.hp = 100.0
	p.dead = false
	main.mod.hunt.safe.clear()
	var from := a.position
	animals._strike(a, p, move)
	var gone := 0.0
	var i := 0
	while i < 90 and not a.mind.strike.is_empty() and a.mind.strike.count == 0:
		if i == 5 and away != Vector2.ZERO:
			p.position += away
			p.goal = p.position
		a.mind.bite = 9.0
		animals._assault(a, 0.033)
		gone = maxf(gone, a.position.distance_to(from))
		i += 1
	var lost := 100.0 - p.hp
	main.drop_actor(a.id)
	return [snappedf(lost, 0.1), roundi(gone)]

func moves() -> void:
	await open()
	main.mod.medical.people.clear()
	for id: int in main.island.near(spot, 420.0): main.island.things[id].left = 0
	main.set_process(false)
	for e: Array in [["duskrunner", "snap", 14], ["palecrest", "rake", 12], ["ashstrider", "kick", 14], ["mirehorn", "hook", 18], ["fernback", "ram", 12],
			["longshade", "stomp", 24], ["old_king", "snap", 26], ["duskrunner", "pounce", 90]]:
		var ahead := Vector2(e[2], 0)
		var stood := _move(e[0], e[1], ahead)
		var stepped := _move(e[0], e[1], ahead, Vector2(-20, 95))
		check(e[0] + " " + e[1], stood[0] > 1.0 and stepped[0] == 0.0 and (stood[1] > 4 or e[1] == "stomp"), [stood, stepped])
	var behind := _move("old_king", "sweep", Vector2(-30, 0))
	var before := _move("old_king", "sweep", Vector2(40, 0))
	check("a tail reaches who stands behind", behind[0] > 1.0 and before[0] == 0.0, [behind, before])
	main.set_process(true)
	await done()

func mounted() -> void:
	await open()
	for id: int in main.island.near(spot, 320.0): main.island.things[id].left = 0
	var h: Hunt = main.mod.hunt
	var p: Actor = main.me
	var mount := target("bellower", Vector2.ZERO)
	main.mod.taming.own(mount, p.character_id)
	mount.mind.tame.learnt = ["ride"]
	main.mod.taming.ride(p, mount)
	var trust: float = mount.mind.tame.trust
	var health := mount.hp
	var enemy := target("duskrunner", Vector2(54, 0))
	enemy.mind.prey = p.id
	enemy.mind.do = "circle"
	enemy.mind.to = spot
	enemy.mind.pace = 0.0
	await wait(0.10)
	check("only the pursuing attacker drives the warning", h.threat().get("id") == enemy.id, h.threat())
	enemy.mind.do = "idle"
	var hp := enemy.hp
	equip("spear")
	main.swing_at(Vector2(54, 0))
	await wait(0.07)
	check("no damage before the mounted thrust reaches its target", enemy.hp == hp and mount.hp == health)
	await wait(0.39)
	check("mounted spear reaches the predator", enemy.hp < hp)
	check("rider and mount retain trust", p.traits.get("ride") == mount.id and mount.hp == health and mount.mind.tame.trust == trust)
	check("the warning clears on disengagement", h.threat().is_empty())
	equip("bow")
	p.bag["arrow"] = 1
	enemy.position = spot + Vector2(138, 0)
	enemy.mind.impulse = Vector2.ZERO
	hp = enemy.hp
	h.shoot(Vector2(138, 0), 1.0, true)
	await wait(0.42)
	check("the shot clears the mount too", enemy.hp < hp and mount.hp == health and mount.mind.tame.trust == trust)
	main.mod.taming.ride(p, mount)
	check("ownership is tied to character, not display name", not h.Fight.eligible(p, mount))
	var guest: Actor = main.add_player(808, p.title)
	check("a duplicate name gets a different identity", guest.character_id != p.character_id and h.Fight.eligible(guest, mount))
	main.drop_actor(guest.id)
	await done()

func recovery() -> void:
	await open()
	equip("spear")
	var h: Hunt = main.mod.hunt
	var p: Actor = main.me
	# Drive the same order as the local and host steps, without regeneration.
	main.swing_at(Vector2(52, 0))
	var after := p.wind
	main.swing_at(Vector2(52, 0))
	main.ask("hit", Vector2(52, 0))
	check("a double press charges one accepted strike", after < 100.0 and p.wind == after)
	var elapsed := p.busy - 0.09
	h._mine(elapsed)
	p.busy -= elapsed
	h.host_step(elapsed)
	main.swing_at(Vector2(52, 0))
	check("a late input waits without spending", not h.queued.is_empty() and p.wind == after)
	h._mine(0.10)
	p.busy = 0.0
	h.host_step(0.10)
	h._mine(0.01)
	check("the buffer survives the host's final recovery frame", h.queued.is_empty() and p.busy > 0.0 and p.wind == 2.0 * after - 100.0)
	h.dodge(Vector2.RIGHT)
	var paid := p.wind
	for interval: float in [0.30, 0.20, 0.30]:
		h.host_step(interval)
		h._mine(interval)
		main.ask("hunt_dodge", Vector2.LEFT)
		check("no fresh movement or charge while dodge recovers", p.wind == paid and h.dash_for == 0.0 and h.dash == Vector2.RIGHT)
	var guest: Actor = main.add_player(892, "Away")
	guest.position = spot
	guest.hold = "spear"
	guest.bag = {"spear": 1}
	guest.wind = 100.0
	main._asked(guest.id, "hit", Vector2.RIGHT * 50)
	main._asked(guest.id, "hit", Vector2.RIGHT * 50)
	check("the host gates repeated guest attacks", guest.wind == after)
	main._asked(guest.id, "hunt_dodge", Vector2.LEFT)
	main._asked(guest.id, "hunt_dodge", Vector2.LEFT)
	check("one guest dodge charge and protection", guest.wind == after - h.DODGE and h.dodging(guest))
	main.drop_actor(guest.id)
	await done()

func edges() -> void:
	await open()
	equip("spear")
	var h: Hunt = main.mod.hunt
	var b := target("duskrunner", Vector2(54, 0))
	var hp := b.hp
	main.swing_at(Vector2(54, 0))
	check("the point has not reached it at windup", b.hp == hp and h.active.has(main.me.id))
	b.position += Vector2(0, 105)
	await wait(0.44)
	check("sidestepping during windup gives a miss", b.hp == hp and h.last_action == "Miss")
	b.position = spot + Vector2(58, 0)
	var left := target("duskrunner", Vector2(35, -42))
	var right := target("duskrunner", Vector2(35, 42))
	var rear := target("duskrunner", Vector2(-35, 0))
	main.ask("hunt_heavy", Vector2(64, 0))
	await wait(0.51)
	check("a low sweep can catch the pack", b.hp < hp and left.hp < hp and right.hp < hp, [left.hp, b.hp, right.hp])
	check("the sweep never hits behind", rear.hp == hp)
	check("costs breath", main.me.wind < 95)
	empty()
	equip("club")
	b = target("duskrunner", Vector2(53, 0))
	main.ask("hunt_heavy", Vector2(53, 0))
	await wait(0.50)
	check("the club knocks its target back", b.position.x > spot.x + 61.0 and b.mind.stuck > 0.5, b.mind.stuck)
	check("impact leaves a regional wound", not b.mind.wounds.is_empty())
	equip("knife")
	b.position = spot + Vector2(30, 0)
	b.mind.impulse = Vector2.ZERO
	hp = b.hp
	main.ask("hunt_heavy", Vector2(30, 0))
	await wait(0.20)
	check("knife takes hold before the finish", h.last_action == "Grapple" and b.hp == hp and b.mind.stuck > 0.0)
	await wait(0.16)
	check("finish a staggered target", b.dead or b.hp < hp - 20)
	equip("spear")
	main.me.wind = 1.0
	main.ask("hit", Vector2.RIGHT)
	check("the host refuses an exhausted strike", not h.active.has(main.me.id))
	empty()
	equip("spear")
	var off := target("duskrunner", Vector2(1, 6))
	var centre := target("duskrunner", Vector2(7, 0))
	main.swing_at(Vector2(64, 0))
	var move: Dictionary = h.active[main.me.id]
	var stone := {"terrain": true, "kind": "rock", "pos": spot + Vector2(30, 0)}
	var stopped := h._trace(main.me, move, [], [stone], spot + Vector2(64, 0))
	check("a blocked hit is distinct from a miss", stopped and h.last_action == "Blocked")
	h._trace(main.me, move, [off, centre], [], spot + Vector2(64, 0))
	check("aim breaks a tie between overlapping targets", off.hp > centre.hp)
	await done()

func breaks() -> void:
	await open()
	equip("club")
	var b := target("duskrunner", Vector2(46, 0))
	main.ask("hunt_heavy", Vector2(30, 10))
	await wait(0.55)
	check("a club smash fractures a leg", b.mind.fracture > 0.0 and b.mind.limp > 0.75, b.mind.wounds)
	var saved: Array = main.animals.pack(b)
	empty()
	main.animals.put_back(saved)
	b = main.actors.values().filter(func(a: Actor) -> bool: return a.kind == "duskrunner")[0]
	main.animals._charge(b, main.me, false)
	check("a broken leg prevents charging after reload", b.traits.has("fracture") and b.mind.do == "flee")
	empty()
	equip("axe")
	b = target("thornwall", Vector2(59, 0))
	var before := b.hp
	main.ask("hunt_heavy", Vector2(59, 0))
	await wait(0.51)
	var damage := before - b.hp
	check("axe splits local armour", b.mind.split.get("body", 0.0) > 0.5 and not b.mind.split.has("head"), b.mind.split)
	b.position = spot + Vector2(59, 0)
	b.mind.impulse = Vector2.ZERO
	before = b.hp
	equip("axe")
	main.ask("hunt_heavy", Vector2(59, 0))
	await wait(0.51)
	check("second chop breaks through", b.mind.split.get("body", 0.0) == 1.0 and before - b.hp > damage)
	await done()

func guard() -> void:
	await open()
	equip("shield")
	var p: Actor = main.me
	var a := target("duskrunner", Vector2(36, 0))
	var hp := p.hp
	main.ask("hunt_brace", [true, 0.0])
	main.animals._land(a, p)
	check("a timed parry interrupts and stuns", hp == p.hp and a.mind.stuck > 0.7)
	await wait(0.29)
	a.position = p.position + Vector2(36, 0)
	var wind := p.wind
	main.animals._land(a, p)
	check("sustaining guard costs more", hp == p.hp and p.wind < wind - 8.0)
	a.position = p.position - Vector2(36, 0)
	main.animals._land(a, p)
	check("flanking bypasses the shield", hp > p.hp)
	main.ask("hunt_brace", [false, 0.0])
	p.wind = 100.0
	main.ask("hunt_dodge", Vector2.UP)
	main.ask("hunt_dodge", Vector2.DOWN)
	check("dodge consumes stamina once", p.wind == 76.0 and main.mod.hunt.dodging(p))
	await wait(0.46)
	check("no invulnerability during recovery", not main.mod.hunt.dodging(p) and main.mod.hunt.readout().roll < 1.0)
	await wait(0.6)
	check("dodge recovers", main.mod.hunt.readout().roll == 1.0)
	await done()

func shafts() -> void:
	await open()
	for id: int in main.island.near(spot, 580.0): main.island.things[id].left = 0
	equip("spear")
	var h: Hunt = main.mod.hunt
	var b := target("bellower", Vector2(157, 0))
	main.mod.craft.of(main.me).facts["spear"] = {"wear": 0.22}
	main.ask("hunt_throw", Vector2(157, 0))
	check("spear stays in hand until release", have("spear") == 1)
	await wait(0.78)
	check("thrown spear lodges in the hide", have("spear") == 0 and b.mind.arrows.get("spear", 0) == 1 and b.traits.has("shafts"))
	var saved: Array = main.animals.pack(b)
	empty()
	main.animals.put_back(saved)
	b = main.actors.values().filter(func(a: Actor) -> bool: return a.kind == "bellower")[0]
	check("a lodged weapon survives unloading", b.traits.has("shafts") and b.mind.arrows.has("spear"))
	main.animals.hurt(b, 800.0, main.me)
	h.butcher(main.me, b)
	check("butchering recovers the weapon once", have("spear") == 1 and not b.traits.has("shafts"))
	check("material and wear travel with the spear", main.mod.craft.of(main.me).facts.get("spear", {}).get("wear", 0.0) == 0.22)
	equip("spear")
	main.ask("hunt_throw", Vector2(-180, 0))
	await wait(1.45)
	check("a miss leaves a recoverable spear", main.mod.objects.of("laid").any(func(o: Dictionary) -> bool: return o.data.item == "spear"))
	equip("bow")
	main.ask("hunt_shoot", [Vector2(150, 0), 1.0, true])
	check("no phantom arrows", h.shots.is_empty())
	empty()
	var flyer := target("skyrake", Vector2(176, 0))
	flyer.traits["alt"] = 1
	flyer.set_meta("alt", 92.0)
	var full := flyer.hp
	main.me.bag["arrow"] = 2
	h.shoot(Vector2(176, 0), 1.0, true)
	await wait(0.48)
	check("a level shot passes under the bird", flyer.hp == full)
	h.shoot(Vector2(176, 0), 1.0, true, flyer.altitude())
	await wait(0.42)
	check("a raised shot reaches the bird", flyer.hp < full)
	await done()

## Visual fixture, run with --bot=duel:gallery on a graphics display.
func gallery() -> void:
	await open()
	for id: int in main.island.near(spot, 220.0): main.island.things[id].left = 0
	equip("spear")
	main.me.bag["shield"] = 1
	main.me.traits["offhand"] = "shield"
	main.me.turn = 0
	var first := target("duskrunner", Vector2(68, -24))
	var second := target("duskrunner", Vector2(52, 44))
	var far := target("bellower", Vector2(180, -84))
	far.mind.name = "Greymuzzle"
	far.mind.shafts = [["arrow", Vector2(-13, 0), -0.45]]
	main.animals.ready(far)
	first.turn = 4
	second.turn = 5
	far.turn = 3
	await wait(2.4)
	main.animals._strike(first, main.me)
	await wait(0.16)
	await shot("duel_warn")
	main.ask("hunt_heavy", Vector2(75, 0))
	await wait(0.38)
	await shot("duel_sweep")
	await wait(0.64)
	equip("bow")
	main.me.bag["arrow"] = 8
	main.mod.hunt.shoot(far.position - spot, 1.0, true)
	await wait(0.16)
	await shot("duel_shot")
	var flyer := target("skyrake", Vector2(-108, 12))
	flyer.traits.alt = 1
	await wait(1.2)
	var body: Node3D = main.wild.bodies.get(flyer.id)
	var floor_y: float = main.wild.ground(flyer.position).y
	check("rendered flyer clears ground by the aimed height", body and flyer.altitude() > 1.0 and absf(body.position.y - floor_y - flyer.altitude()) < .14, flyer.altitude())
	await shot("duel_flight")
	await done()
