class_name Taming extends Module
## Winning an animal's trust, raising one from an egg, orders, training, riding and carrying. T opens the list.
## Host: "owner" is a persistent character ID, "rider" is an active peer ID.

const ORDERS := ["follow", "stay", "guard", "hunt", "track"]
const NEEDS := {"guard": "guard", "hunt": "hunt", "track": "track"}      # orders that have to be taught first
const COST := 3                # points for one lesson; a meal gives one
const NAMES := ["Bramble", "Moss", "Pip", "Juniper", "Flint", "Sorrel", "Hazel", "Tansy", "Burr", "Ember", "Clover", "Reed", "Sage", "Thistle", "Wren", "Otter", "Bracken", "Mallow"]
const WHISTLE := 1300.0

var mine := []                 # this computer: what I have, see stats()
var shown := 0

func begin() -> void:
	main.hud.add_screen("animals", {"title": "Animals", "key": KEY_T, "build": _build, "refresh": _refresh})

func clear() -> void:
	mine = []
	shown = 0

# ------------------------------------------------------------ host
## Called once, after the old island's animals and nests have both loaded.
## The owner can be offline for the entire migration.
func migrate() -> void:
	if not main.characters.migrating: return
	for animal: Actor in main.actors.values():
		if animal.kind == "player": continue
		var m := animal.mind
		var by_id := {}
		for name: String in m.get("trust",{}):
			var id: String = main.characters.owner_id(name)
			by_id[id] = maxf(by_id.get(id,0.),m.trust[name])
		m.trust = by_id
		if not m.get("tame",{}).is_empty():
			m.tame.owner = main.characters.owner_id(m.tame.owner)
			main.animals.ready(animal)
	for nest: Dictionary in main.mod.objects.of("nest"):
		if nest.data.get("owner","") != "":
			nest.data.owner = main.characters.owner_id(nest.data.owner)

func own(a: Actor, who: String) -> void:
	# Older simulation calls pass a unique player name. Normal play uses
	# character IDs, including an egg hatching while its owner is offline.
	var p: Actor = main.animals.players_named(who)
	if p == null and who.length() <= 16:
		var same: Array = main.players().filter(func(player: Actor) -> bool: return player.title == who)
		if same.size() == 1: p = same[0]
	if p: who = p.character_id
	var m := a.mind
	m.tame = {"owner": who, "trust": 0.6, "order": "follow", "learnt": [], "points": 0, "load": {}}
	m.name = NAMES[main.animals.rng.randi() % NAMES.size()]
	m.herd = 0
	m.mother = 0
	m.prey = 0
	m.panic = 0.0
	m.home = a.position
	m.trust[who] = 1.0
	main.animals.ready(a)
	if p: main.mod.craft.learn(p, "taming", 4.0)

## It has had enough of people
func lose(a: Actor) -> void:
	get_off(a)
	for k: String in a.mind.tame.get("load", {}): main.mod.hunt.lay(k, a.position + Vector2.from_angle(randf() * TAU) * 20.0, a.mind.tame.load[k])
	var p: Actor = main.animals.players_named(a.mind.tame.owner)
	if p: main.tell(p.id, "note", a.mind.name + " ran away")
	a.mind.tame = {}
	a.mind.name = ""
	a.mind.trust.clear()
	main.animals.ready(a)

func get_off(a: Actor) -> void:
	var r: Actor = main.actors.get(a.mind.tame.get("rider", 0))
	a.mind.tame.erase("rider")
	if r: r.traits.erase("ride")

## Under a rider: it is where they are
func carried(a: Actor) -> void:
	var r: Actor = main.actors.get(a.mind.tame.rider)
	if r == null or r.dead or a.dead:
		get_off(a)
		return
	a.position = r.position + Vector2(0, -1)
	a.goal = a.position
	a.aim = r.aim
	a.moving = r.moving
	a.running = r.running
	if a.moving: main.animals._trample(a) if Species.of(a.kind).has("tramples") else null

func think(a: Actor, t: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	var animals: Animals = main.animals
	var owner_is: Actor = animals.players_named(m.tame.owner)
	if m.full < -120.0:
		m.tame.trust -= t * 0.002
		if m.tame.trust <= 0.0:
			lose(a)
			return false
	if m.panic > 0.0 and m.do == "flee": return true
	if s.eats == "plants" and m.full < 60.0 and not a.moving: animals.bite(a, t)      # it finds its own grass
	var order: String = m.tame.order
	var middle: Vector2 = owner_is.position if owner_is and order in ["follow", "hunt", "track"] else m.home
	# whatever comes too close
	if "guard" in m.tame.learnt and (order in ["guard", "follow"]) or m.mad > 4.0 or order == "hunt":
		var foe: Actor = main.actors.get(m.prey)
		if foe and (foe.dead or foe.kind == "player" or foe.position.distance_to(middle) > 520.0): foe = null
		if foe == null:
			var best := 420.0
			for b: Actor in animals.near(middle, best):
				if b == a or b.dead or b.kind == "player" or not b.mind.get("tame", {}).is_empty() or b.traits.get("alt", 0) > 0: continue
				var wanted: bool = Species.hunter(b.kind) or Species.of(b.kind).temper in ["scavenge", "thief"]
				if order == "hunt": wanted = Species.of(b.kind).mass <= s.mass * 1.6
				if wanted and b.position.distance_to(middle) < best:
					best = b.position.distance_to(middle)
					foe = b
			if foe and m.prey != foe.id: main.mod.sound.everywhere("growl_" + a.kind, a.position, 1.0, 1.2, a.id)
		if foe:
			m.prey = foe.id
			animals.wake(a)
			if a.position.distance_to(foe.position) - animals.wide(a) - animals.wide(foe) < maxf(6.0, s.reach - 12.0): animals._strike(a, foe)
			else:
				m.do = "chase"
				m.to = foe.position
				m.pace = s.run
			return true
	m.prey = 0
	if order == "track" and owner_is:
		var best: Actor = null
		var far := 3200.0
		for b: Actor in main.actors.values():
			if b.kind == "player" or b.dead or b == a or not b.mind.get("tame", {}).is_empty() or Species.of(b.kind).has("flies"): continue
			if b.position.distance_to(a.position) < far:
				far = b.position.distance_to(a.position)
				best = b
		if best:
			if far < 240.0:
				m.do = "watch"      # there
				a.face(best.position - a.position)
				animals.pose(a, 2)
			elif a.position.distance_to(owner_is.position) > 210.0: m.do = "watch"
			else:
				animals.wake(a)
				m.do = "go"
				m.to = best.position
				m.pace = s.walk * 2.2
			return true
	var d := a.position.distance_to(middle)
	if order == "stay" or order == "guard":
		if d > 130.0:
			m.do = "go"
			m.to = middle
			m.pace = s.walk * 1.6
			return true
		if m["for"] > 0.0: return true
		if order == "stay" and main.dark() > 0.6:
			m.do = "sleep"
			m.sleepy = 20.0
			animals.pose(a, 1)
		else:
			m.do = "watch"
			animals.pose(a, 3 if s.eats == "plants" and rng_less(0.5) else 0)
		m["for"] = 4.0
		return true
	if owner_is == null: return true
	if d > 1000.0 and a.mind.near > 700.0:      # it catches up out of sight
		var p: Vector2 = animals.spot(a.kind, middle, 500.0, 800.0)
		if p != Vector2.INF:
			a.position = p
			a.goal = p
	if d > 95.0 + s.wide:
		animals.wake(a)
		m.do = "go"
		m.to = middle + Vector2.from_angle(a.id * 1.9) * (50.0 + s.wide)
		m["best"] = minf(m.get("best", INF), d)
		m["lost"] = 0.0 if d <= m.best + 1.0 else m.get("lost", 0.0) + t
		if d > m.best + 200.0: m.best = d
		if m.lost > 1.5:      # something is in the way: around it
			m.to = a.position + (middle - a.position).normalized().rotated(1.5 if int(m.lost / 3.0) % 2 == 0 else -1.5) * 150.0
			if m.lost > 7.0:
				m.best = d
				m.lost = 0.0
		m.pace = s.run * 0.95 if d > 230.0 or owner_is.running else maxf(s.walk, Actor.WALK * 1.05 if owner_is.moving else s.walk)
	elif m["for"] <= 0.0:
		m["best"] = INF
		m.do = "idle"
		m["for"] = 3.0
		animals.pose(a, 3 if s.eats == "plants" and rng_less(0.4) else 0)
	return true

func rng_less(x: float) -> bool: return main.animals.rng.randf() < x

func food_of(a: Actor, b: Actor) -> String:
	for k: String in Species.of(b.kind).get("tame", {}).get("food", []) + (["cooked_meat"] if Species.of(b.kind).eats == "meat" else []):
		if a.bag.get(k, 0) > 0: return k
	return ""

func feed(a: Actor, b: Actor) -> void:
	var m := b.mind
	var k := food_of(a, b)
	if k == "": return
	main.give(a, k, -1)
	m.full = minf(300.0, maxf(0.0, m.full) + 110.0)
	b.hp = minf(Species.of(b.kind).hp, b.hp + Species.of(b.kind).hp * 0.04)
	b.face(a.position - b.position)
	main.animals.wake(b)
	m.do = "graze"
	m["for"] = 5.0
	m.mad = 0.0
	m.prey = 0
	main.animals.pose(b, 3)
	main.mod.sound.everywhere("eat", b.position, clampf(Species.of(b.kind).voice, 0.75, 1.25), 0.8, b.id)
	main.mod.craft.learn(a, "taming", 1.0)
	if not m.tame.is_empty():
		m.tame.trust = minf(1.0, m.tame.trust + 0.05)
		m.tame.points = mini(12, m.tame.points + 1)
		return
	var gain: float = (0.17 + 0.12 * main.mod.craft.skill(a, "taming")) * (1.6 if m.age < 1.0 else 1.0)
	m.trust[a.character_id] = m.trust.get(a.character_id, 0.0) + gain
	if m.trust[a.character_id] >= 1.0: own(b, a.character_id)

func save_player(_a: Actor) -> Variant: return null

func stats(a: Actor) -> Variant:
	var list := []
	for b: Actor in main.actors.values():
		if b.kind == "player" or b.dead or b.mind.get("tame", {}).get("owner", "") != a.character_id: continue
		var t: Dictionary = b.mind.tame
		list.append([b.id, b.kind, b.mind.name, snappedf(b.hp / Actor.FULL[b.kind], 0.02), snappedf(t.trust, 0.05), t.order, t.learnt, t.points, t.load, _meal(b), t.get("rider", 0) == a.id])
	return list
func stats_got(d: Variant) -> void: mine = d

func _of(a: Actor, id: Variant, far: float) -> Actor:
	if not id is int: return null
	var b: Actor = main.actors.get(id)
	if b == null or b.dead or b.kind == "player" or b.mind.get("tame", {}).get("owner", "") != a.character_id or b.position.distance_to(a.position) > far: return null
	return b

func weight(load: Dictionary) -> float:
	var n := 0.0
	for k: String in load: n += load[k] * Items.DATA.get(k, {}).get("weight", 0.4)
	return n

func asked(a: Actor, what: String, d: Variant) -> bool:
	if not what.begins_with("taming_"): return false
	var arg: Array = d if d is Array else [d]
	if arg.is_empty(): return true
	if what == "taming_warm":
		if not arg[0] is String or not arg[0].begins_with("egg_") or a.bag.get(arg[0], 0) <= 0 or not Species.ALL.has(arg[0].trim_prefix("egg_")): return true
		var at := a.position + a.ahead() * 24.0
		if not main.fires.values().any(func(f: Thing) -> bool: return f.fuel > 0.0 and f.position.distance_to(at) < 125.0):
			main.tell(a.id, "note", "No fire near")
			return true
		main.give(a, arg[0], -1)
		main.mod.objects.add("nest", at, {"kind": arg[0].trim_prefix("egg_"), "eggs": 1, "left": 150.0, "owner": a.character_id})
		main.tell_stats(a)
		return true
	var b := _of(a, arg[0], WHISTLE if what == "taming_order" else 180.0)
	if b == null: return true
	var t: Dictionary = b.mind.tame
	var can: Array = Species.of(b.kind).get("tame", {}).get("can", [])
	match what:
		"taming_order":
			if arg.size() < 2 or not arg[1] is String or not ORDERS.has(arg[1]) or (NEEDS.has(arg[1]) and not NEEDS[arg[1]] in t.learnt): return true
			t.order = arg[1]
			b.mind.home = b.position
			b.mind.prey = 0
			b.mind["for"] = 0.0
			main.animals.wake(b)
			main.mod.sound.everywhere("call_" + b.kind, b.position, 1.0, 0.6, b.id)
		"taming_name":
			if arg.size() > 1 and arg[1] is String and arg[1].strip_edges() != "":
				b.mind.name = arg[1].strip_edges().left(14)
				main.animals.ready(b)
		"taming_train":
			if arg.size() > 1 and arg[1] is String and arg[1] in can and not arg[1] in t.learnt and t.points >= COST and b.mind.age >= 1.0:
				t.points -= COST
				t.learnt.append(arg[1])
				main.mod.craft.learn(a, "taming", 3.0)
		"taming_ride": ride(a, b)
		"taming_free": lose(b)
		"taming_load":      # n above 0: from the bag onto the animal
			if arg.size() < 3 or not arg[1] is String or not arg[2] is int or not "carry" in t.learnt or not Items.NAMES.has(arg[1]): return true
			var n: int = clampi(arg[2], -t.load.get(arg[1], 0), a.bag.get(arg[1], 0))
			var one: float = Items.DATA.get(arg[1], {}).get("weight", 0.4)
			if n > 0: n = mini(n, floori((Species.of(b.kind).tame.get("load", 20.0) - weight(t.load)) / maxf(0.01, one)))
			if n == 0: return true
			main.give(a, arg[1], -n)
			t.load[arg[1]] = t.load.get(arg[1], 0) + n
			if t.load[arg[1]] <= 0: t.load.erase(arg[1])
	main.tell_stats(a)
	return true

func ride(a: Actor, b: Actor) -> void:
	if a.traits.has("ride"):
		var on: Actor = main.actors.get(a.traits.ride)
		if on: get_off(on)
		a.traits.erase("ride")
		return
	if not "ride" in b.mind.tame.learnt or b.mind.tame.has("rider") or b.mind.age < Species.GROWN * 0.8: return
	b.mind.tame["rider"] = a.id
	main.animals.wake(b)
	a.traits["ride"] = b.id
	main.tell(a.id, "put", b.position)

func died(a: Actor) -> void:
	if a.kind == "player":
		if a.traits.has("ride") and main.actors.has(a.traits.ride): get_off(main.actors[a.traits.ride])
		return
	if a.mind.get("tame", {}).is_empty(): return
	var p: Actor = main.animals.players_named(a.mind.tame.owner)
	if p: main.tell(p.id, "note", a.mind.name + " died")
	get_off(a)
	for k: String in a.mind.tame.load: main.mod.hunt.lay(k, a.position + Vector2.from_angle(randf() * TAU) * 22.0, a.mind.tame.load[k])
	a.mind.tame.load = {}

func ate(_a: Actor, _what: String) -> void: pass

# ------------------------------------------------------------ everybody
func knows(id: int, what: String) -> bool:
	for k: Array in mine:
		if k[0] == id: return what in k[6]
	return false

## Host and guest have to agree on this, so both use the figure that stats() sends
func _fed(b: Actor) -> bool:
	if main.hosting: return _meal(b) > 0.8
	return mine.any(func(k: Array) -> bool: return k[0] == b.id and k[9] > 0.8)

static func _meal(b: Actor) -> float: return snappedf(clampf(b.mind.get("full", 0.0) / 200.0 + 0.5, 0.0, 1.0), 0.05)

func reach(a: Actor) -> Dictionary:
	if a.traits.has("ride"): return {"do": "tame_off", "say": "Get off", "near": 34.0}
	var best := {}
	var near := 100.0
	var still: bool = main.mod.hunt.crouch_of(a)
	for b: Actor in main.actors.values():
		if b.kind == "player" or b.dead or not Species.of(b.kind).has("tame"): continue
		var d: float = b.position.distance_to(a.position) - Species.of(b.kind).wide * b.traits.get("size", 1.0) * 0.8
		if d >= near: continue
		var food := food_of(a, b)
		var owner_is: String = b.traits.get("tame", "")
		if owner_is != "" and owner_is == a.character_id:
			if d > 34.0: continue
			var rides: bool = "ride" in b.mind.tame.learnt if main.hosting else knows(b.id, "ride")
			if food != "" and not (rides and _fed(b)): best = {"do": "tame_feed", "id": b.id, "say": "Feed " + b.traits.get("name", ""), "near": clampf(d, 1.0, 44.0)}
			elif rides: best = {"do": "tame_ride", "id": b.id, "say": "Ride " + b.traits.get("name", ""), "near": clampf(d, 1.0, 44.0)}
			else: continue
		elif owner_is == "" and food != "" and (not Species.of(b.kind).tame.get("egg", false) or b.traits.get("size", 1.0) < 0.6) and (still or d < 40.0): best = {"do": "tame_feed", "id": b.id, "say": "Offer " + Items.NAMES[food].to_lower(), "near": 47.0}
		else: continue
		near = d
	return best

func use(a: Actor, r: Dictionary) -> bool:
	if not r.do.begins_with("tame_"): return false
	if r.do == "tame_off":
		ride(a, null)
		return true
	var b: Actor = main.actors.get(r.id)
	if b == null: return true
	if r.do == "tame_feed": feed(a, b)
	else: ride(a, b)
	return true

func speed(a: Actor) -> float:
	var b: Actor = main.actors.get(a.traits.get("ride", 0))
	return 1.0 if b == null else Species.of(b.kind).run / 77.0 * (1.0 - 0.5 * b.traits.get("limp", 0.0))

func step(_dt: float) -> void:
	for a: Actor in main.players():
		var b: Actor = main.actors.get(a.traits.get("ride", 0))
		if b == null:
			if a.has_meta("riding"):
				a.remove_meta("riding")
				for n: Node2D in [a.art, a.held, a.over]: n.position.y = 0.0
				a.shadow.visible = true
			continue
		a.set_meta("riding", true)
		var up: float = Species.of(b.kind).pic[0] * 4.4 * b.traits.get("size", 1.0)
		for n: Node2D in [a.art, a.held, a.over]: n.position.y = -up
		a.shadow.visible = false
		b.position = a.position + Vector2(0, -1)      # so it never lags behind
		b.goal = b.position
		b.turn = a.turn
		b.moving = a.moving

# ------------------------------------------------------------ the list
func _build() -> Control:
	var c := UI.column([], 10)
	c.custom_minimum_size.x = 520
	shown = 0
	return UI.scroll(c, 420.0)

func _refresh(s: Control) -> void:
	var c: VBoxContainer = s.find_child("*VBox*", false, false) if s.get_child_count() else null
	if c == null:
		for k in s.get_children():
			if k is VBoxContainer: c = k
	if c == null: return
	var eggs: Array = main.me.bag.keys().filter(func(k: String) -> bool: return k.begins_with("egg_"))
	var state := hash([mine, eggs, main.me.bag if mine.any(func(m: Array) -> bool: return "carry" in m[6]) else 0])
	var at := c.get_viewport().gui_get_focus_owner()
	if state == shown or at is LineEdit or at is OptionButton and at.get_popup().visible: return
	shown = state
	for k in c.get_children(): k.queue_free()
	c.add_child(UI.row([UI.button("Field guide", func() -> void: main.hud.toggle_screen("guide"), "quiet", "journal"), UI.key("G")]))
	if mine.is_empty() and eggs.is_empty(): c.add_child(UI.text("No animals yet", "body", UI.QUIET))
	for m: Array in mine: c.add_child(_card(m))
	for k: String in eggs: c.add_child(UI.card(UI.field(Items.NAMES[k], UI.button("Warm by fire", func() -> void: main.ask("taming_warm", [k])))))

func _card(m: Array) -> Control:
	var id: int = m[0]
	var can: Array = Species.of(m[1]).get("tame", {}).get("can", [])
	var orders := ORDERS.filter(func(o: String) -> bool: return not NEEDS.has(o) or NEEDS[o] in m[6])
	var name_box := UI.entry(m[2])
	name_box.custom_minimum_size.x = 150
	name_box.text_submitted.connect(func(t: String) -> void:
		name_box.release_focus()
		main.ask("taming_name", [id, t]))
	var top := UI.row([name_box, UI.text(Species.of(m[1]).name, "small", UI.QUIET), UI.choice(orders.map(func(o: String) -> String: return o.capitalize()), maxi(0, orders.find(m[5])), func(i: int) -> void: main.ask("taming_order", [id, orders[i]]))])
	var bars := UI.grid([], 6)
	for b: Array in [["Health", m[3], UI.GOOD], ["Trust", m[4], UI.WARN], ["Food", m[9], UI.FIRE]]:
		bars.add_child(UI.text(b[0], "small", UI.QUIET))
		var bar := UI.bar(b[1], 1.0, b[2])
		bar.custom_minimum_size.x = 90
		bars.add_child(bar)
	var acts := UI.row([])
	for k: String in can:
		if k in m[6]: continue
		var b := UI.button("Teach " + k, func() -> void: main.ask("taming_train", [id, k]), "quiet")
		b.disabled = m[7] < COST
		b.tooltip_text = "%d of %d meals" % [mini(m[7], COST), COST]
		acts.add_child(b)
	if "ride" in m[6]: acts.add_child(UI.button("Get off" if m[10] else "Ride", func() -> void: main.ask("taming_ride", [id]), "main"))
	acts.add_child(UI.button("Set free", func() -> void: main.ask("taming_free", [id]), "danger"))
	var rows := [top, bars, acts]
	if "carry" in m[6]:
		var most: float = Species.of(m[1]).tame.get("load", 20.0)
		var on := UI.grid([], 9)
		for k: String in m[8]: on.add_child(UI.slot(k, m[8][k], func() -> void: main.ask("taming_load", [id, k, -m[8][k]])))
		var bag := UI.grid([], 9)
		for k: String in main.me.bag: bag.add_child(UI.slot(k, main.me.bag[k], func() -> void: main.ask("taming_load", [id, k, main.me.bag.get(k, 0)])))
		rows.append(UI.field("Load", UI.text("%.0f / %.0f kg" % [weight(m[8]), most])))
		if on.get_child_count(): rows.append(on)
		rows.append(UI.text("Bag", "small", UI.QUIET))
		rows.append(bag)
	return UI.card(UI.column(rows))
