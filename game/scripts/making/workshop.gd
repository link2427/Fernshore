extends RefCounted
## Material planning used by the host, the workshop preview and the HUD.
## A design stores item ids, never client-supplied multipliers or quantities.

static func requirements(item: String, choice: Dictionary) -> Dictionary:
	var need: Dictionary = Items.RECIPES[item].duplicate()
	if Items.one_only(item):
		for k: String in Catalogue.EXTRAS:
			if choice.has(k): need[k] = 1
	return need

static func valid(item: String, choice: Dictionary) -> bool:
	if not Items.RECIPES.has(item): return false
	var need := requirements(item, choice)
	for k: Variant in choice:
		if not k is String or not need.has(k) or not choice[k] is String: return false
		if k.begins_with("#"):
			if not Items.has_tag(choice[k], k.substr(1)): return false
		elif choice[k] != k: return false
	return true

## Older saves recorded a list of distinct materials in assembly order.
## Recover only complete builds, never invent materials for an unmarked tool.
static func restore(item: String, facts: Dictionary) -> Dictionary:
	if facts.has("parts") or not facts.has("of") or not Items.RECIPES.has(item) or not Items.one_only(item): return facts
	var mapped := {}
	var unused: Array = facts.of.duplicate()
	for role: String in Items.RECIPES[item]:
		for material: String in unused + facts.of:
			if material != role and not (role.begins_with("#") and Items.has_tag(material, role.substr(1))): continue
			mapped[role] = material
			unused.erase(material)
			break
		if not mapped.has(role): return facts
	if not unused.is_empty() or not valid(item, mapped): return facts
	var recovered := facts.duplicate(true)
	recovered.parts = mapped
	return recovered

static func process(item: String) -> String:
	for label: String in Catalogue.PROCESSES:
		if item in Catalogue.PROCESSES[label][1]: return label
	return ""

static func parts(item: String, bag: Dictionary, choice: Dictionary) -> Dictionary:
	var need := requirements(item, choice)
	var chosen := Items.pick(need, bag, choice)
	if not chosen.has(""): return chosen
	# Show an incomplete design even when a recipe is still out of reach.
	var left := bag.duplicate()
	for k: String in need:
		if k.begins_with("#") and not choice.has(k): continue
		var fixed: String = choice.get(k, k)
		left[fixed] = left.get(fixed, 0) - need[k]
	var result := {}
	for k: String in need:
		var i: String = choice.get(k, k)
		if k.begins_with("#") and i == k:
			var options := Items.with_tag(k.substr(1))
			i = options[0] if not options.is_empty() else ""
			for option: String in options:
				if left.get(option, 0) >= need[k]:
					i = option
					break
			left[i] = left.get(i, 0) - need[k]
		result[k] = i
	return result

static func costs(item: String, chosen: Dictionary) -> Dictionary:
	var need := requirements(item, chosen)
	var out := {}
	for k: String in need:
		var i: String = chosen[k]
		out[i] = out.get(i, 0) + need[k]
	return out

static func modifier(role: String, material: String) -> Array:
	if Catalogue.EXTRAS.has(role): return Catalogue.EXTRAS[role].get(material, [1.0, 1.0])
	return Items.DATA.get(material, {}).get("mat", [1.0, 1.0])

# Cordage and treatments are spent. Fragile edges shatter, while a damaged
# tool may still yield part of its shaft and its metal head.
static func salvage(item: String, f: Dictionary, only := "") -> Dictionary:
	var parts_used: Dictionary = f.get("parts", {})
	if parts_used.is_empty() or not valid(item, parts_used) or not Items.one_only(item): return {}
	var need := requirements(item, parts_used)
	var out := {}
	for k: String in parts_used:
		if only != "" and only != k: continue
		var i: String = parts_used[k]
		if k in ["#binding", "#finish"] or i in ["fibre", "thread", "glue", "resin", "sinew"]: continue
		var count: int = need[k]
		var wear: float = f.get("wear", 0.0)
		if wear >= 0.6 and (k in ["#blade", "#tip", "#hafting", "#grip"] and not i in ["copper_blade", "iron_blade"]): continue
		if wear >= 0.4: count = ceili(count * 0.5)
		out[i] = out.get(i, 0) + count
	return out

static func damage(item: String, f: Dictionary) -> float:
	var base: float = Items.DATA.get(item, {}).get("ranged", {}).get("damage", Items.TOOLS.get(item, [0])[0])
	return base * f.get("dmg", 1.0) * (1.0 - 0.35 * f.get("wear", 0.0))

static func life(item: String, f: Dictionary) -> int:
	return ceili(Items.DATA.get(item, {}).get("uses", 0) * f.get("last", 1.0) * (1.0 - f.get("wear", 0.0)))

static func describe(things: Dictionary) -> String:
	var names := PackedStringArray()
	for k: String in things: names.append("%d × %s" % [things[k], Items.NAMES.get(k, k).to_lower()])
	return ", ".join(names)
