class_name Buildings extends RefCounted
## Everything that can be built, as one table, and how its pictures are put on the ground.

const STYLES := ["Bare wood", "Lime wash", "Moss green", "Red ochre", "Charcoal"]
const CELL := Vector2(52, 40)      # one square of the building grid: two metres by two, seen at an angle
const LINE := 6                    # how much a workplace can have waiting

# snap: "edge" on the side of a square, "cell" in a square, "roof" over one, "free" anywhere. room: how much space it needs around it
# block: a wall for people and animals. at: which workplaces it is. wide: how many things are worked on at once. burn: seconds of fuel it holds
# cover: shelter for whoever is within "size" of it. holds: litres. hp: how much it takes to break it. flame: [x, y, wide, high]
const Catalog := preload("res://scripts/making/settle_catalog.gd")
static var KINDS := Catalog.join({
	"leanto": {"name": "Lean-to", "group": "Shelter", "need": {"#shaft": 6, "#cover": 6, "#binding": 2}, "turns": 2, "room": 34.0, "hp": 60.0, "cover": {"size": Vector2(34, 26), "roof": 0.8, "walls": 0.45, "warm": 2.0}},
	"floor": {"name": "Floor", "group": "Shelter", "need": {"wood": 2}, "snap": "cell", "flat": true, "hp": 120.0},
	"wall": {"name": "Wattle wall", "group": "Shelter", "need": {"wood": 4, "#binding": 1}, "snap": "edge", "turns": 2, "block": true, "hp": 160.0},
	"stone_wall": {"name": "Stone wall", "group": "Shelter", "need": {"stone": 8, "clay": 2}, "snap": "edge", "turns": 2, "block": true, "hp": 420.0, "skill": ["building", 0.05]},
	"window": {"name": "Window", "group": "Shelter", "need": {"wood": 4, "#binding": 1}, "snap": "edge", "turns": 2, "block": true, "hp": 120.0},
	"door": {"name": "Door", "group": "Shelter", "need": {"wood": 5, "#binding": 2}, "snap": "edge", "turns": 2, "block": true, "opens": true, "hp": 130.0},
	"roof": {"name": "Roof", "group": "Shelter", "need": {"#shaft": 2, "#cover": 4, "#binding": 1}, "snap": "roof", "hp": 80.0},
	"hut": {"name": "Hut", "group": "Shelter", "need": {}, "parts": [2, 2]},
	"longhouse": {"name": "Longhouse", "group": "Shelter", "need": {}, "parts": [5, 3], "skill": ["building", 0.12]},
	"cellar": {"name": "Ice cellar", "group": "Shelter", "need": {"wood": 6, "stone": 10}, "room": 44.0, "solid": 26.0, "holds": 160.0, "hp": 500.0, "cold": 2.0, "tool": "dig", "reach": 58.0},
	"bed": {"name": "Bed", "group": "Shelter", "need": {"wood": 3, "straw": 4, "#skin": 1}, "turns": 2, "room": 20.0, "hp": 80.0},
	"table": {"name": "Table", "group": "Shelter", "need": {"wood": 5}, "room": 22.0, "solid": 16.0, "hp": 90.0},
	"chest": {"name": "Bark chest", "group": "Shelter", "need": {"wood": 6, "#binding": 2}, "room": 15.0, "solid": 11.0, "holds": 200.0, "hp": 120.0},

	"firepit": {"name": "Fire pit", "group": "Fire and food", "need": {"stone": 8, "stick": 4}, "room": 20.0, "solid": 12.0, "at": ["campfire"], "burn": 900.0, "hp": 200.0, "flame": [0, 3, 30, 46], "smoke": 1.0, "heat": 14.0},
	"hearth": {"name": "Hearth", "group": "Fire and food", "need": {"stone": 16, "clay": 6}, "room": 22.0, "solid": 18.0, "at": ["campfire", "hearth"], "burn": 1800.0, "hp": 500.0, "flame": [0, 8, 20, 26], "heat": 20.0, "skill": ["building", 0.04]},
	"oven": {"name": "Clay oven", "group": "Fire and food", "need": {"clay": 10, "stone": 6, "straw": 3}, "room": 22.0, "solid": 18.0, "at": ["oven"], "burn": 1200.0, "hp": 200.0, "flame": [0, 14, 12, 14], "heat": 8.0},
	"drying_rack": {"name": "Drying rack", "group": "Fire and food", "need": {"#shaft": 6, "#binding": 3}, "room": 24.0, "solid": 8.0, "at": ["drying_rack"], "wide": 6, "hp": 50.0, "full": true},
	"smokehouse": {"name": "Smokehouse", "group": "Fire and food", "need": {"wood": 10, "#cover": 6, "#binding": 3}, "room": 26.0, "solid": 20.0, "at": ["smokehouse"], "wide": 6, "burn": 1200.0, "hp": 160.0, "smoke_out": [0, -46]},
	"jars": {"name": "Fermenting jars", "group": "Fire and food", "need": {"clay_pot": 3, "wood": 1}, "room": 16.0, "solid": 11.0, "at": ["jars"], "wide": 3, "hp": 90.0},
	"well": {"name": "Well", "group": "Fire and food", "need": {"stone": 18, "wood": 3, "rope": 1}, "room": 26.0, "solid": 19.0, "hp": 600.0, "tool": "dig", "reach": 54.0},
	"beehive": {"name": "Beehive", "group": "Fire and food", "need": {"straw": 8, "#binding": 2, "#plank": 2}, "room": 14.0, "solid": 9.0, "hp": 50.0},
	"nest_box": {"name": "Nest box", "group": "Fire and food", "need": {"wood": 3, "straw": 4}, "room": 16.0, "solid": 10.0, "hp": 60.0},
	"fish_trap": {"name": "Fish trap", "group": "Fire and food", "need": {"#shaft": 4, "#weave": 6}, "room": 16.0, "hp": 40.0, "water": true},
	"plot": {"name": "Field", "group": "Fire and food", "need": {}, "snap": "cell", "flat": true, "hp": 60.0, "tool": "dig"},

	"knapping_stone": {"name": "Knapping stone", "group": "Work", "need": {"stone": 4, "stick": 1}, "room": 18.0, "solid": 9.0, "at": ["knapping_stone"], "hp": 300.0},
	"workbench": {"name": "Work slab", "group": "Work", "need": {"wood": 6, "#blade": 1, "#binding": 2}, "room": 22.0, "solid": 16.0, "at": ["workbench"], "hp": 120.0},
	"tanning_rack": {"name": "Tanning rack", "group": "Work", "need": {"#shaft": 6, "#binding": 4}, "room": 24.0, "solid": 10.0, "at": ["tanning_rack"], "wide": 2, "hp": 60.0, "full": true},
	"loom": {"name": "Loom", "group": "Work", "need": {"wood": 4, "thread": 2, "stone": 4}, "room": 20.0, "solid": 14.0, "at": ["loom"], "hp": 80.0},
	"herb_table": {"name": "Herb table", "group": "Work", "need": {"wood": 4, "stone": 2, "#binding": 1}, "room": 20.0, "solid": 14.0, "at": ["herb_table"], "hp": 80.0},
	"kiln": {"name": "Kiln", "group": "Work", "need": {"clay": 12, "stone": 8}, "room": 20.0, "solid": 17.0, "at": ["kiln"], "wide": 2, "burn": 900.0, "hp": 250.0, "flame": [0, 15, 12, 14], "smoke_out": [0, -26], "heat": 8.0},
	"forge": {"name": "Smelting hearth", "group": "Work", "need": {"stone": 14, "clay": 6, "leather": 2}, "room": 28.0, "solid": 20.0, "at": ["forge"], "burn": 900.0, "hp": 400.0, "flame": [3, -11, 22, 22], "heat": 10.0, "skill": ["smithing", 0.02]},
	"anvil": {"name": "Hammer stone", "group": "Work", "need": {"wood": 2, "stone": 6, "copper": 1}, "room": 16.0, "solid": 11.0, "at": ["anvil"], "hp": 500.0},
	"shipyard": {"name": "Boat frame", "group": "Work", "need": {"wood": 14, "rope": 3}, "room": 44.0, "solid": 28.0, "at": ["shipyard"], "hp": 260.0, "reach": 64.0},

	"palisade": {"name": "Palisade", "group": "Defence", "need": {"wood": 4}, "snap": "edge", "turns": 2, "block": true, "hp": 260.0},
	"gate": {"name": "Gate", "group": "Defence", "need": {"wood": 7, "rope": 1}, "snap": "edge", "turns": 2, "block": true, "opens": true, "hp": 220.0},
	"spikes": {"name": "Spikes", "group": "Defence", "need": {"#shaft": 6, "#binding": 2}, "turns": 2, "room": 18.0, "hp": 70.0, "trap": {"dmg": 9.0, "stays": true}},
	"watchtower": {"name": "Watchtower", "group": "Defence", "need": {"wood": 16, "rope": 3, "#cover": 6}, "room": 34.0, "solid": 22.0, "hp": 300.0, "reach": 62.0, "skill": ["building", 0.08]},
	"torch_stand": {"name": "Torch stand", "group": "Defence", "need": {"stick": 3, "resin": 1, "clay": 1}, "room": 9.0, "solid": 5.0, "burn": 1500.0, "hp": 40.0, "flame": [0, -27, 14, 22]},
	"bridge": {"name": "Bridge", "group": "Defence", "need": {"wood": 8, "rope": 1}, "snap": "cell", "turns": 2, "flat": true, "hp": 200.0, "over": true},

	"snare": {"name": "Snare", "group": "Traps and hauling", "need": {"stick": 2, "#binding": 1}, "room": 12.0, "hp": 20.0, "trap": {"dmg": 0.0, "hold": 22.0, "small": true}},
	"pit_trap": {"name": "Pit trap", "group": "Traps and hauling", "need": {"stick": 8, "#cover": 4}, "room": 26.0, "hp": 200.0, "tool": "dig", "trap": {"dmg": 34.0, "hold": 25.0}, "flat": true},
	"deadfall": {"name": "Deadfall", "group": "Traps and hauling", "need": {"stone": 6, "stick": 3}, "room": 18.0, "hp": 200.0, "trap": {"dmg": 62.0, "small": true}},
	"sledge": {"name": "Sledge", "group": "Traps and hauling", "need": {"wood": 5, "rope": 1}, "room": 18.0, "holds": 220.0, "hp": 90.0},
})
const GROUPS := Catalog.GROUPS
const DIGGERS := ["digging_stick", "spade"]

static func name_of(kind: String) -> String: return "Fire" if kind == "campfire" else KINDS.get(kind, {}).get("name", kind.capitalize())

## Plan-local cell coordinates. Edges lie on the north or west side of each
## cell. Generate in construction order so a crew can raise the frame first.
static func pieces(kind: String) -> Array:
	var size: Array = KINDS[kind].parts
	var w: int = size[0]
	var d: int = size[1]
	var list := []
	if kind == "terrace":
		for y in range(d - 1, -1, -1):
			for x in w:
				var piece := "dock" if y else "jetty" if x else "boardwalk"
				list.append([piece, 0, Vector2i(x, y), 0])
		return list
	if kind == "yard":
		_enclose(list, w, d, "fence", "wicket", 0)
		list.append(["hayrack", 0, Vector2i(0, 0), 0])
		list.append(["water_trough", 0, Vector2i(w - 1, 0), 0])
		return list
	var loft := int(kind == "lodge")
	var masonry := kind == "granary"
	for x in w:
		for y in d: list.append(["foundation" if masonry else "floor", 0, Vector2i(x, y), 0])
	_enclose(list, w, d, "stone_wall" if masonry else "wall", "door", 0)
	if loft:
		for x in w:
			for y in d: list.append(["stairs" if x == 0 and y == 1 else "loft", 0, Vector2i(x, y), 0])
		_enclose(list, w, d, "wall", "window", 1)
		list.append(["chair", 1, Vector2i(2, 0), 1])
		list.append(["table", 0, Vector2i(1, 0), 1])
		list.append(["chest", 1, Vector2i(2, 2), 1])
	if masonry:
		list.append(["shelf", 0, Vector2i(0, 0), 0])
		list.append(["shelf", 0, Vector2i(2, 0), 0])
		list.append(["grain_mill", 0, Vector2i(1, 0), 0])
	for x in w:
		for y in d: list.append(["tile_roof" if masonry else "roof", 0, Vector2i(x, y), loft])
	return list

static func _enclose(list: Array, w: int, d: int, wall: String, door: String, level: int) -> void:
	for x in w:
		list.append([door if x == w / 2 else wall, 0, Vector2i(x, d), level])
		list.append(["window" if wall != "fence" and x == w / 2 and w > 2 else wall, 0, Vector2i(x, 0), level])
	for y in d:
		list.append([wall, 1, Vector2i(0, y), level])
		list.append(["window" if wall != "fence" and y == d / 2 else wall, 1, Vector2i(w, y), level])

static func cost(kind: String) -> Dictionary:
	if not KINDS[kind].has("parts"): return KINDS[kind].need
	var total := {}
	for p: Array in pieces(kind):
		var need: Dictionary = KINDS[p[0]].need
		for k: String in need: total[k] = total.get(k, 0) + need[k]
	return total

# ---- pictures
static var sizes := {}
static func dress(n: Node2D, name: String) -> Sprite2D:
	if sizes.is_empty(): sizes = JSON.parse_string(FileAccess.get_file_as_string("res://art/build_sizes.json"))
	# Isles with 2D views use the model preview for pieces without sprite art.
	var preview := not sizes.has(name)
	var m: Array = sizes.get(name, [1.7, 1.7, 0.5, 0.7, 1.5, 0.4, 0.5, 0.4])
	var art: Sprite2D
	for dark: bool in [true, false]:
		var s := Sprite2D.new()
		s.texture = UI.icon(name) if preview else Art.picture("build_" + name + ("_shadow" if dark else ""))
		var k := 4 if dark else 0
		var px := s.texture.get_size()
		s.scale = Vector2(m[k], m[k + 1]) * Art.M / px
		s.offset = Vector2(0.5 - m[k + 2], 0.5 - m[k + 3]) * px
		if dark: Art.as_shadow(s)
		else: s.material = Thing.dressed("still", 0)
		s.name = "Shadow" if dark else "Art"
		n.add_child(s)
		art = s
	return art
