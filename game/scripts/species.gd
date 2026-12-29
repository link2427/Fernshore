class_name Species extends RefCounted
## Every animal of the island. Distances in units (26 a metre), speeds in units a second, times in seconds, ages in days.

## temper: what it does about somebody it notices
##   "flee" runs, "stand" threatens and then charges or strikes, "hunt" hunts, "ambush" waits in the water, "thief" steals, "scavenge" follows blood
const TEMPLATES := {
	"fernback": {"hp": 45.0, "pic": [3.9, 0.62, 1.6], "step": 0.15, "wide": 13.0, "mass": 2.0, "walk": 17.0, "run": 82.0, "temper": "flee", "eats": "plants",
		"group": [4, 6], "around": 14, "home": {"plains": 1.0, "meadow": 1.0, "forest": 1.0, "snow": 0.8, "swamp": 0.8, "volcano": 0.4, "beach": 1.0}, "awake": "day",
		"sees": 260.0, "hears": 230.0, "smells": 200.0, "shy": 120.0, "damage": 8.0, "reach": 34.0, "every": 1.8, "blow": "charge", "wound": "bruise",
		"loot": {"raw_meat": 3, "animal_fat": 1, "hide": 1, "sinew": 1, "bone": 2, "organs": 1}, "fights": true, "leaves": true, "print": "pad", "young": 2, "tame": {"food": ["berries"], "can": ["carry", "guard"], "load": 30.0}, "voice": 1.0},
	"duskrunner": {"hp": 70.0, "pic": [3.7, 0.66, 1.6], "step": 0.115, "wide": 11.0, "mass": 2.0, "walk": 23.0, "run": 92.0, "temper": "hunt", "eats": "meat",
		"group": [2, 4], "around": 3, "home": {"plains": 0.8, "meadow": 1.0, "forest": 1.0, "snow": 0.0, "swamp": 0.5, "volcano": 0.4, "beach": 0.7}, "awake": "night",
		"sees": 190.0, "hears": 260.0, "smells": 420.0, "sees_dark": 380.0, "damage": 12.0, "reach": 34.0, "every": 1.4, "blow": "bite", "wound": "bite", "dirt": 0.35, "breath": 11.0,
		"hunts": ["fernback", "nestrobber", "bellower", "ashstrider"], "fire": 140.0, "names": true, "pack": true, "young": 3,
		"loot": {"raw_meat": 2, "hide": 1, "claw": 2, "sinew": 1, "bone": 1, "organs": 1}, "print": "toes", "tame": {"food": ["raw_meat"], "can": ["guard", "hunt", "track"], "egg": true}, "voice": 1.15},
	"thornwall": {"hp": 220.0, "pic": [6.6, 0.62, 1.6], "step": 0.085, "wide": 34.0, "mass": 9.0, "walk": 12.0, "run": 43.0, "temper": "stand", "eats": "plants",
		"group": [1, 3], "around": 3, "home": {"plains": 1.0, "meadow": 0.35}, "awake": "day", "sees": 170.0, "hears": 200.0, "smells": 160.0, "shy": 105.0, "damage": 30.0, "reach": 74.0, "every": 2.6, "windup": 0.35,
		"blow": "tail", "wound": "fracture", "parts": ["left_leg", "right_leg"], "push": 120.0, "armour": {"body": 0.25, "tail": 0.5, "head": 0.7, "leg": 0.9}, "fights": true, "roams": true,
		"loot": {"raw_meat": 6, "animal_fat": 3, "thick_hide": 3, "hide": 1, "bone": 4, "claw": 2, "sinew": 2, "organs": 1}, "print": "pad", "young": 1, "tame": {"food": ["berries", "fibre"], "can": ["carry", "guard"], "load": 90.0}, "voice": 0.6},
	"longshade": {"hp": 900.0, "pic": [17.0, 0.68, 1.6], "step": 0.045, "wide": 44.0, "mass": 40.0, "walk": 16.0, "run": 40.0, "temper": "stand", "eats": "plants",
		"group": [1, 3], "around": 2, "home": {"plains": 0.7, "meadow": 0.5, "forest": 0.35, "swamp": 0.3}, "awake": "any", "sees": 330.0, "hears": 180.0, "smells": 150.0, "shy": 64.0, "damage": 45.0, "reach": 62.0, "every": 3.2, "windup": 0.5,
		"blow": "stomp", "wound": "fracture", "push": 160.0, "tramples": true, "roams": true, "calm": true,
		"loot": {"raw_meat": 18, "animal_fat": 6, "hide": 6, "bone": 10, "sinew": 5, "organs": 2}, "print": "pad", "young": 1, "voice": 0.35},
	"tidejaw": {"hp": 150.0, "pic": [6.4, 0.58, 1.6], "step": 0.10, "wide": 18.0, "mass": 6.0, "walk": 18.0, "run": 129.0, "temper": "ambush", "eats": "meat",
		"group": [1, 1], "around": 1, "home": {"water": 1.0}, "awake": "any", "sees": 230.0, "hears": 200.0, "smells": 260.0, "sees_dark": 230.0, "damage": 34.0, "reach": 58.0, "every": 2.2, "blow": "bite", "wound": "puncture", "dirt": 0.6, "breath": 3.0,
		"parts": ["left_leg", "right_leg", "belly"], "hunts": ["fernback", "bellower", "nestrobber", "duskrunner", "mirehorn", "ashstrider"], "names": true, "armour": {"body": 0.6, "tail": 0.7},
		"loot": {"raw_meat": 5, "hide": 2, "thick_hide": 1, "claw": 3, "animal_fat": 1, "bone": 2, "organs": 1}, "print": "pad", "young": 2, "voice": 0.7},
	"palecrest": {"hp": 62.0, "pic": [3.5, 0.66, 1.6], "step": 0.12, "wide": 11.0, "mass": 1.6, "walk": 25.0, "run": 100.0, "temper": "hunt", "eats": "meat",
		"group": [3, 5], "around": 4, "home": {"snow": 1.0}, "awake": "day", "sees": 420.0, "hears": 250.0, "smells": 260.0, "damage": 10.0, "reach": 34.0, "every": 1.2, "blow": "claw", "wound": "cut", "dirt": 0.2, "breath": 14.0,
		"hunts": ["fernback", "nestrobber", "bellower"], "fire": 165.0, "names": true, "pack": true, "young": 3,
		"loot": {"raw_meat": 2, "feather": 5, "claw": 2, "hide": 1, "bone": 1}, "print": "toes", "tame": {"food": ["raw_meat"], "can": ["track", "hunt", "guard"], "egg": true}, "voice": 1.5},
	"gloomfang": {"hp": 95.0, "pic": [4.0, 0.64, 1.6], "step": 0.11, "wide": 14.0, "mass": 2.6, "walk": 15.0, "run": 97.0, "temper": "hunt", "eats": "meat",
		"group": [1, 2], "around": 3, "home": {"cave": 1.0}, "awake": "any", "sees": 0.0, "hears": 470.0, "smells": 90.0, "damage": 20.0, "reach": 40.0, "every": 1.7, "blow": "bite", "wound": "bite", "dirt": 0.7, "breath": 9.0,
		"hunts": [], "fire": 75.0, "names": true, "loot": {"raw_meat": 3, "hide": 1, "claw": 4, "organs": 1, "bone": 2}, "print": "hand", "young": 2, "voice": 0.8},
	"skyrake": {"hp": 32.0, "pic": [5.2, 0.62, 1.6], "step": 0.045, "wide": 11.0, "mass": 0.8, "walk": 32.0, "run": 118.0, "temper": "scavenge", "eats": "carrion",
		"group": [1, 3], "around": 2, "home": {"plains": 1.0, "meadow": 0.8, "beach": 1.0, "volcano": 0.8, "snow": 0.4, "forest": 0.3}, "awake": "day", "sees": 900.0, "hears": 200.0, "smells": 300.0, "shy": 70.0, "damage": 7.0, "reach": 34.0, "every": 2.0, "blow": "claw", "wound": "cut",
		"flies": 92.0, "steals": ["raw_meat"], "loot": {"raw_meat": 1, "feather": 2, "bone": 2, "hide": 1}, "print": "toes", "young": 1, "voice": 1.9},
	"nestrobber": {"hp": 22.0, "pic": [2.1, 0.68, 1.6], "step": 0.16, "wide": 7.0, "mass": 0.6, "walk": 22.0, "run": 113.0, "temper": "thief", "eats": "eggs",
		"group": [1, 3], "around": 3, "home": {"forest": 1.0, "meadow": 0.8, "swamp": 0.8, "plains": 0.4, "beach": 0.5}, "awake": "dusk", "sees": 260.0, "hears": 260.0, "smells": 420.0, "sees_dark": 260.0, "shy": 150.0, "damage": 3.0, "reach": 28.0, "every": 1.5, "blow": "claw", "wound": "cut",
		"fire": 30.0, "steals": ["egg", "cooked_meat", "raw_meat", "berries"], "loot": {"raw_meat": 1, "feather": 4, "bone": 1}, "print": "toes", "young": 3, "tame": {"food": ["berries", "egg", "raw_meat"], "can": ["track", "carry"], "load": 6.0}, "voice": 2.2},
	"mirehorn": {"hp": 240.0, "pic": [6.0, 0.62, 1.6], "step": 0.085, "wide": 28.0, "mass": 8.0, "walk": 14.0, "run": 118.0, "temper": "stand", "eats": "plants",
		"group": [1, 3], "around": 3, "home": {"swamp": 1.0, "forest": 0.12}, "awake": "dusk", "sees": 150.0, "hears": 260.0, "smells": 300.0, "sees_dark": 130.0, "shy": 170.0, "damage": 34.0, "reach": 44.0, "every": 2.4,
		"blow": "charge", "wound": "puncture", "dirt": 0.7, "parts": ["chest", "belly", "left_leg", "right_leg"], "push": 150.0, "charges": true, "names": true, "fights": true, "armour": {"head": 0.45, "body": 0.75},
		"loot": {"raw_meat": 7, "animal_fat": 3, "hide": 3, "claw": 3, "bone": 4, "sinew": 2, "organs": 1}, "print": "pad", "young": 1, "tame": {"food": ["berries", "fibre"], "can": ["ride", "guard", "carry"], "load": 60.0}, "voice": 0.55},
	"bellower": {"hp": 120.0, "pic": [6.2, 0.64, 1.6], "step": 0.09, "wide": 20.0, "mass": 5.0, "walk": 16.0, "run": 95.0, "temper": "flee", "eats": "plants",
		"group": [3, 5], "around": 4, "home": {"forest": 0.8, "swamp": 0.5, "meadow": 0.2}, "awake": "day", "sees": 330.0, "hears": 340.0, "smells": 240.0, "shy": 165.0, "damage": 14.0, "reach": 44.0, "every": 2.0, "blow": "charge", "wound": "bruise",
		"alarm": 1700.0, "fights": true, "leaves": true, "loot": {"raw_meat": 6, "animal_fat": 2, "hide": 2, "bone": 3, "sinew": 2, "organs": 1}, "print": "pad", "young": 2, "tame": {"food": ["berries"], "can": ["ride", "carry"], "load": 50.0}, "voice": 0.75},
	"rotback": {"hp": 110.0, "pic": [4.6, 0.64, 1.6], "step": 0.11, "wide": 15.0, "mass": 3.2, "walk": 17.0, "run": 78.0, "temper": "scavenge", "eats": "carrion",
		"group": [1, 2], "around": 1, "home": {"plains": 1.0, "meadow": 0.6, "forest": 0.5, "swamp": 1.0, "volcano": 0.4}, "awake": "any", "sees": 170.0, "hears": 200.0, "smells": 900.0, "sees_dark": 170.0, "shy": 80.0, "damage": 13.0, "reach": 40.0, "every": 1.8, "blow": "bite", "wound": "bite", "dirt": 1.0,
		"fire": 90.0, "names": true, "loot": {"raw_meat": 2, "hide": 1, "bone": 3, "claw": 2}, "print": "toes", "young": 2, "voice": 0.7},
	"ashstrider": {"hp": 48.0, "pic": [4.6, 0.72, 1.6], "step": 0.085, "wide": 10.0, "mass": 1.5, "walk": 28.0, "run": 144.0, "temper": "flee", "eats": "plants",
		"group": [2, 4], "around": 4, "home": {"volcano": 1.0}, "awake": "day", "sees": 460.0, "hears": 200.0, "smells": 120.0, "shy": 230.0, "damage": 15.0, "reach": 42.0, "every": 1.4, "blow": "claw", "wound": "cut",
		"nests": 3.0, "loot": {"raw_meat": 2, "feather": 6, "sinew": 2, "bone": 1, "claw": 1}, "print": "toes", "young": 3, "tame": {"food": ["berries"], "can": ["ride", "track"]}, "voice": 1.7},
	"old_king": {"hp": 1100.0, "pic": [12.0, 0.66, 1.6], "step": 0.042, "wide": 36.0, "mass": 30.0, "walk": 23.0, "run": 97.0, "temper": "hunt", "eats": "meat",
		"group": [1, 1], "around": 0, "home": {}, "awake": "any", "sees": 480.0, "hears": 520.0, "smells": 900.0, "sees_dark": 420.0, "damage": 55.0, "reach": 84.0, "every": 2.6, "windup": 0.45, "blow": "bite", "wound": "bite", "dirt": 0.5, "breath": 9.0, "push": 90.0,
		"hunts": ["fernback", "bellower", "thornwall", "mirehorn", "rotback", "duskrunner", "ashstrider"], "fire": 60.0, "names": true, "tramples": true, "smashes": true, "armour": {"body": 0.6, "tail": 0.6, "leg": 0.8},
		"loot": {"raw_meat": 16, "animal_fat": 4, "thick_hide": 4, "hide": 3, "claw": 8, "bone": 8, "sinew": 4, "organs": 2, "king_tooth": 1}, "print": "toes", "voice": 0.3},
}
const ORDER := ["fernback", "duskrunner", "thornwall", "longshade", "tidejaw", "palecrest", "gloomfang", "skyrake", "nestrobber", "mirehorn", "bellower", "rotback", "ashstrider", "old_king"]
static var ALL := TEMPLATES.duplicate(true)
static var ids := ORDER.duplicate()
static var index := {}
static var pools := {}

static func base(kind: String) -> String: return of(kind).get("base", kind)
static func pool(slot: String) -> Array: return pools.get(slot, [slot])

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

## The fourteen legacy keys still identify the same animals in saves, eggs, tracks and quests.
## Other kinds use their PBDB taxon number. A population slot controls carrying capacity,
## independent of which skeleton a species uses or how many relatives are in the catalogue.
const FIRST := {
	"Thescelosaurus neglectus": "fernback", "Deinonychus antirrhopus": "duskrunner",
	"Ankylosaurus magniventris": "thornwall", "Alamosaurus sanjuanensis": "longshade",
	"Spinosaurus aegyptiacus": "tidejaw", "Velociraptor mongoliensis": "palecrest",
	"Zanabazar junior": "gloomfang", "Ichthyornis dispar": "skyrake",
	"Oviraptor philoceratops": "nestrobber", "Triceratops horridus": "mirehorn",
	"Parasaurolophus walkeri": "bellower", "Carnotaurus sastrei": "rotback",
	"Gallimimus bullatus": "ashstrider", "Tyrannosaurus rex": "old_king",
}
# Population, gait and a scale in metres for groups with no measured relatives.
const GROUPS := {
	"tyrannosaur": ["rotback", "old_king", 7.0], "abelisaur": ["rotback", "old_king", 6.0],
	"carnosaur": ["rotback", "old_king", 8.5], "ceratosaur": ["rotback", "old_king", 4.0],
	"spinosaur": ["tidejaw", "old_king", 9.0], "raptor": ["duskrunner", "palecrest", 2.0],
	"troodontid": ["palecrest", "palecrest", 1.8], "small_theropod": ["duskrunner", "palecrest", 1.5],
	"alvarezsaur": ["nestrobber", "nestrobber", 0.8], "oviraptorosaur": ["nestrobber", "nestrobber", 2.0],
	"ornithomimosaur": ["ashstrider", "ashstrider", 4.0], "therizinosaur": ["ashstrider", "ashstrider", 5.0],
	"bird": ["skyrake", "skyrake", 0.35], "sauropod": ["longshade", "longshade", 16.0],
	"titanosaur": ["longshade", "longshade", 14.0], "ankylosaur": ["thornwall", "thornwall", 5.5],
	"nodosaur": ["thornwall", "thornwall", 5.0], "stegosaur": ["thornwall", "thornwall", 5.5],
	"ceratopsid": ["mirehorn", "mirehorn", 6.0], "ceratopsian": ["fernback", "mirehorn", 2.0],
	"pachycephalosaur": ["fernback", "palecrest", 2.7], "ornithopod": ["fernback", "palecrest", 2.5],
	"hadrosaur": ["bellower", "bellower", 8.0], "lambeosaur": ["bellower", "bellower", 8.0],
	"iguanodont": ["bellower", "bellower", 6.0], "other": ["fernback", "palecrest", 2.0],
}
const BIOMES := {"bamboo": "forest", "redwood": "forest", "alpine": "snow", "mangrove": "swamp", "river": "swamp", "badlands": "volcano", "hot_springs": "volcano", "salt": "plains", "tar": "swamp"}

static func register() -> void:
	if not index.is_empty(): return
	var samples := {}
	for name: String in Fossils.ALL:
		var row: Array = Fossils.ALL[name]
		var genus := name.get_slice(" ", 0)
		var known: Array = Lengths.ALL.get(name, Lengths.ALL.get(genus, []))
		if known.is_empty() or known[1] == "Inferred": continue
		for key: String in [row[Fossils.FAMILY], row[Fossils.CLADE]]:
			samples.get_or_add(key, {})[genus] = known[0]
	var medians := {}
	for key: String in samples:
		var sizes: Array = samples[key].values()
		if sizes.size() < 3: continue
		sizes.sort()
		medians[key] = (sizes[sizes.size() / 2] + sizes[(sizes.size() - 1) / 2]) * 0.5
	for name: String in Fossils.ALL:
		var row: Array = Fossils.ALL[name]
		var key: String = FIRST.get(name, "pbdb_" + str(row[Fossils.TAXON]))
		if key not in ORDER: ids.append(key)
		var genus := name.get_slice(" ", 0)
		var family: String = row[Fossils.FAMILY]
		var group: String = row[Fossils.CLADE]
		var plan: Array = GROUPS[group]
		var slot: String = FIRST.get(name, plan[0])
		var estimate: float = medians.get(family, medians.get(group, plan[2]))
		var size: Array = Lengths.ALL.get(name, Lengths.ALL.get(genus, [estimate, "Inferred"]))
		var s: Dictionary = TEMPLATES[slot].duplicate(true)
		s.merge({"base": slot, "name": name, "genus": genus, "family": family, "clade": group, "rig": plan[1],
			"diet": row[Fossils.DIET], "interval": row[Fossils.INTERVAL], "country": row[Fossils.COUNTRY], "taxon": row[Fossils.TAXON],
			"length_m": float(size[0]), "size_source": size[1]}, true)
		_adapt(s, key in ORDER)
		ALL[key] = s
		pools.get_or_add(slot, []).append(key)
	for k: String in ids:
		index[k] = index.size()
		Actor.FULL[k] = ALL[k].hp
		Actor.PICTURE[k] = ALL[k].pic

## Health and combat mass are game units. Length is a representative nose-to-tail span.
static func _adapt(s: Dictionary, original: bool) -> void:
	var length: float = s.length_m
	var ratio := clampf(length / s.pic[0], 0.18, 2.8)
	s.pic[0] = length
	if not original:
		s.wide = clampf(s.wide * ratio, 3.0, 64.0)
		s.hp = maxf(5.0, roundf(s.hp * pow(ratio, 1.55)))
		s.mass = maxf(0.08, s.mass * ratio * ratio)
		s.damage = maxf(1.0, roundf(s.damage * pow(ratio, 1.3)))
		s.reach = clampf(s.reach * ratio, 12.0, 140.0)
		s.walk *= clampf(sqrt(ratio), 0.55, 1.4)
		s.run *= clampf(sqrt(ratio), 0.6, 1.35)
		s.voice = clampf(s.voice / sqrt(ratio), 0.28, 2.8)
		if s.has("tame") and length < 3.0:
			s.tame.can.erase("ride")
			if s.tame.has("load"): s.tame.load = maxf(1.0, roundf(s.tame.load * ratio * ratio))
		for item: String in s.loot: s.loot[item] = maxi(1, roundi(s.loot[item] * ratio))
	if s.rig in ["palecrest", "old_king", "ashstrider", "nestrobber"]: s.print = "toes"
	match s.base:
		"gloomfang":
			s.sees = 150.0
			s.home = {"cave": 1.0}
		"rotback":
			s.temper = "hunt"
			s.eats = "meat"
			s.breath = 7.0
			s.hunts = ["fernback", "ashstrider", "bellower", "nestrobber"]
			s.group = [1, 1] if length >= 7.0 else [1, 2]
			if original: s.mass = 7.0
		"skyrake":
			s.wide = clampf(length * 4.0, 2.0, 9.0)
			s.mass = clampf(length * 0.3, 0.04, 0.6)
			s.home = {"beach": 1.0, "swamp": 0.85, "plains": 0.3} if s.diet == "piscivore" else {"forest": 1.0, "meadow": 0.9, "plains": 0.65, "swamp": 0.5}
			if s.genus in Plumage.FLIGHTLESS or s.family == "Hesperornithidae":
				s.erase("flies")
				s.temper = "flee"
				s.run = 45.0
			if s.diet == "herbivore":
				s.temper = "flee"
				s.eats = "plants"
				s.steals = ["berries"]
		"ashstrider":
			s.home = {"volcano": 1.0, "plains": 0.7, "meadow": 0.85}
			if s.clade == "therizinosaur":
				s.home = {"forest": 1.0, "meadow": 0.9, "swamp": 0.6}
				s.temper = "stand"
				s.run *= 0.58
				s.erase("tame")
		"nestrobber":
			if s.clade == "alvarezsaur":
				s.awake = "night"
				s.hears = 380.0
			s.eats = "plants" if s.diet in ["herbivore", "omnivore"] else "meat"
			s.steals = ["berries", "nuts", "grain"] if s.diet == "herbivore" else ["berries", "nuts", "raw_meat"]
			if s.diet == "insectivore": s.temper = "flee"
		"palecrest":
			s.home = {"snow": 1.0, "plains": 0.45, "forest": 0.6}
		"mirehorn":
			s.home = {"swamp": 1.0, "forest": 0.35, "plains": 0.75}
		"bellower":
			s.home = {"forest": 0.8, "swamp": 0.7, "meadow": 0.65, "plains": 0.6}
	if s.clade in ["raptor", "small_theropod"] and length < 1.5:
		s.temper = "scavenge"
		s.shy = 140.0
		s.erase("pack")
		s.erase("hunts")
	if s.clade == "nodosaur":
		s.blow = "charge"
		s.wound = "bruise"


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
	if place.begins_with("cave"): place = "cave"
	place = BIOMES.get(place, place)
	var h: Dictionary = ALL[kind].home
	return h.get(place, 0.0 if place == "cave" or h.size() < 3 else h.get("meadow", 0.0))
