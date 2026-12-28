class_name Craft extends Module
## Skills, materials, carrying weight, tool wear, clothes, and what is in somebody's bag.
## The bag itself is a.bag (item: how many). Everything else a player has is kept here, see fresh().

const CARRY := 26.0            # kilos an ordinary body carries without trouble
const ROOM := 60.0             # litres in the arms and pockets
const FAR := 95.0              # how near a chest or workplace has to be

var who := {}                  # host: player number -> facts
var mine := fresh()            # this computer's own player
var dirty := {}                # host: who has to be told
var had := {}                  # host: what the bags held a moment ago
var opened := 0                # the object whose screen is open here
var bag_screen := BagScreen.new()
var craft_screen := CraftScreen.new()

func _ready() -> void:
	Catalogue.fill()
	bag_screen.craft = self
	craft_screen.craft = self
	Objects.KINDS["pile"] = {"node": _pile_node, "reach": 44.0,
		"say": func(_a: Actor, _o: Dictionary) -> String: return "Pick up",
		"use": func(a: Actor, o: Dictionary) -> void: _pick_up(a, o)}

## skills, everything ever handled, wear and make of tools, worn clothes, dishes found, how old the food is
static func fresh() -> Dictionary: return {"skills": {}, "seen": {}, "facts": {}, "worn": {}, "book": {}, "age": {}}

func of(a: Actor) -> Dictionary:
	if not main.hosting: return mine if a == main.me else fresh()
	return who.get_or_add(a.id, fresh())

func begin() -> void:
	main.hud.add_screen("bag", {"title": "Bag", "key": KEY_I, "build": bag_screen.build, "refresh": bag_screen.refresh})
	main.hud.add_screen("craft", {"title": "Craft", "key": KEY_C, "build": craft_screen.build, "refresh": craft_screen.refresh})
	if main.hosting: dirty[1] = true

func clear() -> void:
	who.clear()
	dirty.clear()
	had.clear()
	mine = fresh()
	opened = 0

# ------------------------------------------------------------ skills
## Host: a player practised something. what: "chopping", "knapping", "hunting", "cooking", "healing", "building", "tracking", "farming", "climbing"...
func learn(a: Actor, what: String, much := 1.0) -> void:
	if not main.hosting: return
	var s: Dictionary = of(a).skills
	var was: float = s.get(what, 0.0)
	s[what] = minf(1.0, was + 0.008 * much * (1.0 - was * 0.85))
	if int(s[what] * 10.0) > int(was * 10.0): main.tell(a.id, "note", "%s %d" % [Catalogue.SKILLS.get(what, what.capitalize()), int(s[what] * 10.0) * 10])
	dirty[a.id] = true

func skill(a: Actor, what: String) -> float: return of(a).skills.get(what, 0.0)      # 0 to 1. Works on the host, and on this computer for main.me

func skill_for(what: String) -> String:
	return Catalogue.SKILL_OF.get(what, Catalogue.SKILL_OF.get(Items.RULES.get(what, {}).get("group", ""), "knapping"))

## Has this player handled something of every kind that it takes, and learned enough?
func knows(a: Actor, what: String, need: Dictionary = Items.RECIPES.get(what, {}), rule: Dictionary = Items.RULES.get(what, {})) -> bool:
	var seen: Dictionary = of(a).seen
	for k: String in need.keys() + rule.get("keep", []):
		if k.begins_with("#"):
			if not Items.with_tag(k.substr(1)).any(func(i: String) -> bool: return seen.has(i)): return false
		elif not seen.has(k): return false
	return not rule.has("skill") or skill(a, rule.skill[0]) >= rule.skill[1]

func age(a: Actor) -> String:
	for g: Array in Catalogue.AGES:
		if g[1].is_empty() or g[1].any(func(i: String) -> bool: return of(a).seen.has(i)): return g[0]
	return ""

# ------------------------------------------------------------ weight
func load_of(a: Actor) -> float: return weigh(a.bag)
static func weigh(bag: Dictionary) -> float:
	var n := 0.0
	for k: String in bag: n += Items.weight(k) * bag[k]
	return n
static func fill_of(bag: Dictionary) -> float:
	var n := 0.0
	for k: String in bag: n += Items.bulk(k) * bag[k]
	return n

func can_carry(a: Actor) -> Vector2:      # kilos, litres
	var v := Vector2(CARRY * a.body.strength(), ROOM)
	var back: Array = Items.DATA.get(of(a).worn.get("back", ""), {}).get("carry", [0.0, 0.0])
	v += Vector2(back[0], back[1])
	if a.bag.has("basket"): v.y += 22.0
	if not main.mod.build.sledge_of(a).is_empty(): v += Vector2(12.0, 30.0)
	return v

## 1 is as much as they can carry with ease
func burden(a: Actor) -> float:
	var most := can_carry(a)
	return maxf(weigh(a.bag) / most.x, fill_of(a.bag) / most.y)

func speed(a: Actor) -> float: return clampf(1.0 - maxf(0.0, burden(a) - 0.75) * 0.65, 0.25, 1.0)
func stamina(a: Actor) -> float: return clampf(1.15 - burden(a) * 0.3, 0.4, 1.0)

# ------------------------------------------------------------ tools
## What is special about the tool in use: {"of": materials, "dmg", "last", "kg", "wear" 0 to 1}
func facts(a: Actor, item: String) -> Dictionary: return of(a).facts.get(item, {})

func strength(a: Actor) -> float:
	var f := facts(a, a.hold)
	if a.hold == "" or f.is_empty(): return 1.0
	return f.get("dmg", 1.0) * (1.0 - 0.35 * f.get("wear", 0.0)) * (1.0 + 0.2 * skill(a, "chopping"))

## Host: the tool was used. Others may call it too, for a shot of a bow
func worn_by_use(a: Actor, item := "", much := 1.0) -> void:
	if item == "": item = a.hold
	var uses: float = Items.DATA.get(item, {}).get("uses", 0)
	if uses <= 0.0 or a.bag.get(item, 0) <= 0: return
	var f: Dictionary = of(a).facts.get_or_add(item, {})
	f.wear = f.get("wear", 0.0) + much / (uses * f.get("last", 1.0))
	dirty[a.id] = true
	if f.wear < 1.0: return
	of(a).facts.erase(item)
	main.give(a, item, -1)
	if a.hold == item and a.bag.get(item, 0) <= 0: a.hold = ""
	main.tell(a.id, "note", "%s broke" % Items.NAMES[item])
	main.mod.sound.everywhere("crack", a.position)

func work_out(used: Dictionary, need: Dictionary, a: Actor, what: String) -> Dictionary:
	var f := {"of": [], "dmg": 1.0, "last": 1.0, "kg": 0.0, "wear": 0.0}
	for k: String in used:
		var i: String = used[k]
		if not i in f.of: f.of.append(i)
		var m: Array = Items.DATA.get(i, {}).get("mat", [1.0, 1.0])
		f.dmg *= m[0]
		f.last *= m[1]
		f.kg += Items.weight(i) * need[k]
	f.last = snappedf(f.last * (1.0 + 0.6 * skill(a, skill_for(what))), 0.01)
	f.dmg = snappedf(f.dmg * (1.0 + 0.15 * skill(a, skill_for(what))), 0.01)
	return f

func can_repair(a: Actor, item: String) -> String:      # the material it takes, or ""
	var f := facts(a, item)
	if f.get("wear", 0.0) < 0.15 or a.bag.get(item, 0) <= 0: return ""
	var parts: Array = f.get("of", [])
	for edge: bool in [true, false]:      # the edge wears first
		for m: String in parts:
			if a.bag.get(m, 0) > 0 and edge == (Items.has_tag(m, "blade") or Items.has_tag(m, "tip")): return m
	return ""

func _repair(a: Actor, item: String) -> void:
	var m := can_repair(a, item)
	if m == "": return
	main.give(a, m, -1)
	var f: Dictionary = of(a).facts[item]
	f.wear = maxf(0.0, f.wear - 0.45 - 0.3 * skill(a, "knapping"))
	learn(a, "knapping", 0.5)
	main.mod.sound.everywhere("craft", a.position)

func gathered(a: Actor, thing: Dictionary) -> void:
	var tool := a.hold
	match thing.kind:
		"tree":
			if tool == "axe":
				worn_by_use(a)
				if randf() < 0.18: main.gained(a, "resin")
				if randf() < 0.30: main.gained(a, "bark")
			elif tool in ["knife", "sickle"]:
				worn_by_use(a, "", 0.5)
				main.gained(a, "bark")
			learn(a, "chopping")
		"rock":
			learn(a, "mining")
			var hard := tool == "pickaxe"
			if hard or tool == "hammer": worn_by_use(a)
			var cold: float = thing.get("climate", 0.0)
			var luck := 1.0 + skill(a, "mining")
			if randf() < 0.24 * luck: main.gained(a, "flint")
			if hard:
				main.gained(a, "stone")
				if randf() < 0.22 * luck: main.gained(a, "copper_ore")
				if randf() < (0.20 if cold > 0.1 else 0.09) * luck: main.gained(a, "iron_ore")
				if randf() < 0.10 * luck: main.gained(a, "coal")
				if cold < -0.15 and randf() < 0.15 * luck: main.gained(a, "obsidian")
		"tuft":
			learn(a, "farming", 0.4)
			if tool in ["sickle", "knife"]:
				worn_by_use(a, "", 0.5)
				main.gained(a, "fibre")
				if randf() < 0.5: main.gained(a, "straw", 2)
			if randf() < 0.22: main.gained(a, Items.with_tag("seed").pick_random())
	dirty[a.id] = true

func hurt_animal(_a: Actor, n: float, by: Actor, how: Dictionary) -> float:
	if by and by.kind == "player" and not how.has("ranged"): worn_by_use(by)
	return n

# ------------------------------------------------------------ clothes
func armour(a: Actor) -> float:
	var n := 0.0
	for s: String in of(a).worn: n += Items.DATA.get(of(a).worn[s], {}).get("clothes", {}).get("armour", 0.0)
	return minf(0.6, n)
## Degrees added by what somebody wears, and how much of the rain it keeps off. Works for everybody, on every computer
func warm(a: Actor) -> float: return _sum(a, "warm")
func dry(a: Actor) -> float: return minf(1.0, _sum(a, "dry"))
func _sum(a: Actor, what: String) -> float:
	var n := 0.0
	for i: String in a.traits.get("clothes", {}).values(): n += Items.DATA.get(i, {}).get("clothes", {}).get(what, 0.0)
	return n

func hurt_player(a: Actor, n: float, how: Dictionary) -> float:
	if how.get("kind", "bite") in ["bite", "claw", "charge", "tail", "hit"]: return n * (1.0 - armour(a))
	return n

func _wear(a: Actor, item: String) -> void:
	var c: Dictionary = Items.DATA.get(item, {}).get("clothes", {})
	if c.is_empty() or a.bag.get(item, 0) <= 0: return
	_take_off(a, c.slot)
	main.give(a, item, -1)
	of(a).worn[c.slot] = item
	_show_clothes(a)

func _take_off(a: Actor, slot: String) -> void:
	var w: Dictionary = of(a).worn
	if not w.has(slot): return
	main.give(a, w[slot])
	w.erase(slot)
	_show_clothes(a)

func _show_clothes(a: Actor) -> void:
	a.traits["clothes"] = of(a).worn.duplicate()
	dirty[a.id] = true
	if a == main.me: mine = of(a)

# ------------------------------------------------------------ making (host)
func missing(a: Actor, what: String, choice := {}) -> String:      # "" when it can be made here and now
	var rule: Dictionary = Items.RULES.get(what, {})
	if Items.one_only(what) and a.bag.get(what, 0) > 0: return "Have one"
	if rule.has("at") and not rule.at in main.mod.build.stations(a.position): return Buildings.name_of(rule.at)
	if rule.has("by") and not near_water(a.position, rule.by): return "Sea water" if rule.by == "sea" else "Water"
	for k: String in rule.get("keep", []):
		if a.bag.get(k, 0) <= 0: return Items.NAMES.get(k, k)
	var used := Items.pick(Items.RECIPES[what], a.bag, choice)
	return Items.NAMES.get(used[""], used[""]) if used.has("") else ""

func near_water(p: Vector2, sort := "") -> bool:
	var fresh_: bool = main.island.can_drink(p)
	if sort == "water": return fresh_
	for i in 8:
		if main.island.ground(p + Vector2.from_angle(i * TAU / 8) * 44.0) in [Island.DEEP, Island.SHALLOW] and not fresh_: return true
	return false if sort == "sea" else fresh_

func work_time(a: Actor, what: String) -> float:
	return Items.RULES[what].time / (1.0 + 0.5 * skill(a, skill_for(what)))

func _make(a: Actor, what: String, choice: Dictionary) -> void:
	if missing(a, what, choice) != "" or not knows(a, what) and not Items.can_make(what, a.bag): return
	var rule: Dictionary = Items.RULES.get(what, {})
	if rule.has("skill") and not knows(a, what): return
	if what == "campfire":
		main._make(a, what)
		learn(a, "building")
		return
	var need: Dictionary = Items.RECIPES[what]
	var used := Items.pick(need, a.bag, choice)
	var made := {what: rule.get("makes", 1)}
	made.merge(Catalogue.ALSO.get(what, {}))
	var made_of := work_out(used, need, a, what)
	var place: Dictionary = main.mod.build.station(a.position, rule.get("at", "")) if rule.has("time") else {}
	if not place.is_empty() and place.data.get("q", []).size() >= Buildings.LINE:
		main.tell(a.id, "note", "No room")
		return
	for k: String in used: main.give(a, used[k], -need[k])
	var duration := work_time(a, what) if not place.is_empty() else 0.0
	learn(a, skill_for(what), 1.0 + need.size() * 0.3)
	if not place.is_empty(): main.mod.build.put_in_line(place, what, made, duration, made_of)
	else:
		if Items.NAMES.has(what): receive(a, made, {what: [made_of]} if Items.TOOLS.has(what) else {})
		if Items.TOOLS.has(what): a.hold = what
	for m: Module in main.mod.values(): m.made(a, what)

## Puts things in a bag, with the facts of the tools among them
func receive(a: Actor, things: Dictionary, about := {}, show := false) -> void:
	for k: String in things:
		if show: main.gained(a, k, things[k])
		else: main.give(a, k, things[k])
		if about.has(k) and not about[k].is_empty(): of(a).facts[k] = about[k][0]
	note_seen(a)

func note_seen(a: Actor) -> void:
	var seen: Dictionary = of(a).seen
	for k: String in a.bag:
		if seen.has(k): continue
		seen[k] = true
		dirty[a.id] = true

# ------------------------------------------------------------ putting down, chests
func _count(a: Actor, item: Variant, n: Variant, bag: Dictionary) -> int:
	if not item is String or not n is int: return 0
	return clampi(n, 0, bag.get(item, 0))

func _drop(a: Actor, item: String, n: int) -> void:
	if n <= 0: return
	var about := _facts_out(a, item)
	main.give(a, item, -n)
	if a.hold == item and a.bag.get(item, 0) <= 0: a.hold = ""
	for o: Dictionary in main.mod.objects.near(a.position, 40.0, "pile"):
		o.data.bag[item] = o.data.bag.get(item, 0) + n
		if not about.is_empty(): o.data.about[item] = [about]
		main.mod.objects.changed(o.id)
		return
	main.mod.objects.add("pile", a.position + a.ahead() * 16.0, {"bag": {item: n}, "about": {item: [about]} if not about.is_empty() else {}, "age": {item: of(a).age.get(item, 0.0)}})

func _facts_out(a: Actor, item: String) -> Dictionary:
	var f: Dictionary = of(a).facts.get(item, {})
	if a.bag.get(item, 0) <= 1: of(a).facts.erase(item)
	return f

func _pick_up(a: Actor, o: Dictionary) -> void:
	for k: String in o.data.bag:
		main.gained(a, k, o.data.bag[k])
		of(a).age[k] = maxf(of(a).age.get(k, 0.0), o.data.get("age", {}).get(k, 0.0))
		if o.data.about.has(k): of(a).facts[k] = o.data.about[k][0]
	note_seen(a)
	main.mod.objects.remove(o.id)

func chest(a: Actor, id: Variant) -> Dictionary:      # an open container within reach, or {}
	var o: Dictionary = main.mod.objects.all.get(id, {}) if id is int else {}
	return o if not o.is_empty() and o.data.has("bag") and o.pos.distance_to(a.position) < FAR and o.data.get("done", true) else {}

func _put(a: Actor, o: Dictionary, item: String, n: int) -> void:
	var room: float = Buildings.KINDS.get(o.kind, {}).get("holds", 0.0) - fill_of(o.data.bag)
	n = mini(n, int(room / maxf(0.01, Items.bulk(item))))
	if n <= 0:
		main.tell(a.id, "note", "No room")
		return
	var f := _facts_out(a, item)
	if not f.is_empty(): o.data.get_or_add("about", {})[item] = [f]
	var old: int = o.data.bag.get(item, 0)
	var ages: Dictionary = o.data.get_or_add("age", {})
	ages[item] = (ages.get(item, 0.0) * old + of(a).age.get(item, 0.0) * n) / (old + n)
	main.give(a, item, -n)
	if a.hold == item and a.bag.get(item, 0) <= 0: a.hold = ""
	o.data.bag[item] = old + n
	main.mod.objects.changed(o.id)

func _take(a: Actor, o: Dictionary, item: String, n: int) -> void:
	if n <= 0: return
	var have: int = a.bag.get(item, 0)
	var ages: Dictionary = of(a).age
	ages[item] = (ages.get(item, 0.0) * have + o.data.get("age", {}).get(item, 0.0) * n) / (have + n)
	o.data.bag[item] -= n
	if o.data.bag[item] <= 0:
		o.data.bag.erase(item)
		o.data.get("age", {}).erase(item)
	receive(a, {item: n}, o.data.get("about", {}))
	if o.data.has("about") and not o.data.bag.has(item): o.data.about.erase(item)
	main.mod.objects.changed(o.id)

# ------------------------------------------------------------ messages
func asked(a: Actor, what: String, d: Variant) -> bool:
	if not what in ["make", "craft_repair", "craft_wear", "craft_off", "craft_drop", "craft_put", "craft_take", "use_item"]: return false
	if not main.can_act(a): return true
	match what:
		"make":
			var name: Variant = d[0] if d is Array and d.size() == 2 else d
			var choice: Dictionary = d[1] if d is Array and d.size() == 2 and d[1] is Dictionary else {}
			if name is String and Items.RECIPES.has(name): _make(a, name, choice)
		"craft_repair": if d is String: _repair(a, d)
		"craft_wear": if d is String: _wear(a, d)
		"craft_off": if d is String: _take_off(a, d)
		"craft_drop": if d is Array and d.size() == 2: _drop(a, str(d[0]), _count(a, d[0], d[1], a.bag))
		"craft_put", "craft_take":
			if not d is Array or d.size() != 3: return true
			var o := chest(a, d[0])
			if o.is_empty(): return true
			var from: Dictionary = a.bag if what == "craft_put" else o.data.bag
			var n := _count(a, d[1], d[2], from)
			if n > 0 and what == "craft_put": _put(a, o, d[1], n)
			elif n > 0: _take(a, o, d[1], n)
		"use_item": if d is String and a.bag.get(d, 0) > 0: _use(a, d)
	dirty[a.id] = true
	_flush()
	main.tell_stats(a)
	return true

## Something in the bag is used. Food, medicine and clothes go where they belong; other modules may answer "use_item" for their own items first
func _use(a: Actor, item: String) -> void:
	var d: Dictionary = Items.DATA.get(item, {})
	if Items.FOOD.has(item): main._eat(a, item)
	elif d.has("medicine"): main.mod.medical.treat(a, a, item)
	elif d.has("clothes"): _wear(a, item)
	elif item == "waterskin": main.mod.food.fill_skins(a)

func _flush() -> void:
	for id: int in dirty.keys():
		if main.actors.has(id): main.tell(id, "craft_me", of(main.actors[id]))
	dirty.clear()

func told(what: String, d: Variant) -> bool:
	match what:
		"craft_me":
			mine = d
			if main.hosting: mine = of(main.me)
			main.hud.update_screen()
		"craft_open":      # [screen, object]
			opened = d[1]
			main.hud.close_screen(false)
			main.hud.toggle_screen(d[0])
		_: return false
	return true

func step(_dt: float) -> void:
	if opened == 0 or main.me == null: return
	var o: Dictionary = main.mod.objects.all.get(opened, {})
	if main.hud.open == "" or o.is_empty() or o.pos.distance_to(main.me.position) > FAR:
		if main.hud.open in ["bag", "craft"] and (o.is_empty() or o.pos.distance_to(main.me.position) > FAR): main.hud.close_screen()
		opened = 0

func host_tick() -> void:
	for a: Actor in main.players(): note_seen(a)
	_flush()

func died(a: Actor) -> void:
	if a.kind == "player": of(a).age.clear()

# ------------------------------------------------------------ saving
func save_player(a: Actor) -> Variant: return of(a).duplicate(true)
func load_player(a: Actor, d: Variant) -> void:
	var f := fresh()
	f.merge(d, true)
	who[a.id] = f
	_show_clothes(a)
func world_for(a: Actor) -> Variant: return of(a)
func world_got(d: Variant) -> void: mine = d

# ------------------------------------------------------------ what a dropped thing looks like
func _pile_node(o: Dictionary) -> Node2D:
	var n := Node2D.new()
	var kinds: Array = o.data.bag.keys()
	if kinds.size() == 1 and ResourceLoader.exists("res://art/icons/%s.png" % kinds[0]):
		for i in mini(3, o.data.bag[kinds[0]]):
			for dark: bool in [true, false]:
				var s := Sprite2D.new()
				s.texture = load("res://art/icons/%s.png" % kinds[0])
				# Match the size in the palm at the instant of the pickup.
				var span := 0.68 if Items.TOOLS.has(kinds[0]) else 0.54
				s.scale = Vector2(1.0, 0.88) * span * Art.M / s.texture.get_width()
				s.position = Vector2([0, 7, -6][i], [-3, 0, 1][i]) + (Vector2(1, 1) if dark else Vector2.ZERO)
				if dark:
					s.modulate = Color(0, 0, 0, 0.35)
					s.z_index = -4
				n.add_child(s)
	else: Buildings.dress(n, "pile")
	return n
