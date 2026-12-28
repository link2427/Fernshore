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

func _ready() -> void:
	screen.farm = self
	Build.ACTS["plot"] = {"say": _say, "use": _use, "look": _look}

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

func _say(a: Actor, o: Dictionary) -> String:
	var d: Dictionary = o.data
	if d.get("grow", 0.0) >= 1.0: return "Harvest"
	if not d.has("crop"): return "Plant" if not seeds(a).is_empty() else "Feed soil" if d.get("soil", 0.7) < 0.7 and _feed(a) != "" else ""
	if not d.get("wet", false) and _water(a) != "" and not main.mod.rivers.flow.irrigated(o.pos): return "Water"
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
	o.data.water = maxf(o.data.get("water", 0.0), 0.8 if main.mod.rivers.flow.irrigated(o.pos) else 0.35)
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
	for o: Dictionary in main.mod.objects.of("plot"):
		if grow(o, days): main.mod.objects.changed(o.id)

## Lets a field live for a while. True when it looks different
func grow(o: Dictionary, days: float) -> bool:
	var d: Dictionary = o.data
	var was := _status(d)
	var temp: float = main.mod.sky.temperature(o.pos)
	var rain: float = main.mod.sky.rain if temp > 1.0 else 0.0
	var seep: float = main.mod.rivers.flow.wetland(o.pos)
	var loss := 0.8 + maxf(0.0, temp - 22.0) * 0.04 - 0.6 * seep
	d.water = clampf(d.get("water", 0.0) + days * (rain * 9.0 - loss), 0.0, 1.0)
	if main.mod.rivers.flow.irrigated(o.pos): d.water = maxf(d.water, 0.8)
	d.wet = d.water > 0.3
	if d.has("crop") and d.grow < 1.0:
		var c: Dictionary = CROPS[d.crop]
		var warm := clampf((temp - c.least) / (c.best - c.least), 0.0, 1.0) * clampf((41.0 - temp) / 8.0, 0.2, 1.0)
		d.grow = minf(1.0, d.grow + days / c.days * warm * (0.15 + 0.85 * minf(1.0, d.water * 2.5)) * (0.55 + 0.45 * d.get("soil", 0.7)) * main.mod.rules.set_to.get("growth", 1.0))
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
	if a.body == null: return {}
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
			main.tell_all("swing", a.id)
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
	if not o.is_empty() and o.kind == "plot" and o.pos.distance_to(a.position) < Craft.FAR and Items.has_tag(d[1], "seed"): _plant(a, o, d[1])
	main.tell_stats(a)
	return true
