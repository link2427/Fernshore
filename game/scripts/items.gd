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
	tagged.clear()

## Adds a recipe. need: {item: how many}; "#blade" stands for any item with the tag "blade", and which one is used changes the result.
## rule may have "at" (workstation), "skill" [name, least], "makes" (how many), "group" (heading in the crafting screen),
## "time" (seconds in a workstation), "keep" [items that are needed but not used up], "by" "sea" or "water"
static var RULES := {}
static func recipe(makes: String, need: Dictionary, rule := {}) -> void:
	RECIPES[makes] = need
	RULES[makes] = rule
	RECIPE_NOTE.get_or_add(makes, "")

## Every item with a tag, plainest first
static var tagged := {}
static func with_tag(tag: String) -> Array:
	if not tagged.has(tag): tagged[tag] = ORDER.filter(func(k: String) -> bool: return tag in DATA.get(k, {}).get("tags", []))
	return tagged[tag]

static func has_tag(item: String, tag: String) -> bool: return tag in DATA.get(item, {}).get("tags", [])
static func weight(item: String) -> float: return DATA.get(item, {}).get("weight", 0.3)
static func bulk(item: String) -> float: return DATA.get(item, {}).get("bulk", weight(item) * 1.5)

## What would be used for each need: {need: item}, or {"": why} when something is missing. choice: {need: the item somebody picked}
static func pick(need: Dictionary, bag: Dictionary, choice := {}) -> Dictionary:
	var left := bag.duplicate()
	var used := {}
	for k: String in need:
		if k.begins_with("#"): continue
		if left.get(k, 0) < need[k]: return {"": k}
		left[k] -= need[k]
		used[k] = k
	# Reserve chosen pieces before auto-filling other slots. A saved design must
	# never spend a different material if the chosen one has run out.
	var open := []
	for k: String in need:
		if not k.begins_with("#"): continue
		if not choice.has(k):
			open.append(k)
			continue
		var item: Variant = choice[k]
		if not item is String or not has_tag(item, k.substr(1)): return {"": k}
		if left.get(item, 0) < need[k]: return {"": item}
		used[k] = item
		left[item] -= need[k]
	var missing := _fit(open, 0, need, left, used)
	if missing != "": return {"": missing}
	return used

# Bone can be a blade or a shaft, fibre can be woven or used as a tie.
# Try the next acceptable material when one of those choices blocks a later part.
static func _fit(open: Array, index: int, need: Dictionary, left: Dictionary, used: Dictionary) -> String:
	if index == open.size(): return ""
	var k: String = open[index]
	var missing := k
	for item: String in with_tag(k.substr(1)):
		if left.get(item, 0) < need[k]: continue
		used[k] = item
		left[item] -= need[k]
		missing = _fit(open, index + 1, need, left, used)
		if missing == "": return ""
		left[item] += need[k]
	return missing

static func can_make(what: String, bag: Dictionary) -> bool:
	if one_only(what) and bag.get(what, 0) > 0: return false
	if RULES.get(what, {}).get("keep", []).any(func(k: String) -> bool: return bag.get(k, 0) <= 0): return false
	return not pick(RECIPES[what], bag).has("")

## Nobody carries two of a tool, except those that are thrown
static func one_only(what: String) -> bool: return TOOLS.has(what) and not DATA.get(what, {}).get("thrown", false)
