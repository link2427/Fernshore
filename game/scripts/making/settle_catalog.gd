extends RefCounted
## Shared plan definitions. A cell can carry one surface, a support and a ceiling.
## "ground" excludes lofts. "span" carries a deck. "over" provides a dry crossing.

const GROUPS := ["Shelter", "Frame", "Routes", "Furnishings", "Fire and food", "Work", "Fields", "Defence", "Traps and hauling", "Plans"]
const EXTRA := {
	"foundation": {"name": "Stone footing", "group": "Frame", "need": {"stone": 5, "clay": 1}, "snap": "cell", "flat": true, "hp": 550.0, "ground": true, "over": true, "hint": "A dry base on soft ground or in shallows. Reinforces walls and posts."},
	"pillar": {"name": "Carved post", "group": "Frame", "need": {"wood": 2, "stone": 1}, "snap": "cell", "slot": "post", "span": true, "room": 9.0, "solid": 6.0, "hp": 220.0, "hint": "A central support for lofts and roofs. Spans two more tiles."},
	"beam": {"name": "Crossbeam", "group": "Frame", "need": {"wood": 3, "#binding": 2}, "snap": "edge", "turns": 2, "span": true, "hp": 160.0, "hint": "An open frame. Supports lofts and roofs on either side."},
	"stairs": {"name": "Stairs", "group": "Frame", "need": {"wood": 7, "#binding": 2}, "snap": "cell", "slot": "deck", "turns": 4, "ground": true, "span": true, "room": 16.0, "hp": 190.0, "hint": "Click to reach the landing. Extend it with loft tiles, then build upstairs."},
	"loft": {"name": "Loft floor", "group": "Frame", "need": {"wood": 3, "#binding": 1}, "snap": "cell", "slot": "deck", "ground": true, "hp": 175.0, "hint": "Place from below. Build across stairs, posts or walls, then two more tiles out."},
	"tile_roof": {"name": "Bark roof", "group": "Shelter", "need": {"clay": 5, "wood": 2}, "snap": "roof", "hp": 330.0, "hint": "Stormproof tiles. Set above a wall, post or beam."},
	"awning": {"name": "Hide awning", "group": "Shelter", "need": {"#shaft": 2, "#cover": 2}, "snap": "roof", "hp": 50.0, "hint": "Light shade on a freestanding frame. Can anchor a roof."},
	"fence": {"name": "Rail fence", "group": "Defence", "need": {"wood": 1, "#shaft": 2}, "snap": "edge", "turns": 2, "block": true, "hp": 90.0, "hint": "A low divider to keep livestock in their pen."},
	"wicket": {"name": "Hurdle gate", "group": "Defence", "need": {"wood": 2, "#binding": 2}, "snap": "edge", "turns": 2, "block": true, "opens": true, "hp": 90.0, "hint": "Click it to let people and animals through."},
	"path": {"name": "Stone path", "group": "Routes", "need": {"stone": 2}, "snap": "cell", "flat": true, "hp": 300.0, "ground": true, "pace": 1.25, "hint": "Walk and haul 25% faster across paving."},
	"boardwalk": {"name": "Raised walk", "group": "Routes", "need": {"wood": 3, "#shaft": 2}, "snap": "cell", "turns": 2, "flat": true, "over": true, "ground": true, "pace": 1.16, "hp": 160.0, "hint": "A fast wooden path over mud, rivers and open water."},
	"dock": {"name": "Dock", "group": "Routes", "need": {"wood": 5, "rope": 1}, "snap": "cell", "turns": 4, "flat": true, "over": true, "ground": true, "hp": 240.0, "hint": "Extend a dry platform over water. Supports furniture and storage."},
	"jetty": {"name": "Fishing jetty", "group": "Routes", "need": {"wood": 5, "#binding": 3}, "snap": "cell", "turns": 4, "flat": true, "over": true, "ground": true, "hp": 190.0, "hint": "Reach deeper water on foot and cast from the end."},
	"railing": {"name": "Rope rail", "group": "Routes", "need": {"#shaft": 2, "#binding": 2}, "snap": "edge", "turns": 2, "block": true, "hp": 80.0, "hint": "A lightweight barrier for decks and landings."},
	"planter": {"name": "Raised bed", "group": "Fields", "need": {"wood": 3, "clay": 1}, "room": 18.0, "hp": 120.0, "hint": "Plant seeds on a deck or indoors. Retains moisture and drains freely."},
	"cistern": {"name": "Water pit", "group": "Fields", "need": {"stone": 12, "clay": 6}, "room": 22.0, "solid": 16.0, "ground": true, "hp": 450.0, "capacity": 20.0, "hint": "Collects 20 skins of rain. Supplies adjacent channels and crops."},
	"channel": {"name": "Water channel", "group": "Fields", "need": {"stone": 2, "clay": 1}, "snap": "cell", "turns": 2, "flat": true, "ground": true, "hp": 230.0, "hint": "Connect tiles edge to edge from fresh water, a well or a tank. Waters nearby fields."},
	"drain": {"name": "Covered drain", "group": "Fields", "need": {"stone": 3, "sand": 2}, "snap": "cell", "turns": 2, "flat": true, "ground": true, "hp": 210.0, "hint": "Protects crops within two tiles from waterlogging in storms."},
	"levee": {"name": "Flood bank", "group": "Fields", "need": {"stone": 4, "clay": 4}, "snap": "edge", "turns": 2, "block": true, "ground": true, "hp": 380.0, "hint": "A bank that drains fields and reduces weather damage nearby."},
	"chimney": {"name": "Smoke stack", "group": "Shelter", "need": {"stone": 6, "clay": 4}, "room": 12.0, "solid": 8.0, "hp": 360.0, "hint": "Vents smoke from every fire in the room."},
	"lamp": {"name": "Fat lamp", "group": "Furnishings", "need": {"wood": 2, "resin": 1, "clay": 1}, "room": 9.0, "solid": 5.0, "burn": 2400.0, "hp": 75.0, "flame": [0, -25, 12, 18], "hint": "Add fuel for light at night. Holds a long reserve."},
	"bench": {"name": "Bench", "group": "Furnishings", "need": {"wood": 3}, "room": 15.0, "hp": 105.0, "seat": true, "hint": "Click to rest here and catch your breath. A nearby table extends the benefit."},
	"chair": {"name": "Stump seat", "group": "Furnishings", "need": {"wood": 2}, "room": 11.0, "hp": 80.0, "seat": true, "hint": "Click to rest. A nearby table extends the benefit."},
	"rug": {"name": "Hide rug", "group": "Furnishings", "need": {"#weave": 6, "#binding": 2}, "snap": "cell", "slot": "rug", "flat": true, "hp": 55.0, "hint": "Insulates the floor, adding warmth to a sheltered room."},
	"shelf": {"name": "Larder shelf", "group": "Furnishings", "need": {"wood": 4}, "room": 14.0, "solid": 9.0, "holds": 90.0, "cold": 12.0, "hp": 90.0, "hint": "A cool shelf for preserving ingredients."},
	"wardrobe": {"name": "Clothes rail", "group": "Furnishings", "need": {"wood": 7, "#binding": 1}, "room": 18.0, "solid": 13.0, "holds": 280.0, "hp": 135.0},
	"basket_store": {"name": "Lidded basket", "group": "Furnishings", "need": {"#weave": 5}, "room": 11.0, "solid": 7.0, "holds": 65.0, "hp": 55.0},
	"woodpile": {"name": "Timber rack", "group": "Work", "need": {"wood": 3, "rope": 1}, "room": 20.0, "solid": 13.0, "holds": 360.0, "hp": 155.0},
	"butcher_block": {"name": "Cutting block", "group": "Work", "need": {"wood": 4, "#blade": 1}, "room": 16.0, "solid": 12.0, "hp": 140.0, "process": ["small_game", 1, {"raw_meat": 2, "hide": 1, "bone": 1, "sinew": 1}, 12.0], "hint": "Click it with small game in your bag. Yields two cuts, a hide, bone and sinew."},
	"grain_mill": {"name": "Quern", "group": "Work", "need": {"stone": 6, "wood": 3}, "room": 16.0, "solid": 11.0, "wide": 2, "hp": 260.0, "process": ["grain", 2, {"flour": 3}, 10.0], "hint": "Click to mill two grain into three flour. Handles two batches at once."},
	"bakery": {"name": "Bread oven", "group": "Work", "need": {"stone": 12, "clay": 8, "wood": 5}, "room": 24.0, "solid": 18.0, "at": ["oven", "campfire", "hearth"], "wide": 3, "burn": 2100.0, "hp": 400.0, "flame": [0, 10, 15, 18], "heat": 14.0, "hint": "A three-batch oven with a hearth and an open flame."},
	"smithy": {"name": "Copper hearth", "group": "Work", "need": {"stone": 12, "clay": 5, "copper": 2, "leather": 2}, "room": 26.0, "solid": 20.0, "at": ["forge", "anvil", "kiln"], "wide": 3, "burn": 1600.0, "hp": 480.0, "flame": [3, -5, 22, 22], "heat": 16.0, "skill": ["smithing", 0.04], "hint": "A forge, anvil and kiln with room for three jobs."},
	"rain_barrel": {"name": "Rain jar", "group": "Fields", "need": {"wood": 4, "resin": 1}, "room": 14.0, "solid": 10.0, "ground": true, "hp": 115.0, "capacity": 6.0, "hint": "Collects six skins of rain. Leave uncovered or fill by hand."},
	"feeding_trough": {"name": "Feed trough", "group": "Fields", "need": {"wood": 3}, "room": 15.0, "solid": 9.0, "ground": true, "hp": 90.0, "fodder": ["grain", "greens", "tuber"], "hint": "Click to leave grain, greens or tubers for hungry tame animals."},
	"water_trough": {"name": "Water trough", "group": "Fields", "need": {"wood": 3, "clay": 2}, "room": 16.0, "solid": 10.0, "ground": true, "hp": 130.0, "fodder": ["waterskin_full", "waterskin_clean"], "hint": "Pour a waterskin or collect rain. Helps hurt animals recover."},
	"hayrack": {"name": "Hay rack", "group": "Fields", "need": {"wood": 3, "#binding": 2}, "room": 16.0, "solid": 8.0, "ground": true, "hp": 105.0, "fodder": ["straw", "greens"], "hint": "Stock with straw or greens to feed grazing animals."},
	"salt_lick": {"name": "Salt lick", "group": "Fields", "need": {"stone": 2, "salt": 2}, "room": 10.0, "solid": 6.0, "ground": true, "hp": 180.0, "fodder": ["salt"], "hint": "Add salt. Tame animals gain trust when they visit."},
	"barricade": {"name": "Barricade", "group": "Defence", "need": {"wood": 3, "#shaft": 3}, "snap": "edge", "turns": 2, "block": true, "hp": 200.0, "hint": "A spiked wall that wounds attacking animals."},
	"brazier": {"name": "Clay fire bowl", "group": "Defence", "need": {"stone": 5, "clay": 4, "wood": 1}, "room": 15.0, "solid": 10.0, "burn": 1500.0, "hp": 220.0, "flame": [0, -11, 22, 35], "heat": 16.0, "smoke": 0.5, "hint": "Burn fuel to warm a room and frighten animals."},
	"banner": {"name": "Painted hide", "group": "Furnishings", "need": {"#shaft": 2, "cloth": 1}, "room": 10.0, "hp": 80.0, "hint": "Click to find the nearest shared building project."},
	"totem": {"name": "Carved totem", "group": "Furnishings", "need": {"wood": 5, "bone": 2}, "room": 11.0, "solid": 7.0, "hp": 150.0, "hint": "Click to set your home at this landmark."},
	"yard": {"name": "Animal pen", "group": "Plans", "need": {}, "parts": [4, 3], "hint": "A fenced yard with a gate, hay rack and water trough."},
	"granary": {"name": "Storehouse", "group": "Plans", "need": {}, "parts": [3, 2], "hint": "Stone walls, tile roof, two larder shelves and a hand mill."},
	"lodge": {"name": "Loft house", "group": "Plans", "need": {}, "parts": [3, 3], "hint": "A timber house with stairs, a furnished loft and an upper roof."},
	"terrace": {"name": "Fishing pier", "group": "Plans", "need": {}, "parts": [2, 3], "hint": "Four dock tiles, a landing and a jetty. Aim inland at the shore."},
}

static func join(kinds: Dictionary) -> Dictionary:
	kinds.merge(EXTRA.duplicate(true))
	for k: String in ["hut", "longhouse"]: kinds[k].group = "Plans"
	for k: String in ["bed", "chest", "table"]: kinds[k].group = "Furnishings"
	for k: String in ["plot", "beehive", "nest_box", "well"]: kinds[k].group = "Fields"
	kinds.bridge.group = "Routes"
	kinds.table.hint = "Place a seat nearby to double the duration of a rest."
	kinds.roof.hint = "Thatch supported by a wall, post or beam. Can extend two tiles."
	kinds.gate.hint = "A wide gate for palisades. Click to open or close it."
	for k: String in ["wall", "stone_wall", "door", "window"]: kinds[k].span = true
	for k: String in ["floor", "well", "plot", "fish_trap", "cellar", "shipyard", "watchtower", "pit_trap", "snare", "deadfall", "bridge", "sledge", "leanto"]: kinds[k].ground = true
	for k: String in kinds:
		var b: Dictionary = kinds[k]
		if not b.has("snap") and not b.has("turns"): b.turns = 4
	return kinds
