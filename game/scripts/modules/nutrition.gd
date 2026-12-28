class_name Nutrition extends Module
## What the food is made of, what the work costs, and what kind of body it makes.
## Every store goes from 0 to 100. Items.DATA[item].nutrition says how much one of it adds to each.

# start, how much goes in a day, name, what a lack does
const STORES := {
	"carbs": [60.0, 55.0, "Carbohydrates"], "fat": [60.0, 40.0, "Fat"], "fibre": [60.0, 28.0, "Fibre"],
	"salt": [70.0, 9.0, "Salt"], "c": [70.0, 15.0, "Vitamin C"], "d": [70.0, 12.0, "Vitamin D"],
}
const LACK := {"carbs": "Less breath", "fat": "Protein is wasted", "fibre": "Slow digestion", "salt": "Cramps", "c": "Scurvy, slow healing", "d": "Weak bones"}
const FOODS := {      # for food nobody else described
	"berries": {"carbs": 22.0, "fibre": 5.0, "c": 14.0}, "raw_meat": {"fat": 11.0, "c": 1.0, "d": 1.0}, "cooked_meat": {"fat": 11.0, "d": 1.0},
}
# what a build is good at. breath, power, pace: times; warm: degrees; takes: part of the damage that gets through, mends: healing
const TYPES := {
	"starved": {"name": "Starved", "breath": 0.8, "power": 0.85, "pace": 0.95, "warm": -4.0, "takes": 1.15, "mends": 0.7},
	"lean": {"name": "Lean", "breath": 1.15, "power": 0.95, "pace": 1.05, "warm": -2.0, "takes": 1.05, "mends": 1.0},
	"fit": {"name": "Fit", "breath": 1.0, "power": 1.0, "pace": 1.0, "warm": 0.0, "takes": 1.0, "mends": 1.15},
	"strong": {"name": "Strong", "breath": 1.0, "power": 1.1, "pace": 1.0, "warm": 1.0, "takes": 0.9, "mends": 1.0},
	"heavy": {"name": "Heavy", "breath": 0.9, "power": 1.05, "pace": 0.97, "warm": 5.0, "takes": 0.8, "mends": 1.0},
}

var people := {}
var mine := fresh()
var was := {}

static func fresh() -> Dictionary:
	var p := {}
	for k: String in STORES: p[k] = STORES[k][0]
	return p

func clear() -> void:
	people.clear()
	was.clear()
	mine = fresh()

func of(a: Actor) -> Dictionary:
	if main.hosting:
		if not people.has(a.id): people[a.id] = fresh()
		return people[a.id]
	return mine if a == main.me else fresh()

func type(a: Actor) -> Dictionary: return TYPES[a.body.type()] if a.body else TYPES.fit

## What one of a food holds
func holds(item: String) -> Dictionary:
	var d: Dictionary = Items.DATA.get(item, {})
	if d.has("nutrition"): return d.nutrition
	if FOODS.has(item): return FOODS[item]
	if not Items.FOOD.has(item): return {}
	var v: Array = Items.FOOD[item]      # a guess: little protein means a plant
	return {"fat": v[0] * 0.016, "salt": 5.0} if v[1] > v[0] * 0.04 else {"carbs": v[0] * 0.09, "fibre": 6.0, "c": 5.0}

func add(a: Actor, what: Dictionary) -> void:
	var p := of(a)
	for k: String in what:
		if p.has(k): p[k] = clampf(p[k] + what[k], 0.0, 100.0)

func ate(a: Actor, what: String) -> void:
	add(a, holds(what))
	if Items.FOOD.has(what): add(a, {"salt": Items.FOOD[what][1] * 0.06})      # there is a little in all meat

func low(p: Dictionary, what: String) -> float: return clampf(1.0 - p[what] / 15.0, 0.0, 1.0)      # 0 enough, 1 none at all

func stamina(a: Actor) -> float:
	var p := of(a)
	return type(a).breath * (1.0 - 0.2 * low(p, "carbs")) * (1.0 - 0.2 * low(p, "salt")) * (1.06 if p.carbs > 70.0 else 1.0)
func speed(a: Actor) -> float: return type(a).pace
func strength(a: Actor) -> float: return type(a).power * (1.0 - 0.12 * low(of(a), "d")) * (1.0 - 0.1 * low(of(a), "salt"))
func warm(a: Actor) -> float: return type(a).warm
func mends(a: Actor) -> float: return type(a).mends * (1.0 - 0.5 * low(of(a), "c")) * (1.0 - 0.25 * low(of(a), "d"))
func takes(a: Actor, kind: String) -> float:
	var n: float = type(a).takes
	if kind in ["fall", "charge", "stomp"]: n *= 1.0 + 0.25 * low(of(a), "d")      # brittle bones
	return n

## Living on lean meat alone: the body cannot use it (rabbit starvation)
func wastes(p: Dictionary) -> bool: return p.carbs < 8.0 and p.fat < 12.0

func host_step(dt: float) -> void:
	var hunger: float = main.mod.rules.set_to.hunger
	for a: Actor in main.players():
		if a.dead: continue
		var p := of(a)
		var b := a.body
		b.hunger = hunger
		b.uses = 0.45 if wastes(p) else 0.85 if p.fibre < 8.0 else 1.0
		var asleep: bool = a.traits.has("sleep")
		for k: String in STORES: p[k] = maxf(0.0, p[k] - STORES[k][1] / main.DAY * dt * hunger * (0.6 if asleep else 1.6 if a.running and k in ["carbs", "salt"] else 1.0))
		if main.dark() < 0.2 and a.position.x < 200000.0 and main.mod.build.shelter(a.position).roof < 0.5: p.d = minf(100.0, p.d + dt * Body.PACE * 0.035 * (1.0 - 0.7 * main.mod.sky.rain))      # the sun
		b.energy = maxf(0.0, b.energy - cost(a, dt) * dt * Body.PACE * hunger)
		if p.c <= 0.0 and not main.mod.medical.of(a).ill.has("scurvy"): main.mod.medical.sicken(a, "scurvy", 0.2)

## Calories a second on top of what walking costs: a load, a slope, deep snow or water
func cost(a: Actor, dt: float) -> float:
	var h: float = main.island.height(a.position)
	var up: float = clampf((h - was.get(a.id, h)) / maxf(dt, 0.001), 0.0, 0.3)
	was[a.id] = h
	if not a.moving: return 0.0
	var load_kg: float = main.mod.craft.load_of(a)
	return load_kg * 0.02 * (1.8 if a.running else 1.0) + up * 6.0 + (0.8 if main.island.ground(a.position) in [Island.SHALLOW, Island.RIVER] else 0.0)

func stats(a: Actor) -> Variant: return of(a)
func stats_got(d: Variant) -> void: mine = d
func save_player(a: Actor) -> Variant: return of(a).duplicate()
func load_player(a: Actor, d: Variant) -> void: of(a).merge(d, true)
func revived(a: Actor) -> void:
	for k: String in STORES: of(a)[k] = maxf(of(a)[k], 25.0)

## For the HUD, as in Medical
func effects() -> Array:
	var p := of(main.me)
	var list := []
	for k: String in STORES:
		if p[k] < 15.0: list.append({"icon": {"salt": "salt", "fat": "fat", "c": "vitamin", "d": "vitamin"}.get(k, "stomach"), "name": "Low " + (STORES[k][2] if k in ["c", "d"] else STORES[k][2].to_lower()).replace("Vitamin", "vitamin"), "bad": low(p, k), "tip": [["down", LACK[k]]]})
	var b: Body = main.me.body
	if b.starving(): list.append({"icon": "stomach", "name": "Starving", "bad": 1.0})
	return list
