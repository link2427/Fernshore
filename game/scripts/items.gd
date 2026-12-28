class_name Items extends RefCounted
## What exists in the game: things to gather, items, food and recipes.

static var THINGS := {
	"tree": {"left": 4, "gives": "stick", "back": 300.0, "solid": 11.0, "say": "Gather sticks"},
	"bush": {"left": 3, "gives": "berries", "back": 200.0, "say": "Pick berries"},
	"tuft": {"left": 2, "gives": "fibre", "back": 160.0, "say": "Pull up fibre"},
	"rock": {"left": 4, "gives": "stone", "back": 400.0, "solid": 17.0, "say": "Break off stone"},
}
static var NAMES := {
	"berries": "Berries", "stick": "Stick", "stone": "Stone", "fibre": "Fibre", "wood": "Wood",
	"raw_meat": "Raw meat", "cooked_meat": "Cooked meat", "axe": "Axe", "spear": "Spear", "torch": "Torch",
}
static var ORDER := ["berries", "raw_meat", "cooked_meat", "stick", "wood", "stone", "fibre", "axe", "spear", "torch"]
static var FOOD := {      # calories, protein, water, room in the stomach, health
	"berries": [100.0, 1.0, 5.0, 8.0, 0.0], "raw_meat": [400.0, 35.0, 2.0, 22.0, -8.0], "cooked_meat": [500.0, 35.0, 0.0, 22.0, 4.0],
}
static var TOOLS := {     # damage, reach
	"": [6.0, 44.0], "axe": [13.0, 50.0], "spear": [20.0, 72.0], "torch": [8.0, 48.0],
}
static var RECIPES := {
	"axe": {"stick": 1, "stone": 1, "fibre": 1},
	"spear": {"stick": 2, "stone": 1, "fibre": 2},
	"torch": {"stick": 1, "fibre": 3},
	"campfire": {"stick": 4, "stone": 3},
}
static var RECIPE_NOTE := {
	"axe": "Trees also give wood while you hold it", "spear": "Hits hard and reaches far",
	"torch": "Light to carry at night", "campfire": "Cooks meat and scares off duskrunners",
}
static var FUEL := {"wood": 100.0, "stick": 30.0}
const FIRE_START := 150.0
const FIRE_MAX := 400.0

static var DATA := {}          # anything else about an item: {"weight": kilos, "medicine": {...}, "clothes": {...}, "tags": ["blade", "fibre"]}

## Adds an item. more may have: "food" [calories, protein, water, room in the stomach, health], "tool" [damage, reach], "fuel" seconds,
## and anything else, which is kept in DATA
static func add(item: String, name: String, more := {}) -> void:
	NAMES[item] = name
	if not ORDER.has(item): ORDER.append(item)
	if more.has("food"): FOOD[item] = more.food
	if more.has("tool"): TOOLS[item] = more.tool
	if more.has("fuel"): FUEL[item] = more.fuel
	var d: Dictionary = DATA.get_or_add(item, {})
	d.merge(more, true)

## Adds a recipe. need: {item: how many}. rule may have "at" (workstation), "skill" [name, least], "makes" (how many), "group" (heading in the crafting screen)
static var RULES := {}
static func recipe(makes: String, need: Dictionary, rule := {}) -> void:
	RECIPES[makes] = need
	RULES[makes] = rule

static func can_make(what: String, bag: Dictionary) -> bool:
	if TOOLS.has(what) and bag.get(what, 0) > 0: return false
	for k: String in RECIPES[what]:
		if bag.get(k, 0) < RECIPES[what][k]: return false
	return true
