class_name Species extends RefCounted
## Every animal of the island. Distances in units (26 a metre), speeds in units a second, times in seconds, ages in days.

## temper: what it does about somebody it notices
##   "flee" runs, "stand" threatens and then charges or strikes, "hunt" hunts, "ambush" waits in the water, "thief" steals, "scavenge" follows blood
const ALL := {
	"fernback": {"name": "Fernback", "hp": 45.0, "pic": [3.9, 0.62, 1.6], "step": 0.15, "wide": 13.0, "mass": 2.0, "walk": 38.0, "run": 150.0, "temper": "flee", "eats": "plants",
		"group": [4, 6], "around": 14, "home": {"plains": 1.0, "meadow": 1.0, "forest": 1.0, "snow": 0.8, "swamp": 0.8, "volcano": 0.4, "beach": 1.0}, "awake": "day",
		"sees": 260.0, "hears": 230.0, "smells": 200.0, "shy": 120.0, "damage": 8.0, "reach": 34.0, "every": 1.8, "blow": "charge", "wound": "bruise",
		"loot": {"raw_meat": 3, "animal_fat": 1, "hide": 1, "sinew": 1, "bone": 2, "organs": 1}, "fights": true, "leaves": true, "print": "pad", "young": 2, "tame": {"food": ["berries"], "can": ["carry", "guard"], "load": 30.0}, "voice": 1.0},
	"duskrunner": {"name": "Duskrunner", "hp": 70.0, "pic": [3.7, 0.66, 1.6], "step": 0.115, "wide": 11.0, "mass": 2.0, "walk": 52.0, "run": 168.0, "temper": "hunt", "eats": "meat",
		"group": [2, 4], "around": 3, "home": {"plains": 0.8, "meadow": 1.0, "forest": 1.0, "snow": 0.0, "swamp": 0.5, "volcano": 0.4, "beach": 0.7}, "awake": "night",
		"sees": 190.0, "hears": 260.0, "smells": 420.0, "sees_dark": 380.0, "damage": 12.0, "reach": 34.0, "every": 1.4, "blow": "bite", "wound": "bite", "dirt": 0.35, "breath": 11.0,
		"hunts": ["fernback", "nestrobber", "bellower", "ashstrider"], "fire": 140.0, "names": true, "pack": true, "young": 3,
		"loot": {"raw_meat": 2, "hide": 1, "claw": 2, "sinew": 1, "bone": 1, "organs": 1}, "print": "toes", "tame": {"food": ["raw_meat"], "can": ["guard", "hunt", "track"], "egg": true}, "voice": 1.15},
	"thornwall": {"name": "Thornwall", "hp": 220.0, "pic": [6.6, 0.62, 1.6], "step": 0.085, "wide": 34.0, "mass": 9.0, "walk": 26.0, "run": 78.0, "temper": "stand", "eats": "plants",
		"group": [1, 3], "around": 3, "home": {"plains": 1.0, "meadow": 0.35}, "awake": "day", "sees": 170.0, "hears": 200.0, "smells": 160.0, "shy": 105.0, "damage": 30.0, "reach": 74.0, "every": 2.6, "windup": 0.35,
		"blow": "tail", "wound": "fracture", "parts": ["left_leg", "right_leg"], "push": 120.0, "armour": {"body": 0.25, "tail": 0.5, "head": 0.7, "leg": 0.9}, "fights": true, "roams": true,
		"loot": {"raw_meat": 6, "animal_fat": 3, "thick_hide": 3, "hide": 1, "bone": 4, "claw": 2, "sinew": 2, "organs": 1}, "print": "pad", "young": 1, "tame": {"food": ["berries", "fibre"], "can": ["carry", "guard"], "load": 90.0}, "voice": 0.6},
	"longshade": {"name": "Longshade", "hp": 900.0, "pic": [17.0, 0.68, 1.6], "step": 0.045, "wide": 44.0, "mass": 40.0, "walk": 36.0, "run": 72.0, "temper": "stand", "eats": "plants",
		"group": [1, 3], "around": 2, "home": {"plains": 0.7, "meadow": 0.5, "forest": 0.35, "swamp": 0.3}, "awake": "any", "sees": 330.0, "hears": 180.0, "smells": 150.0, "shy": 64.0, "damage": 45.0, "reach": 62.0, "every": 3.2, "windup": 0.5,
		"blow": "stomp", "wound": "fracture", "push": 160.0, "tramples": true, "roams": true, "calm": true,
		"loot": {"raw_meat": 18, "animal_fat": 6, "hide": 6, "bone": 10, "sinew": 5, "organs": 2}, "print": "pad", "young": 1, "voice": 0.35},
	"tidejaw": {"name": "Tidejaw", "hp": 150.0, "pic": [6.4, 0.58, 1.6], "step": 0.10, "wide": 18.0, "mass": 6.0, "walk": 40.0, "run": 235.0, "temper": "ambush", "eats": "meat",
		"group": [1, 1], "around": 1, "home": {"water": 1.0}, "awake": "any", "sees": 230.0, "hears": 200.0, "smells": 260.0, "sees_dark": 230.0, "damage": 34.0, "reach": 58.0, "every": 2.2, "blow": "bite", "wound": "puncture", "dirt": 0.6, "breath": 3.0,
		"parts": ["left_leg", "right_leg", "belly"], "hunts": ["fernback", "bellower", "nestrobber", "duskrunner", "mirehorn", "ashstrider"], "names": true, "armour": {"body": 0.6, "tail": 0.7},
		"loot": {"raw_meat": 5, "hide": 2, "thick_hide": 1, "claw": 3, "animal_fat": 1, "bone": 2, "organs": 1}, "print": "pad", "voice": 0.7},
	"palecrest": {"name": "Palecrest", "hp": 62.0, "pic": [3.5, 0.66, 1.6], "step": 0.12, "wide": 11.0, "mass": 1.6, "walk": 55.0, "run": 182.0, "temper": "hunt", "eats": "meat",
		"group": [3, 5], "around": 4, "home": {"snow": 1.0}, "awake": "day", "sees": 420.0, "hears": 250.0, "smells": 260.0, "damage": 10.0, "reach": 34.0, "every": 1.2, "blow": "claw", "wound": "cut", "dirt": 0.2, "breath": 14.0,
		"hunts": ["fernback", "nestrobber", "bellower"], "fire": 165.0, "names": true, "pack": true, "young": 3,
		"loot": {"raw_meat": 2, "feather": 5, "claw": 2, "hide": 1, "bone": 1}, "print": "toes", "tame": {"food": ["raw_meat"], "can": ["track", "hunt", "guard"], "egg": true}, "voice": 1.5},
	"gloomfang": {"name": "Gloomfang", "hp": 95.0, "pic": [4.0, 0.64, 1.6], "step": 0.11, "wide": 14.0, "mass": 2.6, "walk": 34.0, "run": 176.0, "temper": "hunt", "eats": "meat",
		"group": [1, 2], "around": 3, "home": {"cave": 1.0}, "awake": "any", "sees": 0.0, "hears": 470.0, "smells": 90.0, "damage": 20.0, "reach": 40.0, "every": 1.7, "blow": "bite", "wound": "bite", "dirt": 0.7, "breath": 9.0,
		"hunts": [], "fire": 75.0, "names": true, "loot": {"raw_meat": 3, "hide": 1, "claw": 4, "organs": 1, "bone": 2}, "print": "hand", "young": 2, "voice": 0.8},
	"skyrake": {"name": "Skyrake", "hp": 32.0, "pic": [5.2, 0.62, 1.6], "step": 0.045, "wide": 11.0, "mass": 0.8, "walk": 70.0, "run": 215.0, "temper": "scavenge", "eats": "carrion",
		"group": [1, 3], "around": 2, "home": {"plains": 1.0, "meadow": 0.8, "beach": 1.0, "volcano": 0.8, "snow": 0.4, "forest": 0.3}, "awake": "day", "sees": 900.0, "hears": 200.0, "smells": 300.0, "shy": 70.0, "damage": 7.0, "reach": 34.0, "every": 2.0, "blow": "claw", "wound": "cut",
		"flies": 92.0, "steals": ["raw_meat"], "loot": {"raw_meat": 1, "feather": 2, "bone": 2, "hide": 1}, "print": "toes", "young": 1, "voice": 1.9},
	"nestrobber": {"name": "Nestrobber", "hp": 22.0, "pic": [2.1, 0.68, 1.6], "step": 0.16, "wide": 7.0, "mass": 0.6, "walk": 48.0, "run": 205.0, "temper": "thief", "eats": "eggs",
		"group": [1, 3], "around": 3, "home": {"forest": 1.0, "meadow": 0.8, "swamp": 0.8, "plains": 0.4, "beach": 0.5}, "awake": "dusk", "sees": 260.0, "hears": 260.0, "smells": 420.0, "sees_dark": 260.0, "shy": 150.0, "damage": 3.0, "reach": 28.0, "every": 1.5, "blow": "claw", "wound": "cut",
		"fire": 30.0, "steals": ["egg", "cooked_meat", "raw_meat", "berries"], "loot": {"raw_meat": 1, "feather": 4, "bone": 1}, "print": "toes", "young": 3, "tame": {"food": ["berries", "egg", "raw_meat"], "can": ["track", "carry"], "load": 6.0}, "voice": 2.2},
	"mirehorn": {"name": "Mirehorn", "hp": 240.0, "pic": [6.0, 0.62, 1.6], "step": 0.085, "wide": 28.0, "mass": 8.0, "walk": 30.0, "run": 215.0, "temper": "stand", "eats": "plants",
		"group": [1, 3], "around": 3, "home": {"swamp": 1.0, "forest": 0.12}, "awake": "dusk", "sees": 150.0, "hears": 260.0, "smells": 300.0, "sees_dark": 130.0, "shy": 170.0, "damage": 34.0, "reach": 44.0, "every": 2.4,
		"blow": "charge", "wound": "puncture", "dirt": 0.7, "parts": ["chest", "belly", "left_leg", "right_leg"], "push": 150.0, "charges": true, "names": true, "fights": true, "armour": {"head": 0.45, "body": 0.75},
		"loot": {"raw_meat": 7, "animal_fat": 3, "hide": 3, "claw": 3, "bone": 4, "sinew": 2, "organs": 1}, "print": "pad", "young": 1, "tame": {"food": ["berries", "fibre"], "can": ["ride", "guard", "carry"], "load": 60.0}, "voice": 0.55},
	"bellower": {"name": "Bellower", "hp": 120.0, "pic": [6.2, 0.64, 1.6], "step": 0.09, "wide": 20.0, "mass": 5.0, "walk": 36.0, "run": 172.0, "temper": "flee", "eats": "plants",
		"group": [3, 5], "around": 4, "home": {"forest": 0.8, "swamp": 0.5, "meadow": 0.2}, "awake": "day", "sees": 330.0, "hears": 340.0, "smells": 240.0, "shy": 165.0, "damage": 14.0, "reach": 44.0, "every": 2.0, "blow": "charge", "wound": "bruise",
		"alarm": 1700.0, "fights": true, "leaves": true, "loot": {"raw_meat": 6, "animal_fat": 2, "hide": 2, "bone": 3, "sinew": 2, "organs": 1}, "print": "pad", "young": 2, "tame": {"food": ["berries"], "can": ["ride", "carry"], "load": 50.0}, "voice": 0.75},
	"rotback": {"name": "Rotback", "hp": 110.0, "pic": [4.6, 0.64, 1.6], "step": 0.11, "wide": 15.0, "mass": 3.2, "walk": 38.0, "run": 142.0, "temper": "scavenge", "eats": "carrion",
		"group": [1, 2], "around": 1, "home": {"plains": 1.0, "meadow": 0.6, "forest": 0.5, "swamp": 1.0, "volcano": 0.4}, "awake": "any", "sees": 170.0, "hears": 200.0, "smells": 900.0, "sees_dark": 170.0, "shy": 80.0, "damage": 13.0, "reach": 40.0, "every": 1.8, "blow": "bite", "wound": "bite", "dirt": 1.0,
		"fire": 90.0, "names": true, "loot": {"raw_meat": 2, "hide": 1, "bone": 3, "claw": 2}, "print": "toes", "young": 2, "voice": 0.7},
	"ashstrider": {"name": "Ashstrider", "hp": 48.0, "pic": [4.6, 0.72, 1.6], "step": 0.085, "wide": 10.0, "mass": 1.5, "walk": 62.0, "run": 262.0, "temper": "flee", "eats": "plants",
		"group": [2, 4], "around": 4, "home": {"volcano": 1.0}, "awake": "day", "sees": 460.0, "hears": 200.0, "smells": 120.0, "shy": 230.0, "damage": 15.0, "reach": 42.0, "every": 1.4, "blow": "claw", "wound": "cut",
		"nests": 3.0, "loot": {"raw_meat": 2, "feather": 6, "sinew": 2, "bone": 1, "claw": 1}, "print": "toes", "young": 3, "tame": {"food": ["berries"], "can": ["ride", "track"]}, "voice": 1.7},
	"old_king": {"name": "Old king", "hp": 1100.0, "pic": [12.0, 0.66, 1.6], "step": 0.042, "wide": 36.0, "mass": 30.0, "walk": 52.0, "run": 176.0, "temper": "hunt", "eats": "meat",
		"group": [1, 1], "around": 0, "home": {}, "awake": "any", "sees": 480.0, "hears": 520.0, "smells": 900.0, "sees_dark": 420.0, "damage": 55.0, "reach": 84.0, "every": 2.6, "windup": 0.45, "blow": "bite", "wound": "bite", "dirt": 0.5, "breath": 9.0, "push": 90.0,
		"hunts": ["fernback", "bellower", "thornwall", "mirehorn", "rotback", "duskrunner", "ashstrider"], "fire": 60.0, "names": true, "tramples": true, "smashes": true, "armour": {"body": 0.6, "tail": 0.6, "leg": 0.8},
		"loot": {"raw_meat": 16, "animal_fat": 4, "thick_hide": 4, "hide": 3, "claw": 8, "bone": 8, "sinew": 4, "organs": 2, "king_tooth": 1}, "print": "toes", "voice": 0.3},
}
const ORDER := ["fernback", "duskrunner", "thornwall", "longshade", "tidejaw", "palecrest", "gloomfang", "skyrake", "nestrobber", "mirehorn", "bellower", "rotback", "ashstrider", "old_king"]
const GROWN := 2.0             # days until it is full size
const OLD := 14.0              # days it may live
## Items an animal can give. Another part of the game may have made them already
const ITEMS := {
	"raw_meat": ["Raw meat", {}], "animal_fat": ["Animal fat", {"weight": 0.4, "fuel": 60.0}], "organs": ["Organs", {"weight": 0.6, "food": [280.0, 26.0, 4.0, 14.0, -4.0]}], "bone": ["Bone", {"weight": 0.5}],
	"hide": ["Hide", {"weight": 1.5}], "thick_hide": ["Armoured hide", {"weight": 3.0}], "sinew": ["Sinew", {"weight": 0.1}], "marrow": ["Marrow", {"weight": 0.2, "food": [320.0, 4.0, 1.0, 6.0, 0.0]}],
	"feather": ["Feather", {"weight": 0.02}], "claw": ["Claw", {"weight": 0.1}], "king_tooth": ["King's tooth", {"weight": 0.8}], "egg": ["Egg", {"weight": 0.3, "food": [150.0, 13.0, 4.0, 6.0, 0.0]}],
}

static func of(kind: String) -> Dictionary: return ALL.get(kind, ALL.fernback)
static func hunter(kind: String) -> bool: return ALL.has(kind) and ALL[kind].temper in ["hunt", "ambush"]

static func register() -> void:
	for k: String in ALL:
		Actor.FULL[k] = ALL[k].hp
		Actor.PICTURE[k] = ALL[k].pic
		Actor.STEPS[k] = ALL[k].step

static func register_items() -> void:
	for k: String in ITEMS:
		if not Items.NAMES.has(k): Items.add(k, ITEMS[k][0], ITEMS[k][1])
	for k: String in ALL:      # eggs that can be raised
		if ALL[k].has("young"):
			if not Items.NAMES.has("egg_" + k): Items.add("egg_" + k, ALL[k].name + " egg", {"weight": 0.4, "food": Items.FOOD.get("egg", [150.0, 13.0, 4.0, 6.0, 0.0]), "tags": ["egg"]})

## The sort of place somewhere is. World answers it when it can; otherwise it is guessed from the climate and the woods
static func biome(island: Island, p: Vector2) -> String:
	if island.has_method("biome"): return island.call("biome", p)
	if p.x > 150000.0: return "cave"
	var c := island.climate(p)
	if c > 0.33: return "snow"
	if island.height(p) > 0.80: return "volcano"
	if island.wood(p) > 0.08: return "swamp" if island.wet(p, island.ponds_of(island.chunk_of(p))) > -0.7 else "forest"
	return "plains" if c < -0.2 else "meadow"

## How well a kind likes a place, 0 to 1
static func likes(kind: String, place: String) -> float:
	var h: Dictionary = ALL[kind].home
	return h.get(place, 0.0 if place == "cave" or h.size() < 3 else h.get("meadow", 0.0))
