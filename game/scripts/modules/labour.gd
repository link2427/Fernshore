extends Module
## A stroke starts on the host. Everyone sees the approach and wind-up. Only the
## host can confirm contact, and only with the thing the player started using.

const HandPose := preload("res://scripts/hand_pose.gd")
const TIME := {"pickup": 0.56, "pluck": 0.52, "reach": 0.55, "chop": 0.77, "mine": 0.68,
	"work": 0.58, "use": 0.44, "drink": 0.86, "eat": 0.63, "strike": 0.47, "cast": 0.69, "dig": 0.72}
## Strokes for each piece that comes off, the last one frees it
const STROKES := {"chop": 2, "mine": 3, "reach": 2, "pluck": 3, "pickup": 3, "dig": 2}
## Seconds for one of those strokes. Hard work is slow work
const BEAT := {"chop": 1.15, "mine": 1.0, "reach": 0.8, "pluck": 0.75, "pickup": 0.75, "dig": 1.1, "work": 0.9}
const GROUND := ["pile", "laid"]
const HEAVY := ["chop", "mine", "dig", "strike", "cast"]
var repeat := {}      # local, locked to the first target until the button goes up
var retry := 0.0

func clear() -> void:
	repeat = {}
	retry = 0.0

func gather(a: Actor, id: int) -> Dictionary:
	var t: Dictionary = main.island.things.get(id, {})
	if t.is_empty() or t.left <= 0: return {}
	var d := a.position.distance_to(t.pos)
	if d >= 46.0: return {}
	var say: String = Items.THINGS[t.kind].say
	if t.kind == "tree" and a.hold == "axe": say = "Chop"
	return {"do": "gather", "id": id, "near": d, "say": say}

## How far the pointer is from a thing that stands so high, in units. Judged on the screen, as that is where one points
func _off(p: Vector2, at: Vector2, tall: float, up := 0.0) -> float:
	if main.wild == null or not main.wild.visible: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, at, at + Vector2.UP * tall))
	var mouse: Vector2 = main.view.cursor()
	var foot: Vector2 = main.wild.project(at, up)
	var head: Vector2 = main.wild.project(at, up + tall / Art.M)
	return mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse, foot, head)) * Art.M / main.wild.scale_at(at, up)

func _water_at(p: Vector2) -> bool: return main.island.ground(p) in [Island.RIVER, Island.POND, Island.SHALLOW, Island.DEEP] or main.island.can_drink(p)

func _wild_animal(b: Actor) -> bool: return not b.person() and not b.dead and b.traits.get("tame", "") == ""

## What the pointer is on, of all there is to do from here. Leave a creature to Hunt, even when it stands in front of something
func _pointed(a: Actor) -> Dictionary:
	if main.mod.hunt.aiming() or main.mod.build.placing != "" or main.mod.rivers.mode != "": return {}
	var ranged: Dictionary = main.mod.hunt.ranged(a.hold)
	var archer: bool = not ranged.is_empty() and a.bag.get(ranged.ammo, 0) > 0
	var fight: bool = main.hud.game.combat
	var p: Vector2 = main.pointer()
	var best := {}
	var score := 0.7 if archer else 1.0      # below one is on it
	for o: Dictionary in main.mod.objects.near(a.position, 90.0):
		var loose: bool = o.kind in GROUND
		if loose and (archer or fight): continue
		var d: float
		if o.kind == "big_log": d = _off(p, Coop.on_log(p + Vector2.DOWN * 4.0, o), 6.0) / 15.0
		elif loose: d = _off(p, o.pos, 5.0) / 15.0
		else: d = _off(p, o.pos, 30.0, Build.STOREY * o.data.get("level", 0)) / clampf(Objects.KINDS.get(o.kind, {}).get("reach", 46.0) - 25.0, 19.0, 46.0)
		if d >= score: continue
		var r: Dictionary = main.mod.objects.offer(a, o)
		if not r.is_empty():
			score = d
			best = r
	if not archer and not fight:
		for id: int in main.island.near(a.position, 46.0):
			var t: Dictionary = main.island.things[id]
			if t.left <= 0: continue
			var h := 46.0 if t.kind == "tree" else 18.0 if t.kind in ["rock", "bush", "reed", "bamboo"] else 7.0
			var d := _off(p, t.pos, h) / 15.0
			if d >= score: continue
			var r := gather(a, id)
			if not r.is_empty():
				score = d
				best = r
	for r: Dictionary in main.all_reach(a):
		var d := 2.0
		match r.do:
			"object", "gather": continue
			"butcher", "tame_feed", "tame_ride", "farm_milk", "coop_help":
				var b: Actor = main.actors.get(r.id)
				if b == null or (archer or fight) and r.do != "coop_help": continue
				var wide: float = 0.0 if b.person() else Species.of(b.kind).wide * b.traits.get("size", 1.0)
				d = _off(p, b.position, 12.0) / 24.0 if b.person() else minf(b.animal_distance(p), _off(p, b.position, 6.0)) / maxf(18.0, wide * 0.8)
			"drink", "food_fill", "food_line", "food_spear", "mud":
				if fight: continue
				if a.traits.has("line"): d = 0.0      # any click pulls the line in
				elif _water_at(p) and a.position.distance_to(p) < 190.0: d = 0.94 + 0.001 * r.get("near", 40.0)
			"river_use": d = _off(p, RiverFlow.center(r.cell), 8.0) / 34.0
			"way": d = _off(p, r.pos, 24.0) / 40.0
			"relight": d = _off(p, a.position, 46.0) / 16.0
			"boats_leave", "boats_helm": if not fight and not _water_at(p) and a.position.distance_to(p) < 220.0: d = 0.96
			_: if r.has("pos"): d = _off(p, r.pos, 8.0) / 26.0
		if d < score:
			score = d
			best = r
	if best.is_empty(): return {}
	for b: Actor in main.actors.values():
		if not _wild_animal(b) or best.do.begins_with("tame_") and is_same(b.id, best.get("id")): continue
		if b.position.distance_squared_to(a.position) > 500.0 * 500.0: continue
		if b.animal_distance(p) < maxf(12.0, Species.of(b.kind).wide * b.traits.get("size", 1.0) * 0.65): return {}
	best = best.duplicate()
	best.pointed = true
	return best

## With nothing under the pointer a click does the nearest thing, unless it is meant as a blow
func _nearest(a: Actor) -> Dictionary:
	var hunt: Module = main.mod.hunt
	if hunt.aiming() or main.mod.build.placing != "" or main.mod.rivers.mode != "" or a.swing > 0.0: return {}
	var ranged: Dictionary = hunt.ranged(a.hold)
	if not ranged.is_empty() and a.bag.get(ranged.ammo, 0) > 0: return {}
	if main.hud.game.combat or main.hud.game.threat > 0.0: return {}
	var r: Dictionary = main.in_reach(a)
	if r.is_empty(): return {}
	var p: Vector2 = main.pointer()
	for b: Actor in main.actors.values():
		if not _wild_animal(b) or is_same(b.id, r.get("id")): continue      # the id of a cave mouth is a word
		var gap := b.position - a.position
		var wide: float = Species.of(b.kind).wide * b.traits.get("size", 1.0)
		if gap.length() < 110.0 + wide and absf(gap.angle_to(p - a.position)) < 1.2 or gap.length() < 900.0 and b.animal_distance(p) < maxf(12.0, wide * 0.65): return {}
	return r

## What a click does now. The prompt says the same
func focus(a: Actor) -> Dictionary:
	if not a.hand_action.is_empty() or main.hud.typing() or main.hud.open != "": return {}
	var r := _pointed(a)
	return _nearest(a) if r.is_empty() else r

func mouse(e: InputEventMouseButton, _aim: Vector2) -> bool:
	if e.button_index != MOUSE_BUTTON_LEFT or not e.pressed or main.down(KEY_F): return false
	if main.me.dead: return false
	var r := focus(main.me)
	if r.is_empty(): return false
	_request(r)
	return true

func _request(r: Dictionary) -> void:
	var targeted: bool = r.do in ["gather", "object"]
	var again: bool = r.do in ["gather", "coop_help"]
	if r.do == "object":
		var o: Dictionary = main.mod.objects.all[r.id]
		again = o.kind in ["big_log", "meteorite", "rubble"] or o.data.get("done", true) == false or r.say.begins_with("Repair")
	repeat = {"r": r, "tool": main.me.hold} if again else {}
	retry = 0.30
	main.ask("use", [r.do, r.id] if targeted else [r.do, r.get("id"), r.get("cell"), r.get("how")])

func _repeat(dt: float) -> void:
	if repeat.is_empty(): return
	var a: Actor = main.me
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or a.dead or main.hud.typing() or main.hud.open != "" or a.hold != repeat.tool or a.doing == "dodge":
		repeat = {}
		return
	retry -= dt
	if retry > 0.0 or not a.hand_action.is_empty() or a.busy > 0.0: return
	var old: Dictionary = repeat.r
	var r := _check(a, old)
	if _same(old, r): _request(r)
	else: repeat = {}

# ------------------------------------------------------------ choosing a motion (host)
func _free(a: Actor) -> bool:
	return a.hand_action.is_empty() and a.busy <= 0.0 and not a.dead and main.can_act(a) and a.doing not in ["dodge", "climb"] and not a.traits.has("drawing")

func begin_use(a: Actor, data: Variant) -> void:
	if not _free(a): return
	var r: Dictionary
	if data == null: r = main.in_reach(a)
	elif data is Array and data.size() == 2 and data[0] is String and data[1] is int:
		if data[0] == "gather":
			# The host may never have visited the friend's chunk. Load only
			# the cells around that player, independently of the supplied ID.
			if data[1] in main.island.near(a.position, 46.0): r = gather(a, data[1])
		elif data[0] == "object":
			var o: Dictionary = main.mod.objects.all.get(data[1], {})
			if not o.is_empty(): r = main.mod.objects.offer(a, o)
	elif data is Array and data.size() == 4:
		for candidate: Dictionary in main.all_reach(a):
			if data == [candidate.do, candidate.get("id"), candidate.get("cell"), candidate.get("how")]:
				r = candidate
				break
	if r.is_empty(): return
	var action := "use"
	var target := a.position + a.ahead() * 18.0
	var step_to := 0.0
	var item := ""
	match r.do:
		"gather":
			var t: Dictionary = main.island.things[r.id]
			target = t.pos
			action = _harvest(a, t.kind)
			var radius: float = t.get("solid", Items.THINGS[t.kind].get("solid", 0.0))
			step_to = maxf(radius + 9.0, _span(a, target, action))
		"object":
			var o: Dictionary = main.mod.objects.all[r.id]
			target = o.pos
			if o.kind in GROUND:
				action = "pickup"
				step_to = _span(a, target, action)
			elif o.kind == "big_log":
				target = Coop.log_point(a, o)
				action = "mine" if a.held_kind() in ["axe", "pick"] else "work"
				step_to = maxf(23.0, _span(a, target, action))
			elif o.kind in ["meteorite", "rubble"]: action = "mine"
			elif not o.data.get("done", true) or r.say.begins_with("Repair"):
				action = "mine" if a.held_kind() == "hammer" else "work"
			elif o.kind in ["plot", "nest", "castaway_grave"]: action = "work"
		"butcher", "coop_help", "farm_milk", "tame_feed", "tame_ride":
			var b: Actor = main.actors[r.id]
			target = b.position
			action = "work" if r.do in ["butcher", "coop_help"] else "reach"
			if r.do == "tame_feed": item = main.mod.taming.food_of(a, b)
		"food_cook":
			target = r.pos
			action = "work"
		"drink", "food_fill", "food_line", "food_spear":
			target = _water(a)
			action = {"drink": "drink", "food_fill": "pickup", "food_line": "cast", "food_spear": "strike"}[r.do]
			if r.do == "food_fill": item = "waterskin"
		"river_use":
			target = RiverFlow.center(r.cell)
			action = "pickup" if r.say == "Take fish" else "use"
		"farm_dig": action = "dig"
		"track":
			target = r.pos
			action = "pickup"
		"mud": action = "pickup"
		"way": target = r.pos
		"climb":
			if r.has("up"): target = a.position + Vector2.UP * (16.0 if r.up else -16.0)
			if r.how == "tie": action = "work"
	_start(a, r, action, target, step_to, item)

func _harvest(a: Actor, kind: String) -> String:
	match kind:
		"tree", "bamboo": return "chop" if a.held_kind() == "axe" else "reach"
		"bush", "reed", "giantcap": return "pluck"
		"resin", "honey": return "reach"
		"rock", "crystal", "stalagmite", "obsidian", "icespike": return "mine"
		"clay": return "dig" if a.held_kind() in ["shovel", "hoe"] else "pickup"
	if Caves.ORES.has(kind) and (World3.in_cave(a.position) or a.held_kind() == "pick"): return "mine"
	return "pickup"

func _span(a: Actor, target: Vector2, action: String) -> float:
	var d := (target - a.position).normalized()
	var metres := 1.10 if action in HEAVY else 0.93 if action == "reach" else 0.68 if action == "pluck" else 0.55
	if a.spatial(): return metres * Art.M
	return metres * Art.M / maxf(1.0, Vector2(d.x, d.y / sin(Actor.TILT)).length())

func _water(a: Actor) -> Vector2:
	if a.traits.has("line"): return a.traits.line
	for radius: float in [15.0, 26.0, 46.0]:
		for n in 12:
			var angle := ceilf(n * 0.5) * (1 if n % 2 else -1) * TAU / 12.0
			var p := a.position + a.ahead().rotated(angle) * radius
			if main.island.ground(p) in [Island.RIVER, Island.POND, Island.SHALLOW, Island.DEEP]: return p
	return a.position + a.ahead() * 15.0

func eat(a: Actor, what: String) -> void:
	if _free(a): _start(a, {"do": "eat"}, "eat", a.position, 0.0, what)

func _strokes(a: Actor, r: Dictionary, action: String) -> int:
	var hunt: Module = main.mod.hunt
	match r.do:
		"gather": return STROKES.get(action, 1)
		"butcher":
			var n := 4 if hunt.blade(a) else 6
			if main.mod.craft.skill(a, "butchering") > 0.5: n -= 1
			return n
	return 1

func _start(a: Actor, r: Dictionary, action: String, target: Vector2, stand_off := 0.0, item := "") -> void:
	var gap := a.position.distance_to(target)
	var approach := maxf(0.0, gap - stand_off - 2.0) if stand_off > 0.0 and main.can_move(a) and not a.traits.has("boat") and not a.traits.has("ride") else 0.0
	var strokes := _strokes(a, r, action)
	var work: float = TIME[action] * HandPose.CONTACT      # up to the contact, and the follow-through after it
	var after: float = TIME[action] - work
	if strokes > 1:
		work = BEAT.get(action, 0.9) * strokes
		after *= 1.5
	var duration := work + after
	var h := {"verb": r.do, "id": r.get("id", 0), "action": action, "target": target, "tool": a.hold,
		"duration": duration, "work": work, "phase": 0.0, "age": -approach / 78.0, "distance": approach, "from": a.position, "stand_off": stand_off,
		"item": item, "offering": item != "", "reeling": a.traits.has("line"), "touched": false, "strokes": strokes}
	a.busy = duration - h.age
	main.tell_all("hands_start", [a.id, h])
	# The original request stays on the host. Clients can't specify an effect,
	# timing, loot or destination, even when they clicked a specific resource.
	a.hand_action.request = r

# ------------------------------------------------------------ moving and touching
func step_in(way: Vector2, dt: float) -> bool:
	var a: Actor = main.me
	var h := a.hand_action
	if h.is_empty() or h.touched or h.verb in ["hit", "eat"] or way.length() > 0.1 or not main.can_move(a): return false
	a.speed = Vector2.ZERO
	a.running = false
	a.moving = h.distance > 0.0 and h.age < 0.0
	if h.distance > 0.0 and h.age < 0.3:      # the step towards it, not a way to walk there
		var u := smoothstep(0.0, 1.0, 1.0 + h.age * 78.0 / h.distance)
		var dest: Vector2 = h.from + (h.from as Vector2).direction_to(h.target) * h.distance * u
		var forward := a.position.direction_to(h.target)
		var advance := clampf((dest - a.position).dot(forward), 0.0, 120.0 * minf(dt, 0.05))
		if advance > 0.01: main.move_by(forward * advance)
	return true

func step(dt: float) -> void:
	if not main.me: return
	for a: Actor in main.players():
		var h := a.hand_action
		if h.is_empty(): continue
		if main.hosting and (a.dead or a.doing == "dodge" or (not h.touched and (a.hold != h.tool or not main.can_act(a) or a.doing == "climb"))):
			_cancel(a)
			continue
		h.age += dt
		var was: float = h.phase
		var work: float = h.get("work", h.duration * HandPose.CONTACT)
		h.phase = clampf(h.age / work * HandPose.CONTACT if h.age < work else lerpf(HandPose.CONTACT, 1.0, (h.age - work) / (h.duration - work)), 0.0, 1.0)
		var many: int = h.get("strokes", 1)
		if many > 1 and not h.touched and floori(was * many / HandPose.CONTACT) < floori(h.phase * many / HandPose.CONTACT) and h.phase < HandPose.CONTACT: _stroke(a, h)
		if h.verb != "eat" and not h.touched: a.face(h.target - a.position)
		if was < 0.34 and h.phase >= 0.34 and h.action in HEAVY and HandPose.shows_tool(h.action, a.held_kind()):
			main.mod.sound.play("swing", a.position, 0.90 if h.action == "chop" else 1.08, 0.55, a.id)
		if not h.touched and h.phase >= HandPose.CONTACT:
			# Hold the exact contact pose for one frame, even at low frame rates.
			h.phase = HandPose.CONTACT
			if main.hosting: _touch(a, h)
			elif h.age > h.duration + 2.0: a.hand_action = {}
		elif h.phase >= 1.0:
			a.hand_action = {}
	_repeat(dt)

## One of the strokes before the piece comes free
func _stroke(a: Actor, h: Dictionary) -> void:
	var at: Vector2 = h.target
	if h.verb == "butcher":
		main.mod.fx.burst("drops", at.lerp(a.position, 0.35), (a.position - at).normalized(), 0.35)
		main.mod.sound.play("cut", at, 0.85, 0.45)
	elif h.action == "chop": main.mod.sound.play("chop", at, 1.0, 0.7)
	elif h.action == "mine":
		main.mod.fx.burst("stones", at + Vector2(0, -7), Vector2.UP, 0.4)
		main.mod.sound.play("stone_hit", at, 1.0, 0.6)
	else: main.mod.sound.play("leaves", at, 1.1, 0.45)

func _same(before: Dictionary, now: Dictionary) -> bool:
	for k: String in ["do", "id", "cell", "who", "how", "pos"]:
		if before.get(k) != now.get(k): return false
	# The far side of a cliff follows from where one faces, and turning to it rounds that a little.
	if before.has("to") != now.has("to") or before.has("to") and before.to.distance_to(now.to) > 24.0: return false
	if before.get("do") == "object" and before.get("say") != now.get("say"):
		var o: Dictionary = main.mod.objects.all.get(before.id, {})
		if o.is_empty(): return false
		if o.data.get("done", true) and not (before.say.begins_with("Repair") and now.say.begins_with("Repair")): return false
	return before.get("e", {}).get("id") == now.get("e", {}).get("id")

func _check(a: Actor, r: Dictionary) -> Dictionary:
	match r.do:
		"gather": return gather(a, r.id)
		"object":
			var o: Dictionary = main.mod.objects.all.get(r.id, {})
			return {} if o.is_empty() else main.mod.objects.offer(a, o)
	for now: Dictionary in main.all_reach(a):
		if _same(r, now): return now
	return {}

func _touch(a: Actor, h: Dictionary) -> void:
	if h.stand_off > 0.0 and a.position.distance_to(h.target) > h.stand_off + 8.0:
		# A wall, current, shove or retreat interrupted the short step.
		_cancel(a)
		return
	match h.verb:
		"eat":
			if a.bag.get(h.item, 0) <= 0 or not a.body.can_eat(Items.FOOD[h.item][3]):
				_cancel(a)
				return
			main.finish_eat(a, h.item)
		_:
			var r := _check(a, h.request)
			if not _same(h.request, r):
				_cancel(a)
				return
			h.taking = true
			main.finish_use(a, r)
			h.taking = false
	main.tell_all("hands_touch", [a.id, h.item])

func _cancel(a: Actor) -> void:
	a.busy = 0.0
	main.tell_all("hands_cancel", a.id)

func told(what: String, d: Variant) -> bool:
	match what:
		"hands_start":
			var a: Actor = main.actors.get(d[0])
			if a:
				a.hand_action = d[1]
				if a.hand_action.verb != "eat": a.face(a.hand_action.target - a.position)
				if a.hand_action.verb in ["tame_feed", "farm_milk"]: Figure.AnimalMotion.react(main, a)
		"hands_touch":
			var a: Actor = main.actors.get(d[0])
			if not a or a.hand_action.is_empty(): return true
			var h := a.hand_action
			h.touched = true
			h.item = d[1]
			h.phase = HandPose.CONTACT
			var work: float = h.get("work", h.duration * HandPose.CONTACT)
			h.age = clampf(h.age, work, work + 0.04)
			if h.action in ["chop", "mine"]: Figure.AnimalMotion.react(main, a)
			if h.verb in ["drink", "food_fill", "food_spear"]:
				main.mod.contact.scoop(h.target)
				main.mod.fx.burst("splash", h.target, Vector2.UP, 0.35)
			elif h.action == "pickup" and h.verb == "object": main.mod.sound.play("thump", h.target, 1.4, 0.35)
		"hands_cancel":
			var a: Actor = main.actors.get(d)
			if a:
				a.hand_action = {}
				a.last_pose = ""
				if a == main.me: repeat = {}
		_: return false
	return true
