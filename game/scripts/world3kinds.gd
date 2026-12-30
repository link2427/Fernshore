class_name World3Kinds extends RefCounted
## What grows and lies about in the archipelago, and how big its pictures are.

const ITEMS := {      # item: [name, more]
	"clay": ["Clay", {"weight": 1.0}], "flint": ["Flint", {"weight": 0.5, "tags": ["blade"]}], "salt": ["Salt", {"weight": 0.1}], "reed": ["Reedmace", {"weight": 0.1, "tags": ["fibre"]}],
	"bamboo": ["Giant horsetail", {"weight": 0.6, "fuel": 20.0}], "resin": ["Resin", {"weight": 0.1, "fuel": 60.0, "tags": ["glue"]}], "mushroom": ["Mushroom", {"weight": 0.1, "food": [40.0, 3.0, 3.0, 6.0, 0.0]}],
	"driftwood": ["Driftwood", {"weight": 1.0, "fuel": 70.0}], "shell": ["Shell", {"weight": 0.2}], "obsidian": ["Obsidian", {"weight": 0.6, "tags": ["blade"]}],
	"coconut": ["Nypa fruit", {"weight": 1.0, "food": [260.0, 3.0, 22.0, 14.0, 1.0]}], "honey": ["Honey", {"weight": 0.3, "food": [320.0, 0.0, 0.0, 5.0, 3.0], "tags": ["sweet"]}],
}
## biomes: how likely one stands in each of the 256 places of a chunk. "river" is the bank of any water
static func things() -> Dictionary: return {
	"clay": {"left": 4, "gives": "clay", "back": 500.0, "say": "Dig clay", "biomes": {"river": 0.09, "swamp": 0.012, "mangrove": 0.02}},
	"flint": {"left": 3, "gives": "flint", "back": 700.0, "say": "Take flint", "biomes": {"badlands": 0.03, "plains": 0.007, "beach": 0.010, "alpine": 0.022, "salt": 0.01}},
	"salt": {"left": 4, "gives": "salt", "back": 500.0, "say": "Break off salt", "biomes": {"salt": 0.075, "beach": 0.003, "hot_springs": 0.02}},
	"reed": {"left": 3, "gives": "reed", "back": 200.0, "say": "Cut reedmace", "burns": true, "biomes": {"swamp": 0.10, "river": 0.24, "mangrove": 0.05}},
	"bamboo": {"left": 3, "gives": "bamboo", "back": 260.0, "say": "Cut horsetail", "burns": true, "biomes": {"bamboo": 0.09}},
	"resin": {"left": 2, "gives": "resin", "back": 600.0, "say": "Take resin", "solid": 9.0, "burns": true, "biomes": {"forest": 0.012, "redwood": 0.02, "snow": 0.01}},
	"mushroom": {"left": 3, "gives": "mushroom", "back": 300.0, "say": "Pick mushrooms", "burns": true, "biomes": {"forest": 0.018, "redwood": 0.05, "swamp": 0.03}},
	"driftwood": {"left": 3, "gives": "driftwood", "back": 400.0, "say": "Take driftwood", "biomes": {"beach": 0.045, "mangrove": 0.02}},
	"shell": {"left": 2, "gives": "shell", "back": 300.0, "say": "Pick up shells", "biomes": {"beach": 0.055}},
	"obsidian": {"left": 4, "gives": "obsidian", "back": 900.0, "say": "Break off obsidian", "solid": 12.0, "biomes": {"volcano": 0.05}},
	"coconut": {"left": 3, "gives": "coconut", "back": 400.0, "say": "Take nypa fruit", "climate": [-9.0, 0.10], "biomes": {"beach": 0.030, "mangrove": 0.006, "bamboo": 0.012}},
	"honey": {"left": 2, "gives": "honey", "back": 900.0, "say": "Take honey", "solid": 9.0, "burns": true, "biomes": {"forest": 0.006, "alpine": 0.010, "plains": 0.003}},
}
## metres wide and high, and how far down the picture the ground point is
const SIZES := {
	"redwood": [8.0, 13.4, 0.92], "palm": [6.0, 6.4, 0.88], "mangrove": [6.2, 5.6, 0.80], "cypress": [5.2, 8.0, 0.88], "bamboo_tall": [4.0, 7.4, 0.90], "acacia": [7.4, 6.0, 0.86],
	"cactus": [2.6, 3.8, 0.86], "deadtree": [4.4, 5.4, 0.86], "bamboo_cut": [1.8, 1.6, 0.66], "bamboo_stalks": [2.0, 2.6, 0.80], "clay": [2.0, 1.5, 0.58], "flint": [1.5, 1.2, 0.60], "salt": [1.7, 1.5, 0.66],
	"reed": [2.0, 2.4, 0.80], "resin": [1.7, 1.9, 0.76], "mushroom": [1.2, 1.1, 0.64], "driftwood": [2.6, 1.6, 0.58], "shell": [1.0, 0.8, 0.55], "obsidian": [2.0, 1.9, 0.68], "coconut": [1.3, 1.0, 0.60],
	"honey": [1.8, 1.9, 0.76], "dryblade": [1.0, 0.9, 0.66], "flower": [0.9, 0.9, 0.66], "pebble": [0.9, 0.7, 0.55], "lily": [1.1, 0.8, 0.55], "coral": [1.5, 1.4, 0.70], "cattail": [1.2, 2.0, 0.80],
	"mark_giant": [22.0, 25.0, 0.90], "mark_bones": [23.0, 10.0, 0.62], "mark_arch": [13.0, 12.0, 0.84], "mark_stone": [2.4, 4.4, 0.86],
	"raft": [5.0, 5.0, 0.5], "canoe": [6.4, 5.6, 0.5], "sailboat": [9.6, 10.4, 0.66],
}
## How many pictures there are of each thing one can gather
const LOOKS := {"clay": 2, "flint": 2, "salt": 2, "reed": 2, "bamboo": 2, "resin": 1, "mushroom": 2, "driftwood": 2, "shell": 2, "obsidian": 2, "coconut": 1, "honey": 1}

static func add_all() -> void:
	for k: String in SIZES: if not Art.SIZE.has(k): Art.SIZE[k] = SIZES[k]
	for k: String in ["driftwood", "shell", "clay", "flint", "salt", "mark", "raft", "canoe", "sailboat", "coconut", "mushroom", "obsidian"]: Art.SHADOW_WIDER[k] = 1.6
	for k: String in ITEMS: if not Items.NAMES.has(k): Items.add(k, ITEMS[k][0], ITEMS[k][1])
	var all := things()
	for k: String in all:
		if Items.THINGS.has(k): continue
		all[k]["picture"] = func(t: Thing) -> String:
			if t.left <= 0: return ""
			return ("bamboo_stalks" if k == "bamboo" else k) + str(t.look % LOOKS[k])
		Items.THINGS[k] = all[k]
