class_name Medical extends Module
## Injuries, blood, infection, illness, body heat, sleep and mind. The host works it out; each player only knows their own (stats).
## Badness goes from 0 to 1, everything else mostly from 0 to 100.

const Vitals := preload("res://scripts/vitals.gd")

const PARTS := ["head", "chest", "belly", "left_arm", "right_arm", "left_leg", "right_leg"]
const PART_NAMES := {"head": "head", "chest": "chest", "belly": "belly", "left_arm": "left arm", "right_arm": "right arm", "left_leg": "left leg", "right_leg": "right leg"}
const HIT := {"left_leg": 20, "right_leg": 20, "left_arm": 15, "right_arm": 15, "chest": 13, "belly": 10, "head": 7}      # how often a blow lands there

# bleed: blood lost a second when it is as bad as can be, heal: badness gone a second, dirt: how dirty it starts, open: can bleed and rot
const KINDS := {
	"bruise": {"name": "Bruise", "bleed": 0.0, "heal": 0.0020, "dirt": 0.0, "open": false},
	"cut": {"name": "Cut", "bleed": 0.42, "heal": 0.0012, "dirt": 0.0, "open": true},
	"bite": {"name": "Deep bite", "bleed": 0.46, "heal": 0.0009, "dirt": 0.30, "open": true},
	"puncture": {"name": "Puncture", "bleed": 0.50, "heal": 0.0010, "dirt": 0.15, "open": true},
	"fracture": {"name": "Fracture", "bleed": 0.0, "heal": 0.00040, "dirt": 0.0, "open": false},
	"burn": {"name": "Burn", "bleed": 0.0, "heal": 0.0009, "dirt": 0.05, "open": true},
	"frostbite": {"name": "Frostbite", "bleed": 0.0, "heal": 0.0008, "dirt": 0.05, "open": true},
	"concussion": {"name": "Concussion", "bleed": 0.0, "heal": 0.0014, "dirt": 0.0, "open": false},
}
# what kind of damage makes what kind of wound: [the usual one, the one a heavy blow makes]
const FROM := {
	"bite": ["bite", "bite"], "claw": ["cut", "cut"], "charge": ["bruise", "fracture"], "fall": ["bruise", "fracture"], "tail": ["bruise", "fracture"],
	"stomp": ["bruise", "fracture"], "blunt": ["bruise", "fracture"], "horn": ["puncture", "puncture"], "peck": ["puncture", "puncture"],
	"thorn": ["cut", "puncture"], "blade": ["cut", "cut"], "burn": ["burn", "burn"], "fire": ["burn", "burn"], "frost": ["frostbite", "frostbite"], "": ["bite", "bite"],
}
const INSIDE := ["blood", "hunger", "thirst", "food", "cold", "heat", "illness", "poison", "drown", "air", "smoke"]
const STAGES := ["Clean", "Inflamed", "Infected", "Blood poisoning"]
const STAGE_AT := [0.25, 0.5, 0.8]

# heal: badness gone a second, breath and power: what is left of them when it is worst, cap: most health lost to it, heat: degrees of fever
const ILLS := {
	"food_poisoning": {"name": "Food poisoning", "heal": 0.0040, "breath": 0.6, "power": 0.75, "cap": 30.0, "heat": 0.6, "water": 0.35},
	"parasites": {"name": "Parasites", "heal": -0.0003, "breath": 0.8, "power": 0.85, "cap": 15.0, "heat": 0.0, "energy": 0.9},
	"fever": {"name": "Fever", "heal": 0.0030, "breath": 0.7, "power": 0.8, "cap": 25.0, "heat": 1.8, "water": 0.15},
	"pneumonia": {"name": "Pneumonia", "heal": 0.0010, "breath": 0.4, "power": 0.7, "cap": 50.0, "heat": 1.4, "water": 0.08, "rest": true},
	"cave_lung": {"name": "Cave lung", "heal": 0.0010, "breath": 0.45, "power": 0.9, "cap": 30.0, "heat": 0.4},
	"marsh_fever": {"name": "Marsh fever", "heal": 0.0007, "breath": 0.7, "power": 0.75, "cap": 35.0, "heat": 2.4, "water": 0.15, "waves": true},
	"scurvy": {"name": "Scurvy", "heal": 0.0, "breath": 0.75, "power": 0.8, "cap": 25.0, "heat": 0.0},
	"poison": {"name": "Poison", "heal": 0.0110, "breath": 0.6, "power": 0.7, "cap": 45.0, "heat": 0.0, "harm": 0.75},
}

# What can be done about a wound without anything from the bag
const HANDS := {"press": "Apply pressure", "wash": "Wash", "set": "Set bone", "sear": "Cauterise", "unwrap": "Unwrap", "wrap": "Bind with fibre"}
const ADVICE := {
	"press": "Slows bleeding immediately. Repeat if needed.",
	"wash": "Use nearby water to clean the wound before closing it.",
	"set": "Straighten the bone before splinting. Doing this yourself costs 5 health.",
	"sear": "Stops bleeding at a fire. Costs 6 health and leaves a scar.",
	"unwrap": "Remove the dressing to clean or treat the wound.",
	"wrap": "Spend two fibre to slow bleeding. This rough wrap adds dirt.",
}
const MOVES := {"dress": "Dress", "close": "Suture", "splint": "Splint", "clean": "Clean", "germs": "Apply", "clot": "Apply", "bone": "Apply", "salve": "Apply"}
const ALONE := {"close": 0.45, "set": 0.45, "splint": 0.7, "dress": 0.85}      # how well it goes on yourself

# medicine: what one of it does. On a wound: dress, clean, close, splint, germs, clot, bone, salve (0 to 1). Taken: cure {illness: how much}, still (seconds without pain), calm, drowsy
const ITEMS := {
	"bandage": ["Bandage", {"dress": 0.6}, 0.05], "clean_bandage": ["Boiled bandage", {"dress": 1.0}, 0.05], "suture": ["Sinew suture", {"close": 1.0}, 0.02],
	"splint": ["Splint", {"splint": 1.0}, 0.5], "poultice": ["Healing poultice", {"dress": 0.7, "germs": 0.35, "clot": 0.6, "salve": 0.7}, 0.1],
	"bone_poultice": ["Bone poultice", {"bone": 1.0, "salve": 0.6}, 0.1], "salve": ["Burn salve", {"salve": 1.0, "clean": 0.4, "germs": 0.2}, 0.1],
	"fever_tea": ["Fever tea", {"cure": {"fever": 0.6, "marsh_fever": 0.5}, "still": 150.0}, 0.3], "chest_tea": ["Chest tea", {"cure": {"pneumonia": 0.45, "cave_lung": 0.5}}, 0.3],
	"gut_tea": ["Gut tea", {"cure": {"food_poisoning": 0.6, "parasites": 0.7}}, 0.3], "sleep_tea": ["Sleep tea", {"calm": 35.0, "drowsy": 40.0}, 0.3],
	"charcoal": ["Charcoal", {"cure": {"poison": 0.6, "food_poisoning": 0.3}}, 0.1],
}
# Items of other modules, when they exist
const ALSO_HEALS := {"honey": {"clean": 0.6, "germs": 0.3, "salve": 0.4}, "herb": {"germs": 0.3, "clean": 0.2, "salve": 0.3}, "dried_herb": {"germs": 0.2, "cure": {"fever": 0.2}}}
# [name, what it looks like before anybody tried it, medicine, where it grows and how thickly]. Two pairs look the same and one of each is poisonous
const HERBS := {
	"herb_yarrow": ["Caloda", "White-topped herb", {"clot": 0.6, "clean": 0.3}, {"plains": 0.006, "alpine": 0.008}],
	"herb_hemlock": ["Silvianthemum", "White-topped herb", {"poison": 0.55}, {"plains": 0.004, "swamp": 0.012, "river": 0.010}],
	"herb_plantain": ["Leefructus", "Broad-leaved herb", {"salve": 0.5, "germs": 0.15}, {"plains": 0.009, "beach": 0.003, "forest": 0.003}],
	"herb_marigold": ["Dakotanthus", "Orange-flowered herb", {"germs": 0.45, "clean": 0.3}, {"plains": 0.005, "alpine": 0.006, "badlands": 0.003}],
	"herb_sorrel": ["Vitiphyllum", "Red-stemmed herb", {"cure": {"scurvy": 0.4}, "c": 45.0}, {"plains": 0.004, "forest": 0.006, "snow": 0.007}],
	"herb_valerian": ["Chloranthistemon", "Pink-topped herb", {"calm": 20.0, "drowsy": 20.0, "still": 40.0}, {"forest": 0.005, "swamp": 0.008, "hot_springs": 0.010}],
	"herb_comfrey": ["Bertilanthus", "Purple-belled herb", {"bone": 0.6, "salve": 0.4}, {"forest": 0.006, "river": 0.012, "bamboo": 0.004}],
	"herb_foxglove": ["Scandianthus", "Purple-belled herb", {"poison": 0.7}, {"forest": 0.005, "redwood": 0.006, "alpine": 0.004}],
	"herb_mint": ["Celastrophyllum", "Tooth-leaved herb", {"cure": {"food_poisoning": 0.35}, "calm": 6.0}, {"river": 0.020, "swamp": 0.012, "forest": 0.003}],
	"herb_wormwood": ["Drewria", "Silver herb", {"cure": {"parasites": 0.45, "marsh_fever": 0.3}}, {"badlands": 0.010, "salt": 0.003, "plains": 0.003}],
	"herb_lungwort": ["Hausmannia", "Spotted herb", {"cure": {"pneumonia": 0.25, "cave_lung": 0.3}}, {"forest": 0.005, "redwood": 0.010, "bamboo": 0.006}],
	"herb_moss": ["Bog moss", "Pale moss", {"dress": 0.45, "clean": 0.2}, {"swamp": 0.030, "redwood": 0.010, "snow": 0.004, "mangrove": 0.008}],
	"herb_willow": ["Sapindopsis", "Grey-barked shrub", {"cure": {"fever": 0.35}, "still": 120.0}, {"river": 0.018, "swamp": 0.012, "snow": 0.003}],
}
const TWO_HANDS := ["axe", "spear", "pick", "pickaxe", "bow", "maul", "saw"]
const RUSH := 8.0              # how much faster time goes while everybody sleeps

var people := {}               # host: network number -> everything about that body
var mine := fresh()            # this computer's player
var rng := RandomNumberGenerator.new()
var rush := 1.0                # how fast time goes now; everybody knows it
var sight_layer := CanvasLayer.new()
var sight_mat := ShaderMaterial.new()
var last_blow := [0, 0, 0]     # who was hit, in which frame, which wound that made
var pull := 0.0                # a second for the slow, chancy things

static func fresh() -> Dictionary:
	return {"wounds": [], "next": 1, "blood": 100.0, "core": 37.0, "feel": 20.0, "wet": 0.0, "tired": 10.0, "calm": 80.0, "ill": {}, "sleep": 0, "good": 1.0, "faint": 0.0, "still": 0.0, "damp": 0.0, "marks": [], "known": [], "adapt": Vitals.fresh(), "sun": 0.0}

func _ready() -> void:
	rng.randomize()
	for k: String in ITEMS: Items.add(k, ITEMS[k][0], {"medicine": ITEMS[k][1], "weight": ITEMS[k][2]})
	for k: String in HERBS:
		Items.add(k, HERBS[k][1], {"medicine": HERBS[k][2], "weight": 0.05, "tags": ["herb"]})
		Items.THINGS[k] = {"left": 2, "gives": k, "back": 420.0, "say": "Pick herb", "biomes": HERBS[k][3], "picture": func(t: Thing) -> String: return k if t.left > 0 else "herb_cut"}
	for r: Array in [
		["bandage", {"fibre": 3}, {}], ["clean_bandage", {"bandage": 1}, {"at": "campfire"}], ["suture", {"fibre": 2, "raw_meat": 1}, {"makes": 2}],
		["splint", {"stick": 2, "fibre": 2}, {}], ["poultice", {"herb_yarrow": 1, "herb_plantain": 1, "fibre": 1}, {}], ["bone_poultice", {"herb_comfrey": 2, "herb_moss": 1}, {}],
		["salve", {"herb_plantain": 2, "herb_marigold": 1}, {}], ["fever_tea", {"herb_willow": 2, "herb_mint": 1}, {"at": "campfire"}],
		["chest_tea", {"herb_lungwort": 2, "herb_mint": 1}, {"at": "campfire"}], ["gut_tea", {"herb_wormwood": 1, "herb_mint": 2}, {"at": "campfire"}],
		["sleep_tea", {"herb_valerian": 2}, {"at": "campfire"}], ["charcoal", {"wood": 1}, {"at": "campfire", "makes": 2}],
	]:
		r[2].group = "Medicine"
		Items.recipe(r[0], r[1], r[2])
		Items.RECIPE_NOTE.get_or_add(r[0], "")
	sight_mat.shader = load("res://art/sight.gdshader")
	var pane := ColorRect.new()
	pane.material = sight_mat
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	sight_layer.add_child(pane)
	sight_layer.visible = false
	add_child(sight_layer)

func begin() -> void:
	main.hud.add_screen("health", {"title": "Health", "key": KEY_H, "build": func() -> Control: return HealthScreen.new(main), "refresh": func(c: Control) -> void: c.refresh()})
	# others may have added items with the same names since; what heals is decided here
	for k: String in ITEMS: Items.DATA[k]["medicine"] = ITEMS[k][1]
	for k: String in ALSO_HEALS:
		if Items.NAMES.has(k): Items.DATA.get_or_add(k, {})["medicine"] = ALSO_HEALS[k]
	if Items.NAMES.has("sinew"): Items.RECIPES["suture"] = {"sinew": 1}
	_name_herbs()

func clear() -> void:
	people.clear()
	mine = fresh()
	rush = 1.0
	Engine.time_scale = 1.0
	sight_layer.visible = false
	_name_herbs()

# ------------------------------------------------------------ for the other modules
## Everything about a body. On a friend's computer only their own is known.
func of(a: Actor) -> Dictionary:
	if main.hosting:
		if not people.has(a.id): people[a.id] = fresh()
		return people[a.id]
	return mine if a == main.me else fresh()

## Host: gives a player an injury. how bad: 0 to 1
func wound(a: Actor, kind: String, part: String, bad: float, dirty := 0.2, scaled := false) -> void:
	# Direct wounds and attacks still need Injury. Falls, fire and other
	# environmental damage arrive via Rules with that multiplier already applied.
	if not scaled: bad *= main.mod.rules.set_to.injury
	if bad <= 0.0 or a.kind != "player" or a.dead or not KINDS.has(kind): return
	if not PART_NAMES.has(part): part = any_part()
	var p := of(a)
	var k: Dictionary = KINDS[kind]
	dirty += (p.adapt.mud + p.adapt.grime) * 0.12
	if k.bleed > 0.0: p.adapt.blood = maxf(p.adapt.blood, minf(bad, 1.0))
	bad = clampf(bad, 0.05, 1.0)
	if last_blow[0] == a.id and last_blow[1] == Engine.get_process_frames() and last_blow[2] > 0:      # main.harm made a wound just now and somebody knows better what it is
		var id: int = last_blow[2]
		last_blow[2] = 0
		for w: Dictionary in p.wounds:
			if w.id != id: continue
			w.merge({"kind": kind, "part": part, "bad": maxf(bad, w.bad), "worst": maxf(bad, w.bad), "bleed": k.bleed * maxf(bad, w.bad), "dirt": clampf(k.dirt + dirty * float(k.open), 0.0, 1.0)}, true)
			w.back = w.back and part in ["chest", "belly"] and k.open
			_seen(a, p)
			return
	for w: Dictionary in p.wounds:      # the same again makes it worse; that also keeps the list short
		if w.part == part and w.kind == kind and (not k.open or w.bad < 0.2 or p.wounds.size() > 11):
			w.bad = minf(1.0, w.bad + bad * 0.7)
			w.worst = maxf(w.worst, w.bad)
			w.bleed = maxf(w.bleed, k.bleed * w.bad)
			w.closed = false
			_seen(a, p)
			return
	var back := part in ["chest", "belly"] and kind in ["bite", "cut", "puncture"] and rng.randf() < 0.4
	p.wounds.append({"id": p.next, "kind": kind, "part": part, "back": back, "bad": bad, "worst": bad, "bleed": k.bleed * bad, "dirt": clampf(k.dirt + dirty * float(k.open), 0.0, 1.0),
		"germs": 0.0, "dress": 0.0, "age": 0.0, "closed": false, "splint": 0.0, "set": false, "bone": 0.0, "salve": 0.0})
	p.next += 1
	main.tell(a.id, "note", title(p.wounds[-1]))
	if k.bleed > 0.0 and bad > 0.25: main.mod.fx.everywhere("mark", "blood", a.position, Vector2.RIGHT, bad)
	_seen(a, p)

## Host: makes a player ill
func sicken(a: Actor, name: String, bad: float) -> void:
	if not ILLS.has(name) or bad <= 0.0: return
	var p := of(a)
	if not p.ill.has(name): main.tell(a.id, "note", ILLS[name].name)
	p.ill[name] = clampf(p.ill.get(name, 0.0) + bad, 0.0, 1.0)

func warmth(a: Actor) -> float: return of(a).core

func awake(a: Actor) -> bool: return not (a.traits.has("faint") or a.traits.has("sleep") or a.traits.has("down") or a.dead)

## Host: unconscious for some seconds
func knock(a: Actor, seconds: float) -> void:
	var p := of(a)
	p.faint = maxf(p.faint, seconds)
	p.sleep = 0
	a.moving = false
	a.running = false
	_seen(a, p)

## Host. good: how well one sleeps there, 1 on bare ground, 1.5 in a good bed
func sleep(a: Actor, good := 1.0) -> void:
	var p := of(a)
	p.sleep = 2 if p.tired > 15.0 or main.dark() > 0.5 else 1
	p.good = good
	a.moving = false
	a.running = false
	_seen(a, p)

func wake(a: Actor) -> void:
	var p := of(a)
	if p.sleep == 0: return
	p.sleep = 0
	_seen(a, p)

## What this player's eyes do to them. The medical module draws it itself
func sight(a: Actor) -> Dictionary:
	var p := of(a)
	var blur := 0.0
	for w: Dictionary in p.wounds:
		if w.kind == "concussion": blur += w.bad * 1.1
	blur += clampf((p.tired - 80.0) / 40.0, 0.0, 0.5) + clampf((34.5 - p.core) / 5.0, 0.0, 0.6) + clampf((55.0 - p.blood) / 50.0, 0.0, 0.5)
	for i: String in p.ill: blur += p.ill[i] * (0.8 if i == "poison" else 0.25 if ILLS[i].heat > 1.0 else 0.0)
	var eye := 0.0
	for m: Array in p.marks:
		if m[1] == "eye": eye = -1.0 if m[2] == 0 else 1.0
	var out: bool = p.faint > 0.0 or a.traits.has("down")
	return {"blur": clampf(blur, 0.0, 1.0), "dark": 0.93 if out else 0.8 if p.sleep == 2 else 0.0, "pale": clampf((70.0 - p.blood) / 60.0, 0.0, 0.8), "cold": clampf((36.0 - p.core) / 3.0, 0.0, 1.0), "eye": eye}

static func title(w: Dictionary) -> String:
	return "%s, %s" % [KINDS[w.kind].name, "back" if w.back else PART_NAMES[w.part]]

static func stage(w: Dictionary) -> int:
	return 3 if w.germs >= STAGE_AT[2] else 2 if w.germs >= STAGE_AT[1] else 1 if w.germs >= STAGE_AT[0] else 0

func any_part() -> String:
	var n := rng.randi() % 100
	for k: String in HIT:
		n -= HIT[k]
		if n < 0: return k
	return "chest"

## The most health somebody can have with these wounds
func most_hp(p: Dictionary) -> float:
	var hurt := 0.0
	for w: Dictionary in p.wounds: hurt += w.bad * (8.0 if w.kind == "bruise" else 24.0) + w.germs * 10.0
	hurt = minf(hurt, 55.0) + (100.0 - p.blood) * 0.45 + maxf(0.0, 35.0 - p.core) * 8.0
	for i: String in p.ill: hurt += p.ill[i] * ILLS[i].cap
	return clampf(100.0 - hurt, 12.0, 100.0)

# ------------------------------------------------------------ what the injuries do
func _on(p: Dictionary, parts: Array) -> float:      # how bad some parts are together, 0 to about 1.5
	var n := 0.0
	for w: Dictionary in p.wounds:
		if w.part in parts: n += w.bad * (0.4 if w.kind == "bruise" else 1.35 if w.kind == "fracture" else 1.0) * (1.0 - 0.6 * w.splint)
	return n * (0.5 if p.still > 0.0 else 1.0)

func _marked(p: Dictionary, what: String) -> bool: return p.marks.any(func(m: Array) -> bool: return m[1] == what)

func speed(a: Actor) -> float:
	return movement(of(a))

## The health screen can ask the same calculation for the active penalties.
func movement(p: Dictionary, reasons: Variant = null) -> float:
	var leg_loss := 0.7 * clampf(_on(p, ["left_leg", "right_leg"]), 0.0, 1.0)
	var n := 1.0 - leg_loss
	if reasons != null and leg_loss >= 0.005: reasons.append("Leg injury −%d%%" % roundi(leg_loss * 100.0))
	if _marked(p, "limp"):
		n *= 0.92
		if reasons != null: reasons.append("Limp −8%")
	if p.core < 35.0:
		n *= 0.85
		if reasons != null: reasons.append("Cold −15%")
	if p.tired > 92.0:
		n *= 0.88
		if reasons != null: reasons.append("Exhaustion −12%")
	if p.blood < 60.0:
		n *= 0.85
		if reasons != null: reasons.append("Blood loss −15%")
	var stiff := Vitals.sore(p.adapt, ["left_leg", "right_leg"])
	if reasons != null and stiff > 0.35: reasons.append("Sore legs −%d%%" % roundi(stiff * 10.0))
	return maxf(0.28, n * (1.0 + Vitals.legs(p.adapt) * 0.07) * (1.0 - 0.10 * stiff))

func stamina(a: Actor) -> float:
	var p := of(a)
	var n := 1.0 - 0.5 * clampf(_on(p, ["chest", "belly"]), 0.0, 1.0)
	n *= clampf(0.3 + p.blood / 120.0, 0.4, 1.0) * (1.0 - clampf((p.tired - 60.0) / 100.0, 0.0, 0.4))
	if p.calm < 30.0: n *= 0.88
	for i: String in p.ill: n *= lerpf(1.0, ILLS[i].breath, p.ill[i])
	return n * (1.0 + Vitals.legs(p.adapt) * 0.15) * (1.0 - 0.12 * Vitals.sore(p.adapt, Vitals.LIMBS))

static func two_hands(a: Actor) -> bool:
	return a.hold in TWO_HANDS or Items.DATA.get(a.hold, {}).get("hands", 1) == 2

func strength(a: Actor) -> float:
	var p := of(a)
	var both := two_hands(a)
	var lead := Vitals.arm(p.adapt)
	var off := "right_arm" if p.adapt.left else "left_arm"
	var loss := _on(p, [lead]) * (0.75 if both else 0.55) + _on(p, [off]) * (0.75 if both else 0.14)
	var trained: float = lerpf(p.adapt.limbs[lead], p.adapt.limbs[off], 0.5 if both else 0.0)
	var n := (1.0 - minf(loss, 0.75)) * (1.0 + 0.18 * trained) * (1.0 - 0.15 * Vitals.sore(p.adapt, [lead, off] if both else [lead]))
	for m: Array in p.marks:
		if m[1] == "finger" and (m[0] == lead or both): n *= 0.94
	if p.tired > 85.0: n *= 0.9
	if p.adapt.aftercare > 0.0: n *= 0.8
	for i: String in p.ill: n *= lerpf(1.0, ILLS[i].power, p.ill[i])
	return maxf(0.2, n)

func can_act(a: Actor) -> bool: return not (a.traits.has("faint") or a.traits.has("sleep"))
func can_move(a: Actor) -> bool: return not (a.traits.has("faint") or a.traits.has("sleep") or a.traits.has("sit"))

func hurt_player(a: Actor, n: float, how: Dictionary) -> float:
	var kind: String = how.get("kind", "")
	if kind in INSIDE or n <= 0.0: return n
	var p := of(a)
	if p.sleep > 0: wake(a)
	if n < 1.5: return n
	n *= main.mod.nutrition.takes(a, kind)
	var part: String = how.get("part", "")
	if not PART_NAMES.has(part): part = any_part()
	var heavy := n >= 16.0 and rng.randf() < n / 45.0
	var what: String = FROM.get(kind, FROM[""])[1 if heavy else 0]
	if KINDS.has(how.get("wound", "")): what = how.wound
	if part == "head" and what in ["bruise", "fracture"] and n >= 9.0: what = "concussion"
	var before: int = p.next
	last_blow = [0, 0, 0]
	wound(a, what, part, n / 40.0 * rng.randf_range(0.75, 1.3), how.get("dirt", 0.2), not Rules.attack(how))
	if p.next > before: last_blow = [a.id, Engine.get_process_frames(), before]
	p.calm = maxf(0.0, p.calm - n * 0.6)
	if n > 30.0 and rng.randf() < 0.5: knock(a, 6.0)
	return n

func revived(a: Actor) -> void:      # the marks stay
	var old := of(a)
	var p := fresh()
	p.marks = old.marks
	p.known = old.known
	p.adapt = old.adapt
	p.adapt.aftercare = 0.0
	p.adapt.blood = 0.0
	p.tired = minf(old.tired, 30.0)
	people[a.id] = p
	_seen(a, p)

func died(a: Actor) -> void:
	if a.kind != "player": return
	of(a).sleep = 0
	of(a).faint = 0.0
	_seen(a, of(a))

# ------------------------------------------------------------ treatment
## How well a treats: better with practice, and most things are better done by somebody else
func care(a: Actor, on: Actor, step: String) -> float:
	return clampf((1.0 if a != on else ALONE.get(step, 1.0)) * (0.85 + 0.35 * main.mod.craft.skill(a, "healing")), 0.2, 1.2)

## Everything a can do about a wound now: [what, words, why not]. what is a word of HANDS or an item. Works on every computer
func options(a: Actor, on: Actor, w: Dictionary, known: Array) -> Array:
	var list := []
	var k: Dictionary = KINDS[w.kind]
	if w.bleed > 0.01: list.append(["press", HANDS.press, ""])
	if w.dress > 0.0 and (w.age > 300.0 or w.dirt > 0.18 or w.germs > 0.05): list.append(["unwrap", HANDS.unwrap, ""])
	if w.bleed > 0.02 and w.dress <= 0.0: list.append(["wrap", HANDS.wrap, "" if a.bag.get("fibre", 0) >= 2 else "Needs 2 fibre"])
	if k.open and w.dirt > 0.08 and w.dress <= 0.0: list.append(["wash", HANDS.wash, "" if main.island.can_drink(a.position) else "Needs water"])
	if w.kind == "fracture" and not w.set: list.append(["set", HANDS.set, ""])
	if w.kind == "fracture" and w.splint <= 0.0 and a.bag.get("splint", 0) <= 0: list.append(["splint", "Splint", "Needs a splint"])
	if k.open and w.kind != "burn" and (w.bleed > 0.03 or stage(w) > 0): list.append(["sear", HANDS.sear, "" if near_fire(a.position) else "Needs a fire"])
	for i: String in Items.ORDER:
		if a.bag.get(i, 0) <= 0: continue
		var m: Dictionary = Items.DATA.get(i, {}).get("medicine", {})
		if m.is_empty(): continue
		if HERBS.has(i) and not known.has(i): list.append([i, "Try " + Items.NAMES[i].to_lower(), ""])
		elif helps(m, w):
			var step: String = MOVES.keys().filter(func(s: String) -> bool: return m.has(s))[0]
			list.append([i, "%s (%s)" % [MOVES[step], Items.NAMES[i].to_lower()], "Needs a friend" if step == "close" and a == on and (w.back or w.part == "head") else ""])
	return list

func helps(m: Dictionary, w: Dictionary) -> bool:
	var k: Dictionary = KINDS[w.kind]
	return m.has("dress") and k.open and (w.dress <= 0.0 or w.age > 300.0) \
		or m.has("close") and w.kind in ["cut", "bite", "puncture"] and not w.closed and w.worst > 0.25 \
		or m.has("splint") and w.kind == "fracture" and w.splint <= 0.0 or m.has("bone") and w.kind == "fracture" and w.bone <= 0.0 \
		or k.open and w.dress <= 0.0 and (m.has("clean") and w.dirt > 0.08 or m.has("germs") and w.germs > 0.05 or m.has("clot") and w.bleed > 0.02) \
		or m.has("salve") and w.salve <= 0.0 and w.kind in ["burn", "bruise", "frostbite", "cut"] and w.dress <= 0.0

## Can it be swallowed? An unknown herb always can
func can_take(a: Actor, item: String) -> bool:
	var m: Dictionary = Items.DATA.get(item, {}).get("medicine", {})
	return HERBS.has(item) and not of(a).known.has(item) or ["cure", "still", "calm", "drowsy", "poison"].any(func(k: String) -> bool: return m.has(k))

## Preserve the discovery of unknown herbs. Only identify a remedy after
## the player has learned its properties.
func remedies(a: Actor, illness: String) -> Array:
	var choices := []
	for i: String in Items.ORDER:
		if a.bag.get(i, 0) <= 0 or HERBS.has(i) and not of(a).known.has(i): continue
		var cures: Dictionary = Items.DATA.get(i, {}).get("medicine", {}).get("cure", {})
		if cures.has(illness): choices.append(i)
	return choices

func near_fire(p: Vector2) -> bool: return main.fires.values().any(func(f: Thing) -> bool: return f.fuel > 0.0 and f.position.distance_to(p) < 80.0) or main.mod.build.fire_near(p, 80.0) != Vector2.INF

## Host: does something about an injury or illness. item: something from the bag of a, or a word of HANDS. where: a part, or the number of one wound.
## Without a wound it helps, the medicine is swallowed.
func treat(a: Actor, on: Actor, item: String, where: Variant = "") -> bool:
	if a.busy > 0.0 or on.dead or a.position.distance_to(on.position) > 90.0: return false
	var p := of(on)
	var hands := HANDS.has(item)
	if not hands and (a.bag.get(item, 0) <= 0 or not Items.DATA.get(item, {}).has("medicine")): return false
	var w := {}
	for o: Dictionary in p.wounds:
		if where is int and o.id != where or where is String and where != "" and o.part != where: continue
		var can := options(a, on, o, of(a).known).filter(func(c: Array) -> bool: return c[0] == item and c[2] == "")
		if not can.is_empty() and (w.is_empty() or o.bad + o.bleed > w.bad + w.bleed): w = o
	if w.is_empty() and (hands or where is int or not can_take(a, item)): return false
	if hands:
		a.busy = 0.8
		match item:
			"press": w.bleed *= 0.45
			"unwrap": w.dress = 0.0
			"wrap":
				main.give(a, "fibre", -2)
				w.dress = 0.25
				w.age = 0.0
				w.bleed *= 0.32
				w.dirt = minf(1.0, w.dirt + 0.15)
			"wash":
				w.dirt *= 0.45
				main.mod.sound.everywhere("splash", on.position, 1.2, 0.5)
			"set":
				w.set = care(a, on, "set") >= 0.7 or rng.randf() < 0.5
				p.calm -= 8.0
				if a == on: main.harm(on, 5.0, true, {"kind": "blood"})
			"sear":
				w.bleed = 0.0
				w.dirt = 0.0
				w.germs *= 0.35
				w.bad = minf(1.0, w.bad + 0.08)
				w.closed = true
				w.worst = maxf(w.worst, 0.6)      # always leaves a scar
				p.calm -= 15.0
				main.harm(on, 6.0, true, {"kind": "blood"})
				main.mod.sound.everywhere("sizzle", on.position, 1.2, 0.6)
	else:
		a.busy = 0.6
		main.give(a, item, -1)
		var m: Dictionary = Items.DATA[item].medicine
		if not w.is_empty(): _put_on(a, on, w, m)
		if w.is_empty() or m.has("poison"): _swallow(p, on, m, 1.0 if w.is_empty() else 0.4)
		if w.is_empty() and item.ends_with("_tea"): main.mod.sound.everywhere("drink", on.position)
		if HERBS.has(item):
			for one: Actor in [a, on]:
				if of(one).known.has(item): continue
				of(one).known.append(item)
				main.tell(one.id, "medical_learnt", item)
	main.mod.craft.learn(a, "healing", 1.0 if a == on else 1.5)
	_seen(on, p)
	main.tell_stats(on)
	if on != a: main.tell_stats(a)
	return true

func _put_on(a: Actor, on: Actor, w: Dictionary, m: Dictionary) -> void:
	for s: String in m:
		if not MOVES.has(s): continue
		var n: float = m[s] * care(a, on, s)
		match s:
			"dress":
				w.dress = n
				w.age = 0.0
				w.bleed *= 1.0 - 0.8 * clampf(n, 0.0, 1.0)
			"clean": w.dirt = maxf(0.0, w.dirt - n)
			"germs": w.germs = maxf(0.0, w.germs - n)
			"clot": w.bleed *= 1.0 - clampf(n, 0.0, 1.0)
			"close":
				w.closed = n >= 0.4 or rng.randf() < 0.6
				if w.closed: w.bleed = 0.0
				w.germs = clampf(w.germs + w.dirt * 0.25, 0.0, 1.0)      # closing a dirty wound locks the dirt in
				of(on).calm -= 6.0
			"splint": w.splint = clampf(n, 0.0, 1.0)
			"bone": w.bone = n
			"salve": w.salve = n

func _swallow(p: Dictionary, on: Actor, m: Dictionary, part: float) -> void:
	for i: String in m.get("cure", {}):
		if p.ill.has(i):
			p.ill[i] -= m.cure[i] * part
			if p.ill[i] <= 0.02: p.ill.erase(i)
	p.still = maxf(p.still, m.get("still", 0.0) * part)
	p.calm = clampf(p.calm + m.get("calm", 0.0) * part, 0.0, 100.0)
	p.tired = clampf(p.tired + m.get("drowsy", 0.0) * part, 0.0, 100.0)
	if m.has("c"): main.mod.nutrition.add(on, {"c": m.c * part})
	if m.has("poison"): sicken(on, "poison", m.poison * part)

# ------------------------------------------------------------ messages and keys
func asked(a: Actor, what: String, d: Variant) -> bool:
	match what:
		"medical_care":
			if d is String and not a.dead and main.can_act(a) and a.busy <= 0.0: _care(a, d)
		"medical_treat":      # [who, what, which wound or -1]
			if not (d is Array and d.size() == 3 and d[0] is int and d[1] is String and d[2] is int) or not main.can_act(a): return true
			var on: Actor = main.actors.get(d[0])
			if on and on.kind == "player": treat(a, on, d[1], d[2] if d[2] >= 0 else "nowhere")
		"medical_sleep":
			if of(a).sleep > 0: wake(a)
			elif of(a).faint <= 0.0 and main.can_act(a) and not a.traits.has("carrying"): sleep(a, comfort(a))
		"medical_wake": wake(a)
		_: return false
	return true

func _care(a: Actor, action: String) -> void:
	var p := of(a)
	match action:
		"left", "right": p.adapt.left = action == "left"
		"bathe":
			if not main.island.can_drink(a.position): return
			a.traits.erase("mud")
			a.remove_meta("mud")
			p.adapt.grime = 0.0
			p.adapt.mud = 0.0
			p.adapt.blood = 0.0
			p.wet = maxf(p.wet, 0.35)
		"beard": p.adapt.beard = 0.0
		"hair":
			if a.bag.get("knife", 0) <= 0 or p.adapt.hair < 1.0: return
			p.adapt.hair = 0.0
			main.mod.craft.worn_by_use(a, "knife")
		"rest":
			if p.sleep != 0: return
			p.good = comfort(a)
			p.sleep = 1
			a.moving = false
			a.running = false
		_: return
	a.busy = 0.4
	_seen(a, p)
	main.tell_stats(a)

func comfort(a: Actor) -> float:
	var s: Dictionary = main.mod.build.shelter(a.position, a.traits.get("storey", 0))
	var best: float = 0.85 + 0.25 * s.roof + 0.15 * s.walls + (0.15 if near_fire(a.position) else 0.0)
	for o: Dictionary in main.mod.objects.near(a.position, 60.0):
		if "bed" in o.kind: best += 0.35
	return best

func told(what: String, d: Variant) -> bool:
	match what:
		"medical_rush":
			rush = d
			Engine.time_scale = d
		"medical_herb": main.hud.note("+1 " + Items.NAMES[d])
		"medical_learnt":
			if not mine.known.has(d): mine.known.append(d)
			_name_herbs()
			main.hud.note("Learnt: " + Items.NAMES[d])
		_: return false
	return true

func press(code: Key) -> bool:
	if code != KEY_Z or main.me.dead: return false
	main.ask("medical_sleep")
	return true

func stats(a: Actor) -> Variant: return of(a)
func stats_got(d: Variant) -> void:
	var knew: int = mine.known.size()
	mine = d
	if mine.known.size() != knew: _name_herbs()

func world_for(_a: Actor) -> Variant: return rush
func world_got(d: Variant) -> void: told("medical_rush", d)

func save_player(a: Actor) -> Variant: return of(a).duplicate(true)
func load_player(a: Actor, d: Variant) -> void:
	var p := fresh()
	p.merge(d, true)
	p.adapt.merge(Vitals.fresh())
	people[a.id] = p
	if a == main.me: mine = p
	_seen(a, p)

## Every computer has one player, so the names of the herbs can simply be the ones that player knows
func _name_herbs() -> void:
	var p := of(main.me) if main.me else mine
	for h: String in HERBS: Items.NAMES[h] = HERBS[h][0 if p.known.has(h) else 1]

## A herb is picked under the name its finder knows
func use(a: Actor, r: Dictionary) -> bool:
	if r.do == "drink":      # river water is not always clean
		if rng.randf() < 0.03 * main.mod.rules.set_to.injury: sicken(a, "parasites" if rng.randf() < 0.5 else "food_poisoning", 0.35)
		return false
	if r.do != "gather" or not HERBS.has(main.island.things[r.id].kind): return false
	var t: Dictionary = main.island.things[r.id]
	a.body.effort(0.2)
	a.hand_action.item = t.kind
	main.give(a, t.kind)
	main.tell(a.id, "medical_herb", t.kind)
	main.tell_all("left", [r.id, t.left - 1, a.position, a.hand_action.action])
	if t.left <= 0: main.island.changed[r.id][1] = Items.THINGS[t.kind].back
	for m: Module in main.mod.values(): m.gathered(a, t)
	return true

func ate(a: Actor, what: String) -> void:
	if not what.begins_with("raw_") or main.mod.rules.set_to.injury <= 0.0: return
	if rng.randf() < 0.35: sicken(a, "food_poisoning", rng.randf_range(0.3, 0.7))
	elif rng.randf() < 0.25: sicken(a, "parasites", 0.3)

# ------------------------------------------------------------ time passes (host)
func host_step(dt: float) -> void:
	pull -= dt
	var chance := pull <= 0.0
	if chance: pull = 1.0
	for a: Actor in main.players():
		if a.dead: continue
		var p := of(a)
		_heat(a, p, dt)
		if a.dead: continue
		_wounds(a, p, dt)
		if a.dead: continue
		_ills(a, p, dt)
		if a.dead: continue
		_mind(a, p, dt)
		if chance: _luck(a, p)
		var most := most_hp(p)
		if a.hp > most: a.hp = maxf(most, a.hp - dt * 3.0)
	_time()

func host_tick() -> void:
	for a: Actor in main.players(): _seen(a, of(a))

## What the air does to somebody there, in degrees
func feels(a: Actor) -> float:
	return _feel(a, main.mod.build.shelter(a.position, a.traits.get("storey", 0)), main.mod.sky.weather_at(a.position))

func _feel(a: Actor, s: Dictionary, weather: Dictionary) -> float:
	var p := of(a)
	var at := a.position
	var sky: Weather = main.mod.sky
	var factor: float = main.mod.rules.set_to.weather
	var air := sky.temperature(at) if a == main.me else sky.temperature_in(at, weather)
	var t: float = 18.0 + (air + 3.0 - 18.0) * factor + s.warm
	t += clothes(a, "warm") * (1.0 - 0.6 * p.wet) + main.mod.nutrition.warm(a)
	for f: Thing in main.fires.values():
		var d := f.position.distance_to(at)
		if f.fuel > 0.0 and d < 170.0: t += 20.0 * (1.0 - d / 170.0)
	if t < 24.0: t -= weather.wind.length() * 7.0 * (1.0 - s.walls) * factor + p.wet * 9.0
	return t + (6.0 if a.running else 3.0 if a.moving else 0.0)

func clothes(a: Actor, what: String) -> float:
	var n := 0.0
	var on: Variant = a.traits.get("clothes", {})
	for i: Variant in on.values() if on is Dictionary else on if on is Array else []:
		var c: Variant = Items.DATA.get(str(i), {}).get("clothes")
		if c is Dictionary: n += c.get(what, 0.0)
	return n

func _heat(a: Actor, p: Dictionary, dt: float) -> void:
	var s: Dictionary = main.mod.build.shelter(a.position, a.traits.get("storey", 0))
	var sky: Weather = main.mod.sky
	var by_fire := near_fire(a.position)
	var weather := sky.weather_at(a.position)
	var rain: float = maxf(weather.rain, weather.snow * 0.35) * (1.0 - s.roof) * clampf(1.0 - clothes(a, "dry"), 0.1, 1.0) * main.mod.rules.set_to.weather
	var in_water: bool = main.island.ground(a.position) in [Island.SHALLOW, Island.RIVER] and not a.traits.has("boat")
	if in_water: p.wet = minf(1.0, p.wet + dt * 0.10)
	else:
		var drying := 0.045 if by_fire else 0.009 if rain <= 0.05 else 0.0
		p.wet = clampf(p.wet + dt * (0.02 * rain - drying), 0.0, 1.0)
	p.feel = _feel(a, s, weather)
	p.sun = 0.0 if World3.in_cave(a.position) else (1.0 - main.dark()) * (1.0 - s.roof) * (1.0 - 0.7 * weather.rain)
	var mud := 1.0 if a.moving and main.island.biome(a.position) in ["swamp", "marsh", "tar", "mangrove"] else rain * 0.35
	Vitals.step(a, p, dt, p.sun, mud, in_water, two_hands(a))
	var goal := 37.0
	var lower: float = 9.0 - 4.0 * p.adapt.cold
	var upper: float = 33.0 + 4.0 * p.adapt.heat
	if p.feel < lower: goal -= (lower - p.feel) * 0.24
	elif p.feel > upper: goal += (p.feel - upper) * 0.17
	for i: String in p.ill: goal += p.ill[i] * ILLS[i].heat * (0.5 + 0.5 * sin(main.clock * TAU * 3.0) if ILLS[i].get("waves", false) else 1.0)
	p.core = clampf(p.core + (goal - p.core) * dt / (45.0 if absf(goal - 37.0) < absf(p.core - 37.0) else 110.0), 25.0, 43.0)
	if p.core < 36.2: a.body.energy = maxf(0.0, a.body.energy - dt * 0.9 * a.body.hunger)
	if p.core > 38.4: a.body.water = maxf(0.0, a.body.water - dt * 0.25 * a.body.hunger)
	if p.core < 33.0: main.harm(a, dt * (33.0 - p.core) * 0.35, false, {"kind": "cold"})
	elif p.core > 40.0: main.harm(a, dt * (p.core - 40.0) * 0.7, false, {"kind": "heat"})

## How well this body mends, about 1
func mends(a: Actor, p: Dictionary) -> float:
	var b := a.body
	var n := 1.0 if b.energy > Body.HUNGRY else 0.4
	if b.protein <= 0.0: n *= 0.6
	if b.water < 20.0: n *= 0.7
	n *= [1.0, 1.5 * p.good, 2.3 * p.good][p.sleep]
	return n * main.mod.nutrition.mends(a) * (0.7 if p.core < 35.5 else 1.0)

func _wounds(a: Actor, p: Dictionary, dt: float) -> void:
	var heal := mends(a, p)
	var worst := 0
	for w: Dictionary in p.wounds.duplicate():
		var k: Dictionary = KINDS[w.kind]
		if w.bleed > 0.0:
			p.blood -= w.bleed * dt
			w.bleed *= exp(-dt / (55.0 if w.worst < 0.45 else 170.0) * (0.5 if a.running else 1.0))      # it stops by itself, a deep one slowly
			if w.bleed < 0.008: w.bleed = 0.0
		if w.dress > 0.0: w.age += dt
		if k.open:
			var fouled: bool = w.dress > 0.0 and w.age > 420.0
			if w.dress <= 0.0 and not w.closed: w.dirt = minf(1.0, w.dirt + dt * (0.0006 if a.moving else 0.0002))
			elif fouled: w.dirt = minf(1.0, w.dirt + dt * 0.0008)
			var grow: float = maxf(0.0, w.dirt - 0.18) * 0.0023 * (1.0 if w.dress <= 0.0 or fouled else 1.0 - 0.6 * w.dress) * main.mod.rules.set_to.injury
			if w.germs > 0.5: grow += 0.0006      # past this it no longer goes away by itself
			w.germs = clampf(w.germs + (grow - 0.00055 * heal) * dt, 0.0, 1.0)
		var st := stage(w)
		if st > w.get("told", 0): main.tell(a.id, "note", "%s: %s" % [STAGES[st], "back" if w.back else PART_NAMES[w.part]])
		w.told = st
		worst = maxi(worst, st)
		if st >= 2: continue      # an infected wound does not heal
		var n: float = heal * (1.0 + 0.4 * w.dress + 0.8 * w.salve + (0.6 if w.closed else 0.0))
		if w.kind == "fracture": n = heal * (0.45 + 0.5 * w.splint + 0.35 * float(w.set) + 0.6 * w.bone) * (0.35 if a.running and w.part.ends_with("leg") else 1.0)
		w.bad -= k.heal * n * dt
		if w.bad <= 0.0:
			p.wounds.erase(w)
			_leave_mark(a, p, w)
	if worst >= 2 and p.ill.get("fever", 0.0) < 0.35 * worst: p.ill["fever"] = minf(1.0, p.ill.get("fever", 0.0) + dt * 0.006)
	if worst == 3: main.harm(a, dt * 0.22, false, {"kind": "illness"})
	p.blood = clampf(p.blood + dt * 0.06 * clampf(heal, 0.3, 2.0) * float(a.body.water > 15.0), 0.0, 100.0)
	if p.blood < 30.0: main.harm(a, dt * (30.0 - p.blood) * 0.15, false, {"kind": "blood"})

func _leave_mark(a: Actor, p: Dictionary, w: Dictionary) -> void:
	var mark := ""
	if w.kind == "fracture" and w.part.ends_with("leg") and w.worst > 0.4 and (not w.set or w.splint <= 0.0): mark = "limp"
	elif w.part.ends_with("arm") and w.worst > 0.7 and w.kind in ["bite", "frostbite"] and rng.randf() < 0.6: mark = "finger"
	elif w.part == "head" and w.worst > 0.6 and w.kind in ["bite", "cut", "puncture"] and rng.randf() < 0.35: mark = "eye"
	elif KINDS[w.kind].open and w.worst >= (0.6 if w.closed else 0.35): mark = "scar"
	if mark == "" or p.marks.size() > 24: return
	p.marks.append([w.part, mark, rng.randi() % 2, main.days])
	main.tell(a.id, "note", {"limp": "The leg healed crooked", "finger": "Lost a finger", "eye": "Lost sight in one eye", "scar": "Scar, " + PART_NAMES[w.part]}[mark])

func _ills(a: Actor, p: Dictionary, dt: float) -> void:
	var well := mends(a, p)
	for i: String in p.ill.keys():
		var k: Dictionary = ILLS[i]
		var n: float = p.ill[i]
		var gone: float = k.heal * (well if k.heal > 0.0 else 1.0)
		if k.get("rest", false) and (p.core < 36.0 or p.sleep == 0 and p.wet > 0.3): gone = -0.0008
		if i == "cave_lung" and a.position.x > Island.deep: gone = 0.0
		if i == "scurvy": gone = 0.004 if main.mod.nutrition.of(a).c > 15.0 else -0.0004
		p.ill[i] = clampf(n - gone * dt, 0.0, 1.0)
		if p.ill[i] <= 0.0: p.ill.erase(i)
		a.body.water = maxf(0.0, a.body.water - dt * k.get("water", 0.0) * n * a.body.hunger)
		a.body.energy = maxf(0.0, a.body.energy - dt * k.get("energy", 0.0) * n * a.body.hunger)
		var hurt: float = k.get("harm", 0.25 if n > 0.92 else 0.0) * n
		if hurt > 0.0: main.harm(a, dt * hurt, false, {"kind": "poison" if i == "poison" else "illness"})

func _mind(a: Actor, p: Dictionary, dt: float) -> void:
	p.still = maxf(0.0, p.still - dt)
	if p.faint > 0.0:
		p.faint = maxf(0.0, p.faint - dt)
		p.tired = maxf(0.0, p.tired - dt * 0.2)
		return
	var night: float = main.dark() if a.position.x < Island.deep else 1.0
	var lit: bool = near_fire(a.position) or a.hold == "torch" or a.hold == "lamp"
	var company: bool = main.players().any(func(b: Actor) -> bool: return b != a and not b.dead and b.position.distance_to(a.position) < 260.0)
	var goal: float = 80.0 - (60.0 - 25.0 * p.adapt.nerve) * night * float(not lit) + (12.0 if lit and night > 0.3 else 0.0) + (12.0 if company else 0.0)
	for w: Dictionary in p.wounds: goal -= w.bad * 12.0 * float(p.still <= 0.0)
	if p.sleep == 2: goal = maxf(goal, 60.0)
	p.calm = clampf(p.calm + clampf(goal - p.calm, -1.0, 1.0) * dt * 0.25, 0.0, 100.0)
	match p.sleep:
		0: p.tired = minf(100.0, p.tired + dt * (0.18 if a.running else 0.105 if a.moving else 0.065) * main.mod.rules.set_to.hunger)
		1: p.tired = maxf(0.0, p.tired - dt * 0.20 * p.good)
		2:
			p.tired = maxf(0.0, p.tired - dt * 0.55 * p.good)
			if p.tired <= 0.0 and main.dark() < 0.4: wake(a)
			elif a.body.water < 8.0 or a.body.starving() or p.core < 34.0: wake(a)

## Things that happen or not, once a second
func _luck(a: Actor, p: Dictionary) -> void:
	var rule: float = main.mod.rules.set_to.injury
	if p.sleep == 2:
		var guard: Actor = main.mod.coop.watcher(a)
		if guard:
			for b: Actor in main.actors.values():      # the one who keeps watch wakes the other in time
				if b.kind != "player" and not b.dead and b.mind.get("prey", 0) in [a.id, guard.id] and b.position.distance_to(a.position) < 600.0:
					wake(a)
					main.tell(a.id, "note", guard.title + " wakes you")
					break
		elif p.calm < 45.0 and rng.randf() < 0.02 * (1.0 - p.calm / 45.0):
			p.calm = minf(100.0, p.calm + 12.0)
			wake(a)
			main.tell(a.id, "note", "Nightmare")
	if p.faint <= 0.0 and (p.blood < 48.0 and rng.randf() < (48.0 - p.blood) / 600.0 or p.core < 32.5 and rng.randf() < 0.02 or p.core > 40.6 and rng.randf() < 0.03 or p.tired >= 100.0 and rng.randf() < 0.01):
		knock(a, 14.0)
	if rule <= 0.0: return
	if p.feel < -4.0 and p.core < 35.8 and rng.randf() < 0.012 * clampf(-p.feel / 15.0, 0.3, 1.5): wound(a, "frostbite", ["left_arm", "right_arm", "left_leg", "right_leg"][rng.randi() % 4], 0.18, 0.0)
	p.damp = clampf(p.damp + (1.0 if p.core < 35.2 or p.wet > 0.6 and p.feel < 8.0 else -0.5), 0.0, 400.0)
	if p.damp > 70.0 and not p.ill.has("pneumonia") and rng.randf() < 0.004: sicken(a, "pneumonia", 0.35)
	if a.position.x > Island.deep:
		if not p.ill.has("cave_lung") and rng.randf() < 0.0007 * rule: sicken(a, "cave_lung", 0.3)
	elif main.island.has_method("biome") and str(main.island.call("biome", a.position)) in ["swamp", "marsh", "mangrove"]:
		if not p.ill.has("marsh_fever") and rng.randf() < 0.002 * rule * (0.3 if near_fire(a.position) else 1.0): sicken(a, "marsh_fever", 0.4)

## While everybody sleeps, time runs faster for all
func _time() -> void:
	var all: Array = main.players().filter(func(a: Actor) -> bool: return not a.dead)
	var sleeping: bool = not all.is_empty() and all.any(func(a: Actor) -> bool: return of(a).sleep == 2) and all.all(func(a: Actor) -> bool: return of(a).sleep == 2 or of(a).faint > 0.0)
	var want := RUSH if sleeping else 1.0
	if want != rush: main.tell_all("medical_rush", want)

# ------------------------------------------------------------ what everybody sees
func _seen(a: Actor, p: Dictionary) -> void:
	a.traits.body_look = Vitals.look(a, p)
	show(a, "beard", a.traits.body_look.beard)
	var worst := {}
	var bound := []
	var splints := []
	for w: Dictionary in p.wounds:
		if w.dress > 0.0 and not bound.has(w.part): bound.append(w.part)
		if w.splint > 0.0: splints.append(w.part)
		if w.dress <= 0.0 and w.bad > 0.12 and (not worst.has(w.part) or w.kind != "bruise"): worst[w.part] = w.kind
	show(a, "wounds", worst)
	show(a, "bandage", bound)
	show(a, "splint", splints)
	var limp := _on(p, ["left_leg", "right_leg"]) + (0.25 if _marked(p, "limp") else 0.0)
	show(a, "limp", snappedf(clampf(limp, 0.0, 1.0), 0.25))
	show(a, "wet", snappedf(p.wet, 0.25))
	show(a, "cold", p.core < 36.2)
	show(a, "pale", p.blood < 60.0)
	show(a, "bleeding", snappedf(clampf(p.wounds.reduce(func(n: float, w: Dictionary) -> float: return n + w.bleed, 0.0) * 3.0, 0.0, 1.0), 0.25))      # animals smell it
	show(a, "faint", p.faint > 0.0)
	show(a, "sleep", p.sleep == 2)
	show(a, "sit", p.sleep == 1)
	show(a, "scars", p.marks.map(func(m: Array) -> Array: return [m[0], m[1]]))

## A trait that is there only when there is something to see
static func show(a: Actor, what: String, v: Variant) -> void:
	if v: a.traits[what] = v
	else: a.traits.erase(what)

func step(dt: float) -> void:
	if main.me == null: return
	if not can_move(main.me) and not main.hud.typing() and not a_out() and [KEY_W, KEY_A, KEY_S, KEY_D].any(func(k: Key) -> bool: return main.down(k)):
		held += dt / Engine.time_scale
		if held > 0.25:
			held = -1.0
			main.ask("medical_wake")
	else: held = minf(0.0, held + dt)
	if DisplayServer.get_name() == "headless": return
	var s := sight(main.me)
	var fast := 1.0 - exp(-3.0 * dt / Engine.time_scale)
	for k: String in ["blur", "dark", "pale", "cold", "eye"]:
		seen[k] = lerpf(seen.get(k, 0.0), 0.0 if main.me.dead else s[k], fast)
		sight_mat.set_shader_parameter("side" if k == "eye" else k, seen[k])
	sight_layer.visible = seen.values().any(func(n: float) -> bool: return absf(n) > 0.015)

var held := 0.0
var seen := {}
func a_out() -> bool: return main.me.traits.has("faint") or main.me.traits.has("down") or main.me.dead

# ------------------------------------------------------------ for the HUD and the tooltips
## What is wrong with this computer's player: [{"icon", "name", "bad": 0..1, "tip": [[sign, words]]}]
func effects() -> Array:
	var p := of(main.me)
	var list := []
	var lost := 0.0
	var worst := 0.0
	var tips := []
	for w: Dictionary in p.wounds:
		lost += w.bleed
		worst = maxf(worst, w.bad)
		tips.append(["broken_bone" if w.kind == "fracture" else "infection" if stage(w) > 1 else "pain", title(w)])
	if not tips.is_empty(): list.append({"icon": "pain", "name": "Injured", "bad": worst, "tip": tips})
	if lost > 0.02: list.append({"icon": "bleeding", "name": "Bleeding", "bad": clampf(lost * 3.0, 0.2, 1.0)})
	if p.wounds.any(func(w: Dictionary) -> bool: return stage(w) > 0): list.append({"icon": "infection", "name": "Infection", "bad": p.wounds.map(func(w: Dictionary) -> float: return w.germs).max()})
	if p.blood < 75.0: list.append({"icon": "blood", "name": "Blood loss", "bad": 1.0 - p.blood / 100.0})
	for i: String in p.ill: list.append({"icon": "poison" if i == "poison" else "sick", "name": ILLS[i].name, "bad": p.ill[i]})
	if p.core < 36.2: list.append({"icon": "cold", "name": "Shivering" if p.core > 35.0 else "Hypothermia", "bad": clampf((37.0 - p.core) / 4.0, 0.0, 1.0), "tip": [["temperature", "%.1f °C" % p.core]]})
	elif p.core > 38.4: list.append({"icon": "heat", "name": "Overheating" if p.core < 40.0 else "Heatstroke", "bad": clampf((p.core - 37.5) / 3.5, 0.0, 1.0), "tip": [["temperature", "%.1f °C" % p.core]]})
	if p.wet > 0.25: list.append({"icon": "wet", "name": "Wet", "bad": p.wet})
	if p.tired > 65.0: list.append({"icon": "sleep", "name": "Tired" if p.tired < 90.0 else "Exhausted", "bad": p.tired / 100.0})
	if p.calm < 35.0: list.append({"icon": "fear", "name": "Afraid", "bad": 1.0 - p.calm / 50.0})
	var stiff := []
	for pair: Array in [["Arms", ["left_arm", "right_arm"], 15], ["Legs", ["left_leg", "right_leg"], 10]]:
		var n: float = Vitals.sore(p.adapt, pair[1])
		if n > 0.15: stiff.append(["down", "%s −%d%%" % [pair[0], ceili(n * pair[2])]])
	if not stiff.is_empty():
		var b: Body = main.me.body
		stiff.append(["up", "Growing stronger"] if b.energy >= Body.HUNGRY and b.protein > 15.0 else ["down", "Needs protein and energy"])
		list.append({"icon": "pain", "name": "Sore muscles", "bad": Vitals.sore(p.adapt, Vitals.LIMBS) * 0.6, "tip": stiff})
	if p.adapt.aftercare > 0.0: list.append({"icon": "blood", "name": "Recovering", "bad": p.adapt.aftercare / 60.0, "tip": [["down", "20%% less strength for %d s" % ceili(p.adapt.aftercare)]]})
	return list

const DOES := {"dress": "Dresses wounds", "close": "Closes wounds", "splint": "Holds a broken bone", "clean": "Cleans wounds", "germs": "Fights infection", "clot": "Slows bleeding", "bone": "Mends bones", "salve": "Soothes burns and bruises",
	"still": "Dulls pain", "calm": "Calms", "drowsy": "Makes sleepy", "poison": "Poisonous", "c": "Vitamin C"}

## What a medicine does, a line for each thing. Nothing for a herb this player has not tried
func does(item: String) -> PackedStringArray:
	var out := PackedStringArray()
	if HERBS.has(item) and not of(main.me).known.has(item): return out
	var m: Dictionary = Items.DATA.get(item, {}).get("medicine", {})
	for k: String in m:
		if DOES.has(k): out.append(DOES[k])
	for i: String in m.get("cure", {}): out.append("Against " + ILLS[i].name.to_lower())
	return out
