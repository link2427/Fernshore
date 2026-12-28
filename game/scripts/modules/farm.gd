class_name Farm extends Module
## Fields, crops, digging, and what tame animals give.

# crop: days to ripen, what a field gives, coldest and best temperature
const CROPS := {
	"grain": {"days": 3.0, "gives": {"grain": 6, "grain_seed": 2, "straw": 5}, "least": 3.0, "best": 18.0},
	"beans": {"days": 2.4, "gives": {"beans": 5, "bean_seed": 2}, "least": 7.0, "best": 21.0},
	"squash": {"days": 3.2, "gives": {"squash": 3, "squash_seed": 2}, "least": 9.0, "best": 23.0},
	"tuber": {"days": 2.6, "gives": {"tuber": 6, "tuber_seed": 2}, "least": 2.0, "best": 16.0},
	"flax": {"days": 2.2, "gives": {"flax": 6, "flax_seed": 2}, "least": 4.0, "best": 18.0},
	"herb": {"days": 1.8, "gives": {"herb": 5, "herb_seed": 2}, "least": 4.0, "best": 19.0},
}
const FEEDS := {"compost": 0.6, "dung": 0.45, "ash": 0.25}
const TICK := 3.0
const MILK_EVERY := 0.8        # days

static var MILKS := ["goat"]

var wait := TICK
var past := 0.0
var screen := PlantScreen.new()
var waterers := {}             # irrigated cell -> renewable well or finite tank
var drains := {}
const SIDES := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

func _ready() -> void:
	screen.farm = self
	for kind: String in ["plot", "planter"]: Build.ACTS[kind] = {"say": _say, "use": _use, "look": _look}
	for kind: String in ["rain_barrel", "cistern", "feeding_trough", "water_trough", "hayrack", "salt_lick"]:
		Build.ACTS[kind] = {"say": _service_label, "use": _service}

func clear() -> void:
	waterers.clear()
	drains.clear()
	wait = TICK

func begin() -> void:
	past = main.mod.build.now()
	main.hud.add_screen("plant", {"title": "Plant", "build": screen.build, "refresh": screen.refresh})

func seeds(a: Actor) -> Array: return Items.with_tag("seed").filter(func(i: String) -> bool: return a.bag.get(i, 0) > 0)
func _water(a: Actor) -> String:
	for w: String in ["waterskin_full", "waterskin_clean"]:
		if a.bag.get(w, 0) > 0: return w
	return ""
func _feed(a: Actor) -> String:
	for f: String in FEEDS:
		if a.bag.get(f, 0) > 0: return f
	return ""

func _irrigated(o: Dictionary) -> bool:
	return o.data.get("level", 0) == 0 and main.mod.rivers.flow.irrigated(o.pos)

func _say(a: Actor, o: Dictionary) -> String:
	var d: Dictionary = o.data
	if d.get("grow", 0.0) >= 1.0: return "Harvest"
	if not d.has("crop"): return "Plant" if not seeds(a).is_empty() else "Feed soil" if d.get("soil", 0.7) < 0.7 and _feed(a) != "" else ""
	if not d.get("wet", false) and _water(a) != "" and not _irrigated(o): return "Water"
	if d.get("soil", 0.7) < 0.5 and _feed(a) != "": return "Feed soil"
	return ""

func _use(a: Actor, o: Dictionary) -> void:
	var d: Dictionary = o.data
	match _say(a, o):
		"Harvest":
			var luck: float = 0.7 + 0.4 * d.get("soil", 0.7) + 0.4 * main.mod.craft.skill(a, "farming")
			var gives: Dictionary = CROPS[d.crop].gives
			for k: String in gives: main.gained(a, k, maxi(1, roundi(gives[k] * (luck if not k.ends_with("_seed") else 1.0))))
			main.mod.craft.learn(a, "farming", 4.0)
			d.soil = maxf(0.0, d.get("soil", 0.7) - 0.22)
			d.erase("crop")
			d.erase("grow")
			main.mod.sound.everywhere("leaves", o.pos)
		"Plant":
			var all := seeds(a)
			if all.size() > 1:
				main.tell(a.id, "craft_open", ["plant", o.id])
				return
			_plant(a, o, all[0])
		"Water":
			var w := _water(a)
			main.give(a, w, -1)
			main.give(a, "waterskin")
			d.water = 1.0
			d.wet = true
			main.mod.sound.everywhere("splash", o.pos)
			main.mod.craft.learn(a, "farming", 0.5)
		"Feed soil":
			var f := _feed(a)
			main.give(a, f, -1)
			d.soil = minf(1.0, d.get("soil", 0.7) + FEEDS[f])
			main.mod.sound.everywhere("dig", o.pos, 1.15, 0.6)
	main.mod.objects.changed(o.id)

func _plant(a: Actor, o: Dictionary, seed_: String) -> void:
	if a.bag.get(seed_, 0) <= 0 or o.data.has("crop"): return
	main.give(a, seed_, -1)
	o.data.crop = Items.DATA[seed_].crop
	o.data.grow = 0.0
	o.data.dry = 0.0
	o.data.water = maxf(o.data.get("water", 0.0), 0.8 if _irrigated(o) else 0.35)
	o.data.wet = o.data.water > 0.3
	main.mod.craft.learn(a, "farming", 1.0)
	main.mod.sound.everywhere("dig", o.pos, 1.15, 0.6)
	main.mod.objects.changed(o.id)

func stage(grow: float) -> int: return 3 if grow >= 1.0 else 2 if grow > 0.45 else 1

func _look(n: Node2D, o: Dictionary) -> void:
	var name := "" if not o.data.has("crop") else "crop_%s%d" % [o.data.crop, stage(o.data.get("grow", 0.0))]
	if n.get_meta("crop", "") == name: return
	n.set_meta("crop", name)
	if n.has_node("Crop"):
		var old := n.get_node("Crop")
		n.remove_child(old)
		old.free()
	if name == "": return
	var c := Node2D.new()
	c.name = "Crop"
	Buildings.dress(c, name)
	n.add_child(c)

# ------------------------------------------------------------ growing (host)
func host_tick() -> void:
	wait -= 0.5
	if wait > 0.0: return
	wait = TICK
	var t: float = main.mod.build.now()
	var days: float = clampf(t - past, 0.0, main.DAY * 2.0) / main.DAY
	past = t
	irrigate(days)
	for o: Dictionary in main.mod.objects.all.values():
		if o.kind in ["plot", "planter"] and o.data.get("done", false) and grow(o, days): main.mod.objects.changed(o.id)

func _available(a: Actor, items: Array) -> String:
	for k: String in items:
		if a.bag.get(k, 0) > 0: return k
	return ""

func _service_label(a: Actor, o: Dictionary) -> String:
	var b: Dictionary = Buildings.KINDS[o.kind]
	if b.has("capacity"):
		if o.data.get("reserve", 0.0) >= 1.0 and a.bag.get("waterskin", 0) > 0: return "Draw water"
		if o.data.get("reserve", 0.0) + 1.0 <= b.capacity and _water(a) != "": return "Pour water"
		if o.data.get("reserve", 0.0) >= 1.0 and a.body.water < 95.0: return "Drink"
		return "Check water"
	var food := _available(a, b.fodder)
	if food == "" or o.data.servings >= 8: return "Check feed" if o.kind != "water_trough" else "Check water"
	return "Add %s (%d/8)" % [Items.NAMES[food].to_lower(), o.data.servings]

func _service(a: Actor, o: Dictionary) -> void:
	var b: Dictionary = Buildings.KINDS[o.kind]
	var d: Dictionary = o.data
	if b.has("capacity"):
		match _service_label(a, o):
			"Draw water":
				main.give(a, "waterskin", -1)
				main.give(a, "waterskin_full")
				d.reserve -= 1.0
			"Pour water":
				main.give(a, _water(a), -1)
				main.give(a, "waterskin")
				d.reserve += 1.0
			"Drink":
				a.body.water = minf(100.0, a.body.water + 18.0)
				d.reserve -= 1.0
			_:
				main.tell(a.id, "note", "Water  %.1f / %d skins" % [d.reserve, b.capacity])
				return
		main.mod.sound.everywhere("splash", o.pos)
	else:
		var food := _available(a, b.fodder)
		if food == "" or d.servings >= 8:
			main.tell(a.id, "note", "%d / 8 portions of %s" % [d.servings, Items.NAMES[b.fodder[0]].to_lower()])
			return
		main.give(a, food, -1)
		if o.kind == "water_trough": main.give(a, "waterskin")
		d.servings += 1
	main.mod.objects.changed(o.id)

func _tend(o: Dictionary, days: float, rain: float) -> void:
	var d: Dictionary = o.data
	var was: int = d.servings
	if o.kind == "water_trough" and d.servings < 8:
		d.fill = d.get("fill", 0.0) + 16.0 * days * rain
		d.servings = mini(8, d.servings + floori(d.fill))
		d.fill = fmod(d.fill, 1.0)
	if d.servings > 0:
		for a: Actor in main.animals.near(o.pos, 110.0):
			if a.dead or a.kind == "player" or a.mind.get("tame", {}).is_empty(): continue
			var m := a.mind
			match o.kind:
				"salt_lick":
					if m.tame.trust >= 0.98 or m.get("lick", 0.0) > past: continue
					m.tame.trust = minf(1.0, m.tame.trust + 0.05)
					m.lick = past + main.DAY * 0.4
				"water_trough":
					var cap: float = Actor.FULL.get(a.kind, 100.0)
					if a.hp >= cap: continue
					a.hp = minf(cap, a.hp + cap * 0.10)
				_:
					if m.full > 45.0 or Species.of(a.kind).eats == "meat": continue
					if o.kind == "hayrack" and Species.of(a.kind).eats != "plants": continue
					m.full = minf(100.0, m.full + 42.0)
			d.servings -= 1
			if d.servings <= 0: break
	if was != d.servings: main.mod.objects.changed(o.id)

## Flood each connected channel from its sources, preferring permanent
## water. Each field draws only its actual shortfall from its assigned tank.
func irrigate(days: float) -> void:
	waterers.clear()
	drains.clear()
	var build: Build = main.mod.build
	var channels := {}
	var pending := []
	var barrels := []
	var sources := {}
	for o: Dictionary in main.mod.objects.all.values():
		if not o.data.get("done", false): continue
		var b := build.kind_of(o)
		var c := build.square(o.pos)
		if o.kind == "drain": drains[c] = true
		if o.kind == "channel":
			channels[c] = o
			if _irrigated(o) or main.island.can_drink(o.pos) or main.island.ground(o.pos) == Island.RIVER:
				sources[c] = {}
				pending.append(c)
		if o.kind == "well":
			sources[c] = {}
			pending.append(c)
		if b.has("capacity") or b.has("fodder"):
			var rain: float = main.mod.sky.rain if build.shelter(o.pos).roof < 0.5 else 0.0
			if b.has("fodder"):
				_tend(o, days, rain)
				continue
			var was: float = o.data.reserve
			o.data.reserve = minf(b.capacity, o.data.reserve + b.capacity * 2.5 * days * rain)
			if floori(o.data.reserve) != floori(was) or was <= 0.0 and o.data.reserve > 0.0:
				main.mod.objects.changed(o.id)
			if o.data.reserve > 0.0: barrels.append(o)
	_spread(pending, sources, channels)
	pending = []
	for o: Dictionary in barrels:
		var c := build.square(o.pos)
		if sources.has(c): continue
		sources[c] = o
		pending.append(c)
	_spread(pending, sources, channels)
	for c: Vector2i in channels:
		var o: Dictionary = channels[c]
		if o.data.get("wet", false) != sources.has(c):
			o.data.wet = sources.has(c)
			main.mod.objects.changed(o.id)

func _spread(pending: Array, sources: Dictionary, channels: Dictionary) -> void:
	var i := 0
	while i < pending.size():
		var c: Vector2i = pending[i]
		i += 1
		for step: Vector2i in SIDES:
			var q := c + step
			if not waterers.has(q): waterers[q] = sources[c]
			if channels.has(q) and not sources.has(q):
				sources[q] = sources[c]
				pending.append(q)

func _drained(q: Vector2i) -> bool:
	if main.mod.build.frame.protected_by_levee(q): return true
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if drains.has(q + Vector2i(dx, dy)): return true
	return false

## Lets a field live for a while. True when it looks different
func grow(o: Dictionary, days: float) -> bool:
	var d: Dictionary = o.data
	var was := _status(d)
	var temp: float = main.mod.sky.temperature(o.pos)
	var q: Vector2i = main.mod.build.square(o.pos)
	var rain: float = main.mod.sky.rain if temp > 1.0 and main.mod.build.shelter(o.pos, d.get("level", 0)).roof < 0.5 else 0.0
	var raised: bool = o.kind == "planter"
	var seep: float = main.mod.rivers.flow.wetland(o.pos) if d.get("level", 0) == 0 else 0.0
	var loss := (0.8 + maxf(0.0, temp - 22.0) * 0.04 - 0.6 * seep) * (0.65 if raised else 1.0)
	d.water = clampf(d.get("water", 0.0) + days * (rain * 9.0 - loss), 0.0, 1.0)
	if _irrigated(o): d.water = maxf(d.water, 0.8)
	if waterers.has(q) and d.get("level", 0) == 0 and d.water < 0.8 and d.has("crop"):
		var source: Dictionary = waterers[q]
		var amount := minf(0.8 - d.water, days * 5.0)
		if not source.is_empty():
			amount = minf(amount, source.data.reserve)
			var taken := floori(source.data.reserve)
			source.data.reserve -= amount
			if floori(source.data.reserve) != taken or amount > 0 and source.data.reserve == 0.0:
				main.mod.objects.changed(source.id)
		d.water += amount
	var flooded: bool = rain > 0.6 and d.water >= 0.99 and not raised and not _drained(q)
	if flooded: d.soil = maxf(0.1, d.get("soil", 0.7) - days * 0.3)
	d.wet = d.water > 0.3
	if d.has("crop") and d.grow < 1.0:
		var c: Dictionary = CROPS[d.crop]
		var warm := clampf((temp - c.least) / (c.best - c.least), 0.0, 1.0) * clampf((41.0 - temp) / 8.0, 0.2, 1.0)
		d.grow = minf(1.0, d.grow + days / c.days * warm * (0.45 if flooded else 1.0) * (0.15 + 0.85 * minf(1.0, d.water * 2.5)) * (0.55 + 0.45 * d.get("soil", 0.7)) * main.mod.rules.set_to.get("growth", 1.0))
		d.dry = d.get("dry", 0.0) + days if d.water <= 0.0 else 0.0
		if d.dry > 1.6 or temp < c.least - 9.0 and randf() < days * 2.0:      # dead of thirst or frost
			d.erase("crop")
			d.erase("grow")
	elif not d.has("crop"): d.soil = minf(1.0, d.get("soil", 0.7) + days * 0.05)
	return was != _status(d)

## Keep the field card current on friends' screens without sending every growth tick.
func _status(d: Dictionary) -> Array:
	return [d.get("wet", false), stage(d.get("grow", 0.0)), d.has("crop"), roundi(d.get("water", 0.0) * 10.0), roundi(d.get("grow", 0.0) * 10.0)]

# ------------------------------------------------------------ digging and milking
func reach(a: Actor) -> Dictionary:
	if a.body == null or a.traits.get("storey", 0) > 0: return {}
	if a.hold in Buildings.DIGGERS and a.body.water >= 45.0 and main.mod.craft.near_water(a.position): return {"do": "farm_dig", "say": "Dig", "near": 47.0}
	if a.bag.get("clay_pot", 0) > 0:
		for b: Actor in main.actors.values():
			if can_milk(b) and b.position.distance_to(a.position) < 42.0: return {"do": "farm_milk", "id": b.id, "say": "Milk", "near": b.position.distance_to(a.position)}
	return {}

func can_milk(b: Actor) -> bool: return b.kind in MILKS and not b.dead and (b.traits.has("tame") or b.traits.has("owner")) and b.traits.get("milked", -1000.0) < main.mod.build.now() - MILK_EVERY * main.DAY

## Host. Also for the owner of the animals to call
func milk(a: Actor, b: Actor) -> bool:
	if not can_milk(b): return false
	b.traits["milked"] = roundf(main.mod.build.now())
	main.gained(a, "milk", 2)
	main.mod.craft.learn(a, "taming", 1.5)
	return true

func use(a: Actor, r: Dictionary) -> bool:
	match r.do:
		"farm_milk": if main.actors.has(r.id): milk(a, main.actors[r.id])
		"farm_dig":
			a.busy = 0.8
			a.body.effort(1.0)
			var more := 2 if a.hold == "spade" else 1
			if main.mod.craft.near_water(a.position, "sea"):
				main.gained(a, "sand", more)
				if randf() < 0.35: main.gained(a, "shell")
				if randf() < 0.25: main.gained(a, "mussels")
			else: main.gained(a, "clay", more)
			if randf() < 0.18: main.gained(a, "bait")
			if randf() < 0.08: main.gained(a, "flint")
			main.mod.craft.learn(a, "digging")
			main.mod.craft.worn_by_use(a)
			main.mod.fx.everywhere("burst", "dust", a.position + a.ahead() * 22.0)
			main.mod.sound.everywhere("dig", a.position)
		_: return false
	return true

func asked(a: Actor, what: String, d: Variant) -> bool:
	if what != "farm_plant": return false
	if not d is Array or d.size() != 2 or not d[0] is int or not d[1] is String or not main.can_act(a): return true
	var o: Dictionary = main.mod.objects.all.get(d[0], {})
	if not o.is_empty() and o.kind in ["plot", "planter"] and o.data.get("done", false) and o.data.get("level", 0) == a.traits.get("storey", 0) and o.pos.distance_to(a.position) < Craft.FAR and Items.has_tag(d[1], "seed"): _plant(a, o, d[1])
	main.tell_stats(a)
	return true
