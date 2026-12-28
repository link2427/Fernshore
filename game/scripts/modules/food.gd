class_name Food extends Module
## Cooking, keeping food, water, fishing, bees.

## What becomes of what is put on the fire. "fire" on a stick or stone, "pot" in a pot, "oven" in a clay oven
const DISHES := [
	["fire", {"raw_meat": 1}, "cooked_meat"], ["fire", {"salted_meat": 1}, "cooked_meat"], ["fire", {"organs": 1}, "cooked_organs"], ["fire", {"#fish": 1}, "cooked_fish"], ["fire", {"egg": 1}, "cooked_egg"], ["fire", {"mushroom": 1}, "roast_mushroom"],
	["fire", {"nuts": 1}, "roast_nuts"], ["fire", {"#starch": 1}, "baked_tuber"], ["fire", {"squash": 1}, "roast_squash"], ["fire", {"crab": 1}, "cooked_crab"], ["fire", {"mussels": 1}, "cooked_mussels"], ["fire", {"dough": 1}, "flatbread"],
	["fire", {"egg": 2, "#veg": 1}, "omelette"], ["fire", {"egg": 2, "milk": 1}, "omelette"],
	["pot", {"waterskin_full": 1}, "waterskin_clean"], ["pot", {"#meat": 1, "#veg": 1}, "meat_stew"], ["pot", {"#meat": 1, "#veg": 2, "#starch": 1}, "hearty_stew"], ["pot", {"#meat": 1, "#starch": 1, "#fat": 1}, "hearty_stew"],
	["pot", {"#fish": 1, "#veg": 1}, "fish_soup"], ["pot", {"mussels": 1, "#veg": 1}, "fish_soup"], ["pot", {"#veg": 2}, "veg_soup"], ["pot", {"#veg": 3}, "veg_soup"], ["pot", {"beans": 1, "#veg": 1}, "bean_pot"], ["pot", {"beans": 2, "#fat": 1}, "bean_pot"],
	["pot", {"bone": 2}, "bone_broth"], ["pot", {"bone": 1, "#veg": 1}, "bone_broth"], ["pot", {"grain": 1}, "porridge"], ["pot", {"grain": 1, "milk": 1}, "porridge"], ["pot", {"grain": 1, "#fruit": 1}, "sweet_porridge"], ["pot", {"#fruit": 3}, "berry_jam"], ["pot", {"#fruit": 2, "honey": 1}, "berry_jam"],
	["pot", {"herb": 1}, "herb_tea"], ["pot", {"dried_herb": 1}, "herb_tea"], ["pot", {"crab": 1}, "cooked_crab"], ["pot", {"mussels": 1}, "cooked_mussels"], ["pot", {"egg": 1}, "cooked_egg"],
	["oven", {"dough": 1}, "bread"], ["oven", {"dough": 1, "honey": 1}, "honey_cake"], ["oven", {"dough": 1, "#meat": 1}, "meat_pie"], ["oven", {"dough": 1, "#meat": 1, "#fat": 1}, "meat_pie"], ["oven", {"squash": 1, "#meat": 1}, "stuffed_squash"],
	["oven", {"raw_meat": 1}, "cooked_meat"], ["oven", {"#fish": 1}, "cooked_fish"], ["oven", {"#starch": 1}, "baked_tuber"], ["oven", {"squash": 1}, "roast_squash"], ["oven", {"nuts": 1}, "roast_nuts"],
]
const MOST := 6                # how much goes into one dish
const TICK := 2.0

var wait := TICK
var past := 0.0
var had := {}                  # host: what the bags held, to see what is fresh
var lines := {}                # host: who is fishing: {"wait", "bite", "from"}
var my_line := ""              # this computer: "", "wait" or "bite"
var drawn := {}                # fishing lines that can be seen
var screen := CookScreen.new()

func _ready() -> void:
	screen.food = self
	Build.ACTS["well"] = {"say": func(a: Actor, _o: Dictionary) -> String: return "Fill waterskin" if a.bag.get("waterskin", 0) > 0 and a.body.water > 60.0 else "Drink",
		"use": func(a: Actor, _o: Dictionary) -> void:
			if a.bag.get("waterskin", 0) > 0 and a.body.water > 60.0: fill_skins(a, "waterskin_clean")
			else: a.body.water = minf(100.0, a.body.water + 24.0)}
	Build.ACTS["beehive"] = {"say": func(_a: Actor, o: Dictionary) -> String: return "Take honey" if grown(o, 0.7) > 0 else "", "use": _take_honey}
	Build.ACTS["nest_box"] = {"say": func(_a: Actor, o: Dictionary) -> String: return "Take eggs" if grown(o, 0.45) > 0 and _tame_near(o.pos) else "",
		"use": func(a: Actor, o: Dictionary) -> void: _collect(a, o, {"egg": grown(o, 0.45), "feather": 1}, "taming")}
	Build.ACTS["fish_trap"] = {"say": func(_a: Actor, o: Dictionary) -> String: return "Empty trap" if grown(o, 0.4) > 0 else "",
		"use": func(a: Actor, o: Dictionary) -> void: _collect(a, o, {_fish(o.pos): grown(o, 0.4)}, "fishing")}

func begin() -> void:
	past = main.mod.build.now()
	main.hud.add_screen("cook", {"title": "Cooking", "key": KEY_U, "build": screen.build, "refresh": screen.refresh})

func clear() -> void:
	had.clear()
	lines.clear()
	drawn.clear()
	my_line = ""
	past = 0.0

# ------------------------------------------------------------ cooking
func fuel_for(a: Actor) -> String:
	for k: String in ["wood", "driftwood", "stick", "bamboo", "bark", "straw", "reed", "coal", "charcoal"]:
		if Items.FUEL.has(k) and a.bag.get(k, 0) > 0: return k
	return ""

func fire_for(a: Actor, distance := 90.0, lit := false) -> Dictionary:
	if a.traits.get("storey", 0) != 0: return {}
	var result := {}
	for id: int in main.fires:
		var f: Thing = main.fires[id]
		if lit and f.fuel <= 0.0: continue
		var d := f.position.distance_to(a.position)
		if d >= distance: continue
		distance = d
		result = {"id": id, "fuel": f.fuel, "pos": f.position, "near": d}
	return result

func _fuel(a: Actor, id: int, k: String) -> void:
	var fire: Thing = main.fires.get(id)
	if not fire or a.traits.get("storey", 0) != 0 or fire.position.distance_to(a.position) >= 90.0: return
	if not Items.FUEL.has(k) or a.bag.get(k, 0) < 1 or fire.fuel >= Items.FIRE_MAX - 1.0: return
	main.give(a, k, -1)
	main.tell_all("fire", [id, fire.position, minf(Items.FIRE_MAX, fire.fuel + Items.FUEL[k])])
	main.mod.sound.everywhere("fire", fire.position)

func ways(a: Actor) -> Array:
	var at: Array = main.mod.build.stations(a.position, a.traits.get("storey", 0))
	var w := []
	if "campfire" in at:
		w.append("fire")
		if a.bag.get("clay_pot", 0) + a.bag.get("copper_pot", 0) > 0: w.append("pot")
	if "oven" in at: w.append("oven")
	return w

func can_cook(item: String) -> bool:
	return DISHES.any(func(d: Array) -> bool: return d[1].keys().any(func(k: String) -> bool: return k == item or k.begins_with("#") and Items.has_tag(item, k.substr(1))))

## The dish these make, or the sad thing that comes of anything else
func dish(way: String, things: Dictionary) -> String:
	var all := 0
	for k: String in things: all += things[k]
	var best := ""
	var most := -1
	for d: Array in DISHES:
		if d[0] != way: continue
		var n := 0
		var plain := 0
		for k: String in d[1]:
			n += d[1][k]
			if not k.begins_with("#"): plain += 1
		if n != all or plain <= most or _mix(d[1], things).has(""): continue
		best = d[2]
		most = plain
	return best if best != "" else "odd_stew" if way == "pot" else "burnt_food"

## Items.pick wants all of one need from one item; in a pot, two vegetables may differ
func _mix(need: Dictionary, things: Dictionary) -> Dictionary:
	var left := things.duplicate()
	var keys := need.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return not x.begins_with("#") and y.begins_with("#"))
	for k: String in keys:
		for i in need[k]:
			var u := Items.pick({k: 1}, left)
			if u.has(""): return u
			left[u[k]] -= 1
	return {}

func _cook(a: Actor, way: String, things: Dictionary) -> void:
	var n := 0
	for k: Variant in things:
		if not k is String or not things[k] is int or things[k] <= 0 or a.bag.get(k, 0) < things[k] or not can_cook(k): return
		n += things[k]
	if n == 0 or n > MOST or not way in ways(a): return
	var makes := dish(way, things)
	var craft: Craft = main.mod.craft
	var place: Dictionary = main.mod.build.station(a.position, "oven" if way == "oven" else "campfire", a.traits.get("storey", 0))
	if way != "oven" and not fire_for(a, 90.0, true).is_empty(): place = {}
	if not place.is_empty() and place.data.get("q", []).size() >= Buildings.LINE:
		main.tell(a.id, "note", "No room")
		return
	for k: String in things: main.give(a, k, -things[k])
	var good := {makes: 1}
	if makes in ["odd_stew", "burnt_food"]: craft.learn(a, "cooking", 0.4)
	else:
		if randf() < craft.skill(a, "cooking") * 0.5 and not makes.begins_with("waterskin"): good[makes] = 2
		craft.learn(a, "cooking", 1.0 + things.size() * 0.5)
		if not craft.of(a).book.has(makes):
			main.tell(a.id, "note", "New dish: " + Items.NAMES[makes])
			craft.learn(a, "cooking", 2.0)
	craft.of(a).book[makes] = [way, things.duplicate()]
	craft.dirty[a.id] = true
	if place.is_empty(): craft.receive(a, good, {}, true)
	else: main.mod.build.put_in_line(place, makes, good, 9.0)
	main.mod.sound.everywhere("fire", a.position)
	for m: Module in main.mod.values(): m.made(a, makes)

# ------------------------------------------------------------ water
func fill_skins(a: Actor, with := "waterskin_full") -> void:
	var n: int = a.bag.get("waterskin", 0)
	if n <= 0 or with == "waterskin_full" and not main.island.can_drink(a.position): return
	main.give(a, "waterskin", -n)
	main.give(a, with, n)
	main.mod.sound.everywhere("splash", a.position)

# ------------------------------------------------------------ going off
func remember_transfer(a: Actor, item: String) -> void:
	# A transfer already combined the two ages. Don't count it as a fresh harvest.
	if Items.DATA.get(item, {}).has("spoil"): had.get_or_add(a.id, {})[item] = a.bag.get(item, 0)

func rate(p: Vector2, cold := 99.0) -> float:
	var t: float = minf(cold, main.mod.sky.temperature(p) + main.mod.build.shelter(p).warm * 0.4)
	return 0.02 if t < -1.0 else clampf(pow(2.0, (t - 20.0) / 9.0), 0.05, 4.0)

## Ages food in a bag. Returns true when something can be seen to have changed
func _rot(bag: Dictionary, ages: Dictionary, seconds: float) -> bool:
	var news := false
	for k: String in bag.keys():
		var lasts: float = Items.DATA.get(k, {}).get("spoil", 0.0)
		if lasts <= 0.0: continue
		var was: float = ages.get(k, 0.0)
		ages[k] = was + seconds / lasts
		if int(ages[k] * 10.0) != int(was * 10.0): news = true
		if ages[k] < 1.0: continue
		var n := ceili(bag[k] * 0.34)
		bag[k] -= n
		ages[k] = 0.84
		if bag[k] <= 0:
			bag.erase(k)
			ages.erase(k)
		var bad: String = Items.DATA[k].get("rots", "rotten_food")
		bag[bad] = bag.get(bad, 0) + n
		news = true
	for k: String in ages.keys():
		if not bag.has(k): ages.erase(k)
	return news

func host_tick() -> void:
	wait -= 0.5
	if wait > 0.0: return
	wait = TICK
	var t: float = main.mod.build.now()
	var gone := clampf(t - past, 0.0, main.DAY)
	past = t
	for a: Actor in main.players():
		var ages: Dictionary = main.mod.craft.of(a).age
		var old: Dictionary = had.get(a.id, {})
		for k: String in a.bag:      # what was just picked is fresh, and mixes with the rest
			var more: int = a.bag[k] - old.get(k, 0)
			if more > 0 and ages.has(k) and not old.is_empty(): ages[k] *= float(old.get(k, 0)) / a.bag[k]
		var bad: int = a.bag.get("rotten_food", 0)
		if _rot(a.bag, ages, gone * rate(a.position)): main.mod.craft.dirty[a.id] = true
		if a.bag.get("rotten_food", 0) > bad: main.tell(a.id, "note", "Food went off")
		had[a.id] = a.bag.duplicate()
	for o: Dictionary in main.mod.objects.all.values():
		if not o.data.get("bag") is Dictionary: continue
		var kind: Dictionary = Buildings.KINDS.get(o.kind, {})
		if _rot(o.data.bag, o.data.get_or_add("age", {}), gone * rate(o.pos, kind.get("cold", 99.0))): main.mod.objects.changed(o.id)

func ate(a: Actor, what: String) -> void:
	var d: Dictionary = Items.DATA.get(what, {})
	if d.has("leaves"): main.give(a, d.leaves)
	var old: float = main.mod.craft.of(a).age.get(what, 0.0)
	var risk: float = d.get("raw", 0.0) + maxf(0.0, old - 0.7) * 1.2
	if randf() < risk: main.mod.medical.sicken(a, d.get("ill", "food_poisoning"), clampf(0.25 + risk * 0.6, 0.0, 1.0))

# ------------------------------------------------------------ bees, nests and fish traps
func grown(o: Dictionary, days: float) -> int:      # how much has gathered in it since it was last emptied
	if not o.data.has("since") or o.kind == "beehive" and main.mod.sky.temperature(o.pos) < 6.0: return 0
	return clampi(int((main.mod.build.now() - o.data.since) / (days * main.DAY)), 0, 3)

func _tame_near(p: Vector2) -> bool:
	return main.actors.values().any(func(b: Actor) -> bool: return b.kind != "player" and not b.dead and (b.traits.has("tame") or b.traits.has("owner")) and b.position.distance_to(p) < 320.0)

func _collect(a: Actor, o: Dictionary, what: Dictionary, practised: String) -> void:
	for k: String in what: main.gained(a, k, what[k])
	o.data.since = main.mod.build.now()
	main.mod.objects.changed(o.id)
	main.mod.craft.learn(a, practised, 2.0)

func _take_honey(a: Actor, o: Dictionary) -> void:
	_collect(a, o, {"honey": grown(o, 0.7), "beeswax": 1}, "farming")
	if a.hold != "torch": main.harm(a, 7.0, true, {"kind": "sting"})      # smoke keeps bees calm

# ------------------------------------------------------------ fishing
func _fish(p: Vector2) -> String:
	if main.mod.craft.near_water(p, "sea"): return ["sea_fish", "sea_fish", "crab", "mussels"].pick_random()
	return ["river_fish", "river_fish", "river_fish", "eel"].pick_random()

func reach(a: Actor) -> Dictionary:
	if a.body == null: return {}
	if a.hold == "fishing_rod" and _line(a) != "": return {"do": "food_line", "say": "Pull in" if _line(a) == "bite" else "Reel in", "near": 1.0}
	var fire := fire_for(a, 52.0)
	if not fire.is_empty() and not (fire.fuel > 0.0 and a.bag.get("raw_meat", 0) > 0):
		if (fire.fuel > 0.0 and a.bag.keys().any(can_cook)) or fuel_for(a) == "" or fire.fuel >= Items.FIRE_MAX - 30.0:
			return {"do": "food_cook", "say": "Cook" if fire.fuel > 0.0 else "Tend fire", "near": fire.near - 1.0, "pos": fire.pos, "id": fire.id}
	if a.hold == "fishing_rod" or a.hold == "spear" or a.bag.get("waterskin", 0) > 0:
		if a.body.water < 60.0 or not main.mod.craft.near_water(a.position): return {}
		if a.hold == "fishing_rod": return {"do": "food_line", "say": "Cast line", "near": 47.0}
		if a.bag.get("waterskin", 0) > 0 and main.island.can_drink(a.position): return {"do": "food_fill", "say": "Fill waterskin", "near": 47.0}
		if a.hold == "spear": return {"do": "food_spear", "say": "Spear fish", "near": 48.0}
	return {}

func _line(a: Actor) -> String:
	if not main.hosting: return my_line
	return "" if not lines.has(a.id) else "bite" if lines[a.id].wait <= 0.0 else "wait"

func use(a: Actor, r: Dictionary) -> bool:
	match r.do:
		"food_cook": main.tell(a.id, "craft_open", ["cook", 0])
		"food_fill": fill_skins(a)
		"food_spear":
			main.tell_all("swing", a.id)
			a.busy = 0.9
			a.body.effort(0.6)
			main.mod.craft.worn_by_use(a, "", 0.4)
			main.mod.fx.everywhere("burst", "splash", a.position + a.ahead() * 34.0)
			main.mod.sound.everywhere("splash", a.position)
			if randf() < 0.14 + 0.4 * main.mod.craft.skill(a, "fishing"): main.gained(a, _fish(a.position))
			main.mod.craft.learn(a, "fishing", 0.7)
		"food_line":
			match _line(a):
				"":
					var bait: bool = a.bag.get("bait", 0) > 0
					if bait: main.give(a, "bait", -1)
					lines[a.id] = {"wait": randf_range(3.0, 9.0) * (0.55 if bait else 1.0) * (1.0 - 0.3 * main.mod.craft.skill(a, "fishing")), "bite": 1.3, "from": a.position}
					var way := a.ahead()
					for i in 8:      # throw it where the water is
						var w := Vector2.from_angle(a.turn * PI / 4.0 + (i + 1) / 2 * (1 if i % 2 else -1) * PI / 4.0)
						if main.island.ground(a.position + w * 62.0) in [Island.DEEP, Island.SHALLOW, Island.RIVER, Island.POND]:
							way = w
							break
					a.traits["line"] = (a.position + way * 70.0).round()
					main.mod.sound.everywhere("splash", a.traits.line, 1.3, 0.6)
					_say_line(a, "wait")
				"wait": _end_line(a)
				"bite":
					var what := _fish(a.position)
					main.gained(a, what)
					main.mod.craft.learn(a, "fishing", 3.0)
					main.mod.craft.worn_by_use(a)
					main.mod.fx.everywhere("burst", "splash", a.traits.get("line", a.position))
					_end_line(a)
		_: return false
	return true

func _say_line(a: Actor, what: String) -> void: main.tell(a.id, "food_line", what)
func _end_line(a: Actor) -> void:
	lines.erase(a.id)
	a.traits.erase("line")
	_say_line(a, "")

func host_step(dt: float) -> void:
	for id: int in lines.keys():
		var a: Actor = main.actors.get(id)
		if a == null:
			lines.erase(id)
			continue
		var l: Dictionary = lines[id]
		if a.dead or a.hold != "fishing_rod" or a.position.distance_to(l.from) > 24.0:
			_end_line(a)
			continue
		if l.wait > 0.0:
			l.wait -= dt
			if l.wait <= 0.0:
				_say_line(a, "bite")
				main.mod.sound.everywhere("splash", a.traits.get("line", a.position), 0.8)
				main.mod.fx.everywhere("burst", "splash", a.traits.get("line", a.position))
		else:
			l.bite -= dt
			if l.bite <= 0.0: _end_line(a)

func step(_dt: float) -> void:
	for a: Actor in main.players():
		var at: Variant = a.traits.get("line")
		if not at is Vector2:
			if drawn.has(a.id):
				drawn[a.id].queue_free()
				drawn.erase(a.id)
			continue
		if not drawn.has(a.id):
			var l := Line2D.new()
			l.width = 1.0
			l.default_color = Color(0.9, 0.88, 0.8, 0.7)
			var f := Sprite2D.new()
			f.texture = load("res://art/icons/berries.png")
			f.scale = Vector2(0.13, 0.13)
			f.name = "Float"
			l.add_child(f)
			main.entities.add_child(l)
			drawn[a.id] = l
		var l: Line2D = drawn[a.id]
		var pull := 5.0 if _line(a) == "bite" and (a == main.me or main.hosting) else 0.0
		var end: Vector2 = at + Vector2(0, sin(Time.get_ticks_msec() * (0.02 if pull > 0.0 else 0.003)) * (1.0 + pull) + pull)
		var from := a.position + a.ahead() * 26.0 + Vector2(0, -40)
		l.points = [from, from.lerp(end, 0.5) + Vector2(0, 12), end]
		l.get_node("Float").position = end
	for id: int in drawn.keys():
		if not main.actors.has(id):
			drawn[id].queue_free()
			drawn.erase(id)

func asked(a: Actor, what: String, d: Variant) -> bool:
	if not what in ["food_cook", "food_fuel"]: return false
	if not d is Array or d.size() != 2 or not main.can_act(a): return true
	if what == "food_cook" and d[0] is String and d[1] is Dictionary: _cook(a, d[0], d[1])
	if what == "food_fuel" and d[0] is int and d[1] is String: _fuel(a, d[0], d[1])
	main.mod.craft._flush()
	main.tell_stats(a)
	return true

func told(what: String, d: Variant) -> bool:
	if what != "food_line": return false
	my_line = d
	return true
