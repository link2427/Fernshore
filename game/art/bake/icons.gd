extends RefCounted
## The picture of every item, as a small sculpture. made.gd takes the photos.

const K = preload("res://art/bake/sculpt_kit.gd")
const MEAT := Color(0.42, 0.055, 0.045)
const COOKED := Color(0.24, 0.10, 0.045)
const FAT := Color(0.75, 0.62, 0.42)
const FLINT := Color(0.085, 0.09, 0.105)
const OBSID := Color(0.03, 0.027, 0.045)
const CLOTH := Color(0.50, 0.43, 0.29)
const FURRY := Color(0.24, 0.155, 0.09)
const GREEN := Color(0.15, 0.27, 0.05)
const BERRY := Color(0.42, 0.03, 0.05)
const GOLD := Color(0.60, 0.33, 0.05)
const WATER := Color(0.10, 0.25, 0.34)

const LIST := {
	"stick": ["sticks", K.BARKY, 0.075, 3], "bamboo": ["bamboo"], "wood": ["logs"], "fibre": ["bundle", Color(0.42, 0.42, 0.16)], "reed": ["reeds", Color(0.26, 0.33, 0.10)], "bark": ["bark"], "big_leaf": ["leaves", GREEN, 1, 0.42], "moss": ["heap", Color(0.13, 0.20, 0.03), K.FUR, 0.0],
	"resin": ["drops", Color(0.62, 0.27, 0.02)], "flax": ["flax"], "straw": ["bundle", K.THATCH], "stone": ["rocks", K.STONE, K.STONE], "flint": ["shard", FLINT, 0.6], "obsidian": ["shard", OBSID, 1.0], "clay": ["lump", K.WETCLAY], "sand": ["heap", Color(0.62, 0.50, 0.32), K.EARTH, 0.0],
	"salt": ["heap", Color(0.80, 0.80, 0.78), K.EARTH, 1.0], "copper_ore": ["ore", Color(0.10, 0.42, 0.30)], "iron_ore": ["ore", Color(0.45, 0.14, 0.05)], "coal": ["rocks", Color(0.035, 0.035, 0.04), Color(0.05, 0.05, 0.055)], "charcoal": ["sticks", Color(0.03, 0.03, 0.032), 0.13, 3],
	"ash": ["heap", Color(0.36, 0.35, 0.34), K.EARTH, 0.0], "compost": ["heap", K.SOIL, K.EARTH, 2.0], "bone": ["bones"], "claw": ["claw", Color(0.10, 0.08, 0.07)], "tooth": ["claw", K.BONE], "shell": ["shell"], "hide": ["skin", K.HIDE, true, K.SOFT], "leather": ["skin", K.LEATHER, false, K.SOFT], "fur": ["skin", FURRY, true, K.FUR],
	"leather_strip": ["coil", K.LEATHER, K.SOFT], "sinew": ["coil", Color(0.62, 0.52, 0.36), K.STRAW], "feather": ["feather"], "beeswax": ["comb", false], "dung": ["dung"], "small_game": ["critter"], "rope": ["coil", K.CORD, K.ROPE], "thread": ["spool"], "cloth": ["folded", CLOTH, K.CLOTH], "mat": ["rolled"],
	"flint_blade": ["knapped", FLINT, 0.6], "obsidian_blade": ["knapped", OBSID, 1.0], "raw_brick": ["bricks", K.WETCLAY], "brick": ["bricks", K.FIRED], "copper": ["bars", K.COPPER], "iron_bloom": ["bloom"], "iron": ["bars", K.IRON], "copper_blade": ["metal_blade", K.COPPER], "iron_blade": ["metal_blade", K.IRON],
	"nails": ["nails"], "tallow": ["bowl", FAT, "flat"], "glue": ["bowl", Color(0.42, 0.22, 0.06), "flat"], "poison": ["vial", Color(0.16, 0.30, 0.05)], "raw_pot": ["pot", K.WETCLAY, Color(0.05, 0.035, 0.03), ""], "clay_pot": ["pot", K.FIRED, Color(0.05, 0.03, 0.02), ""], "copper_pot": ["pot", K.COPPER, Color(0.10, 0.045, 0.03), "metal"],
	"waterskin": ["skin_bag", false, Color.BLACK], "waterskin_full": ["skin_bag", true, Color(0.16, 0.26, 0.16)], "waterskin_clean": ["skin_bag", true, Color(0.10, 0.38, 0.58)], "basket": ["basket"], "bark_map": ["bark_map"],
	"herb": ["herb", GREEN], "dried_herb": ["herb", Color(0.30, 0.27, 0.10)], "bandage": ["bandage"], "splint": ["splint"], "poultice": ["poultice"],
	"clean_bandage": ["coil", Color(0.86, 0.84, 0.78), K.CLOTH], "suture": ["coil", Color(0.80, 0.70, 0.52), K.STRAW], "bone_poultice": ["bowl", Color(0.30, 0.20, 0.36), "leaf"], "salve": ["bowl", Color(0.78, 0.52, 0.14), "flat"], "driftwood": ["sticks", Color(0.50, 0.46, 0.40), 0.11, 2],
	"fever_tea": ["bowl", Color(0.46, 0.22, 0.05), "leaf"], "chest_tea": ["bowl", Color(0.12, 0.30, 0.20), "leaf"], "gut_tea": ["bowl", Color(0.40, 0.40, 0.22), "leaf"], "sleep_tea": ["bowl", Color(0.26, 0.14, 0.34), "leaf"],
	"grain_seed": ["pouch", Color(0.56, 0.38, 0.13), 0.055], "bean_seed": ["pouch", Color(0.42, 0.09, 0.05), 0.08], "squash_seed": ["pouch", Color(0.72, 0.62, 0.42), 0.075], "tuber_seed": ["pouch", Color(0.42, 0.26, 0.13), 0.12], "flax_seed": ["pouch", Color(0.20, 0.09, 0.03), 0.05], "herb_seed": ["pouch", Color(0.12, 0.15, 0.05), 0.045], "bait": ["bait"],
	"berries": ["berries"], "raw_meat": ["steak", MEAT, FAT], "cooked_meat": ["steak", COOKED, Color(0.42, 0.24, 0.10)], "animal_fat": ["fat"], "organs": ["organs", Color(0.30, 0.035, 0.035)], "egg": ["eggs", 2, Color(0.66, 0.60, 0.46)], "milk": ["pot", K.FIRED, Color(0.86, 0.84, 0.76), ""], "honey": ["comb", true], "coconut": ["coconut"], "nuts": ["nuts", Color(0.30, 0.16, 0.06)],
	"mushroom": ["mushroom", Color(0.36, 0.17, 0.08)], "greens": ["leaves", Color(0.17, 0.33, 0.05), 5, 0.22], "wild_root": ["root", Color(0.52, 0.36, 0.20)], "seaweed": ["seaweed"], "tuber": ["tubers", Color(0.40, 0.25, 0.13)], "squash": ["squash", Color(0.62, 0.26, 0.03)], "beans": ["nuts", Color(0.40, 0.08, 0.045)], "grain": ["grain"], "flour": ["bowl", Color(0.78, 0.72, 0.58), "heap"], "dough": ["loaf", Color(0.68, 0.58, 0.40), 0],
	"river_fish": ["fish", Color(0.27, 0.30, 0.14), Color(0.50, 0.46, 0.30)], "sea_fish": ["fish", Color(0.10, 0.20, 0.30), Color(0.58, 0.60, 0.60)], "eel": ["eel"], "crab": ["crab", Color(0.22, 0.17, 0.10)], "mussels": ["mussels", Color(0.04, 0.05, 0.09)],
	"cooked_fish": ["fish", Color(0.32, 0.15, 0.05), Color(0.48, 0.27, 0.10)], "cooked_organs": ["organs", Color(0.17, 0.075, 0.04)], "cooked_egg": ["fried_egg"], "cooked_crab": ["crab", Color(0.55, 0.09, 0.03)], "cooked_mussels": ["bowl", Color(0.05, 0.05, 0.08), "mussels"], "baked_tuber": ["split_tuber"], "roast_squash": ["squash_half", false], "roast_mushroom": ["mushroom", Color(0.17, 0.085, 0.04)], "roast_nuts": ["nuts", Color(0.13, 0.065, 0.03)],
	"meat_stew": ["bowl", Color(0.22, 0.08, 0.03), "stew"], "hearty_stew": ["bowl", Color(0.28, 0.11, 0.025), "hearty"], "fish_soup": ["bowl", Color(0.58, 0.46, 0.27), "fish"], "veg_soup": ["bowl", Color(0.40, 0.25, 0.04), "veg"], "bean_pot": ["bowl", Color(0.22, 0.05, 0.025), "beans"], "bone_broth": ["bowl", Color(0.45, 0.28, 0.09), "bone"], "porridge": ["bowl", Color(0.60, 0.48, 0.30), "heap"], "sweet_porridge": ["bowl", Color(0.60, 0.48, 0.30), "berries"], "berry_jam": ["bowl", BERRY, "flat"],
	"flatbread": ["flatbread"], "bread": ["loaf", Color(0.40, 0.19, 0.06), 3], "honey_cake": ["cake"], "meat_pie": ["pie"], "omelette": ["omelette"], "stuffed_squash": ["squash_half", true], "herb_tea": ["bowl", Color(0.22, 0.24, 0.04), "leaf"], "odd_stew": ["bowl", Color(0.17, 0.17, 0.09), "stew"], "burnt_food": ["rocks", Color(0.03, 0.025, 0.022), Color(0.07, 0.045, 0.03)], "rotten_food": ["rotten"],
	"dried_meat": ["strips", Color(0.22, 0.05, 0.03)], "smoked_meat": ["ham"], "salted_meat": ["steak", Color(0.38, 0.11, 0.09), Color(0.80, 0.78, 0.74)], "dried_fish": ["split_fish", Color(0.52, 0.40, 0.22)], "smoked_fish": ["split_fish", Color(0.33, 0.14, 0.035)], "salted_fish": ["split_fish", Color(0.62, 0.61, 0.56)], "dried_berries": ["nuts", Color(0.17, 0.02, 0.035)], "dried_mushroom": ["mushroom_slices"],
	"pemmican": ["bars", Color(0.27, 0.11, 0.06)], "cheese": ["cheese"], "yoghurt": ["bowl", Color(0.84, 0.82, 0.74), "berries"], "sour_greens": ["jar", Color(0.30, 0.34, 0.08)], "berry_wine": ["jar", BERRY], "mead": ["jar", GOLD],
	"axe": ["tool", "axe"], "spear": ["tool", "spear"], "torch": ["tool", "torch"], "knife": ["tool", "knife"], "pickaxe": ["tool", "pick"], "hammer": ["tool", "hammer"], "digging_stick": ["tool", "stick"], "spade": ["tool", "spade"], "sickle": ["tool", "sickle"], "saw": ["tool", "saw"], "club": ["tool", "club"], "fishing_rod": ["tool", "rod"],
	"bow": ["bow", false], "longbow": ["bow", true], "sling": ["sling"], "atlatl": ["tool", "atlatl"], "blowgun": ["tool", "blowgun"], "bola": ["bola"], "arrow": ["arrows", 3, FLINT], "dart": ["arrows", 1, K.BONE], "poison_dart": ["arrows", 4, Color(0.20, 0.42, 0.05)],
	"leaf_hat": ["hat", GREEN, K.PLAIN, "brim"], "fur_hat": ["hat", FURRY, K.FUR, "flaps"], "leather_cap": ["hat", K.LEATHER, K.SOFT, "cap"], "bone_helmet": ["hat", K.BONE, K.SOFT, "bone"], "copper_helmet": ["hat", K.COPPER, K.METAL, "cap"],
	"fibre_shirt": ["shirt", Color(0.40, 0.38, 0.16), K.STRAW, ""], "cloth_shirt": ["shirt", CLOTH, K.CLOTH, ""], "hide_tunic": ["shirt", K.HIDE, K.SOFT, "belt"], "leather_coat": ["shirt", K.LEATHER, K.SOFT, "long"], "fur_coat": ["shirt", FURRY, K.FUR, "long"], "bone_armour": ["shirt", K.LEATHER, K.SOFT, "ribs"], "copper_armour": ["shirt", K.LEATHER, K.SOFT, "scales"],
	"fibre_skirt": ["skirt"], "cloth_trousers": ["trousers", CLOTH, K.CLOTH], "leather_trousers": ["trousers", K.LEATHER, K.SOFT], "fur_trousers": ["trousers", FURRY, K.FUR], "sandals": ["shoes", K.CORD, K.WEAVE, 0], "leather_boots": ["shoes", K.LEATHER, K.SOFT, 1], "fur_boots": ["shoes", FURRY, K.FUR, 2], "leather_gloves": ["gloves", K.LEATHER, K.SOFT, true], "fur_mittens": ["gloves", FURRY, K.FUR, false],
	"reed_cloak": ["cloak", Color(0.38, 0.34, 0.14), K.STRAW], "leather_cloak": ["cloak", K.LEATHER, K.SOFT], "fur_cloak": ["cloak", FURRY, K.FUR], "back_basket": ["pack", "basket"], "hide_pack": ["pack", "hide"], "framed_pack": ["pack", "frame"],
	"campfire": ["fire"], "unknown": ["covered"],
	"crystal": ["shard", Color(0.42, 0.62, 0.78), 1.0], "ice": ["shard", Color(0.72, 0.84, 0.90), 1.0], "glowcap": ["mushroom", Color(0.10, 0.62, 0.58)], "cap_flesh": ["steak", Color(0.62, 0.56, 0.50), Color(0.30, 0.42, 0.42)], "cave_fish": ["fish", Color(0.74, 0.66, 0.64), Color(0.84, 0.80, 0.78)],
	"ember": ["pouch", Color(0.95, 0.30, 0.04), 0.10], "piton": ["nails"], "thick_hide": ["skin", Color(0.26, 0.20, 0.13), true, K.SOFT], "marrow": ["bowl", Color(0.78, 0.60, 0.40), "bone"], "king_tooth": ["claw", Color(0.80, 0.70, 0.50)],
	"egg_fernback": ["eggs", 1, Color(0.5, 0.56, 0.34)], "egg_duskrunner": ["eggs", 1, Color(0.46, 0.3, 0.2)], "egg_thornwall": ["eggs", 1, Color(0.62, 0.44, 0.26)], "egg_longshade": ["eggs", 1, Color(0.52, 0.62, 0.68)], "egg_palecrest": ["eggs", 1, Color(0.8, 0.82, 0.84)], "egg_gloomfang": ["eggs", 1, Color(0.26, 0.24, 0.32)], "egg_skyrake": ["eggs", 1, Color(0.74, 0.52, 0.34)], "egg_nestrobber": ["eggs", 1, Color(0.2, 0.52, 0.54)], "egg_mirehorn": ["eggs", 1, Color(0.42, 0.46, 0.24)], "egg_bellower": ["eggs", 1, Color(0.42, 0.62, 0.3)], "egg_rotback": ["eggs", 1, Color(0.56, 0.36, 0.34)], "egg_ashstrider": ["eggs", 1, Color(0.62, 0.3, 0.1)],
	"slot_head": ["hat", K.STONE, K.PLAIN, "cap"], "slot_body": ["shirt", K.STONE, K.PLAIN, ""], "slot_legs": ["trousers", K.STONE, K.PLAIN], "slot_feet": ["shoes", K.STONE, K.PLAIN, 1], "slot_hands": ["gloves", K.STONE, K.PLAIN, true], "slot_cloak": ["cloak", K.STONE, K.PLAIN], "slot_back": ["pack", "hide"],
}

func V(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)

# ---- materials
func sticks(s: K, col: Color, r: float, n: int) -> void:
	for i in n:
		var a := -0.5 + i * 0.42 / maxf(1.0, n * 0.5)
		var w := V(cos(a), 0, sin(a) * -1.0)
		s.rod(-w * 0.95 + V(0, r + i * r * 1.6, 0), w * 0.95 + V(0, r + i * r * 1.6, 0), r, r * 0.75, s.vary(col), K.BARK)
		if r < 0.1: s.rod(w * 0.25 + V(0, r + i * r * 1.6, 0), w * 0.5 + V(0.05, 0.22 + i * 0.1, 0.1), r * 0.6, r * 0.4, col, K.BARK)
func bamboo(s: K) -> void:
	for i in 3:
		var o := V(0, 0.1 + 0.02 * i, -0.24 + i * 0.24)
		var col := s.vary(Color(0.36, 0.38, 0.10), 0.15)
		s.rod(o + V(-0.95, 0, -0.2), o + V(0.95, 0, 0.2), 0.10, 0.09, col, K.PLAIN).gloss(0.3)
		for k in 4: s.ring(o + V(-0.95, 0, -0.2).lerp(V(0.95, 0, 0.2), 0.14 + k * 0.24), V(1, 0, 0.2), 0.095, 0.018, col.darkened(0.35), K.PLAIN)
func logs(s: K) -> void:
	s.at = Transform3D(Basis(Vector3.UP, 0.75), Vector3.ZERO)
	for i: Array in [[V(0, 0.2, 0.26), 0.2], [V(0, 0.2, -0.2), 0.21], [V(0.02, 0.54, 0.03), 0.19]]:
		s.tube(i[0] + V(-0.8, 0, -0.12), i[0] + V(0.8, 0, 0.12), i[1], i[1], s.vary(K.BARKY), K.BARK)
		for e: float in [-1, 1]:
			s.tube(i[0] + V(0.8, 0, 0.12) * e, i[0] + V(0.815, 0, 0.122) * e, i[1] * 0.86, i[1] * 0.86, K.PALE.lightened(0.1), K.PLAIN)
			s.ring(i[0] + V(0.815, 0, 0.122) * e, V(1, 0, 0.15), i[1] * 0.45, 0.012, K.BARKY, K.PLAIN)
	s.at = Transform3D()
func bundle(s: K, col: Color) -> void:
	for i in 26:
		var a := i * 2.4
		var r := sqrt(i / 26.0) * 0.17
		var o := V(0, cos(a) * r + 0.2, sin(a) * r)
		s.rod(o * 1.0 + V(-0.05, 0, 0), V(0.9 + s.rnd() * 0.08, 0.2 + cos(a) * r * 2.2, sin(a) * r * 2.6 - 0.25), 0.025, 0.008, s.vary(col, 0.3), K.STRAW)
		s.rod(o * 1.0 + V(0.05, 0, 0), V(-0.9 + s.rnd() * 0.08, 0.2 + cos(a) * r * 2.2, sin(a) * r * 2.6 + 0.25), 0.028, 0.012, s.vary(col, 0.3), K.STRAW)
	s.rope_round(V(0, 0.2, 0), V(1, 0, 0), 0.20, 4, 0.03, K.CORD.darkened(0.3))
func reeds(s: K, col: Color) -> void:
	for i in 7:
		var x := -0.36 + i * 0.12
		s.rod(V(x * 0.5, 0, 0), V(x * 1.7, 1.5 + s.rnd() * 0.15, -0.1), 0.028, 0.018, s.vary(col), K.WOOD)
		if i % 2 == 0: s.rod(V(x * 1.5, 1.22, -0.08), V(x * 1.68, 1.5, -0.1), 0.06, 0.055, Color(0.19, 0.085, 0.03), K.FUR)
		else: s.blade(V(x * 0.6, 0.2, 0.05), V(x * 2.4, 1.15, 0.1), 0.05, 0.01, s.vary(col), K.PLAIN)
	s.rope_round(V(0, 0.35, 0), V(0, 1, 0), 0.17, 3, 0.03)
func bark(s: K) -> void:
	for i in 2:
		s.at = Transform3D(Basis(Vector3.UP, 0.35 - i * 0.7), V(0, i * 0.18, i * -0.12))
		s.tube(V(-0.8, 0.22, 0), V(0.8, 0.22, 0), 0.34, 0.31, s.vary(K.BARKY.lightened(0.05)), K.BARK)
		s.tube(V(-0.9, 0.28, 0.06), V(0.9, 0.28, 0.06), 0.28, 0.26, K.PALE, K.WOOD).cut()
		s.box(V(0, 0.72, 0.1), V(0.95, 0.34, 0.6), K.PALE, K.WOOD).cut()
	s.at = Transform3D()
func leaves(s: K, col: Color, n: int, w: float) -> void:
	for i in n:
		var a := (i - (n - 1) * 0.5) * 0.55
		var tip := V(sin(a) * 1.0, cos(a) * 1.1, 0.1 + 0.08 * (i % 2))
		s.blade(V(0, 0.1, 0), tip, w, 0.035, s.vary(col, 0.2), K.PLAIN, V(0, 0.3, 1)).gloss(0.25)
		s.rod(V(0, -0.25, 0), tip * 0.93 + V(0, 0, 0.03), 0.022, 0.008, col.lightened(0.18), K.PLAIN)
		if n == 1:
			for k in 5:
				for sd: float in [-1, 1]: s.rod(V(0, 0.25 + k * 0.15, 0.03), V(sd * (0.36 - k * 0.045), 0.42 + k * 0.16, 0.035), 0.010, 0.006, col.lightened(0.14), K.PLAIN)
func heap(s: K, col: Color, pat: int, more: float) -> void:
	s.egg(V(0, 0, 0), V(0.85, 0.52, 0.7), col, pat)
	s.egg(V(-0.3, 0, 0.3), V(0.5, 0.32, 0.4), col, pat, 0.15)
	s.egg(V(0.35, 0, 0.15), V(0.5, 0.38, 0.45), col, pat, 0.15)
	s.box(V(0, -0.5, 0), V(1.5, 0.5, 1.5), col, K.PLAIN).cut()
	if more == 1.0:
		for i in 14: s.box(V(s.rnd() * 0.6, 0.34 + s.rnd() * 0.12, 0.25 + s.rnd() * 0.3), V(0.05, 0.05, 0.05), col, K.GLASS, s.rnd() * 3, s.rnd() * 3, 0, 0.005)
	if more == 2.0:
		for i in 9: s.rod(V(s.rnd() * 0.6, 0.38, s.rnd() * 0.4), V(s.rnd() * 0.6, 0.42, 0.2 + s.rnd() * 0.4), 0.02, 0.012, K.THATCH, K.STRAW)
		s.blade(V(0, 0.42, 0.1), V(-0.4, 0.62, 0.35), 0.12, 0.02, GREEN)
func drops(s: K, col: Color) -> void:
	for i: Array in [[V(-0.25, 0.28, 0), 0.34], [V(0.32, 0.24, 0.12), 0.27], [V(0.05, 0.6, -0.08), 0.24], [V(-0.12, 0.13, 0.42), 0.16]]: s.egg(i[0], V(i[1], i[1] * 0.92, i[1]), s.vary(col, 0.15), K.GLASS, 0.10).glow(0.25)
func flax(s: K) -> void:
	for i in 8:
		var x := (i - 3.5) * 0.09
		s.rod(V(x * 0.4, 0, 0), V(x * 2.4, 1.3 + 0.1 * (i % 3), 0), 0.018, 0.012, Color(0.25, 0.34, 0.10), K.PLAIN)
		for k in 5: s.egg(V(x * 2.4, 1.33 + 0.1 * (i % 3), 0.02) + V(cos(k * 1.257), sin(k * 1.257), 0) * 0.055, V(0.05, 0.05, 0.02), Color(0.16, 0.24, 0.62), K.PLAIN)
		s.ball(V(x * 2.4, 1.33 + 0.1 * (i % 3), 0.05), 0.022, GOLD)
	s.rope_round(V(0, 0.42, 0), V(0, 1, 0), 0.14, 3, 0.025)
func rocks(s: K, one_: Color, two_: Color) -> void:
	s.egg(V(-0.2, 0.32, -0.05), V(0.5, 0.38, 0.42), one_, K.ROCK, 0, 0.4)
	s.egg(V(0.42, 0.22, 0.12), V(0.34, 0.26, 0.3), two_, K.ROCK, 0, 0.9)
	s.egg(V(0.0, 0.15, 0.46), V(0.24, 0.17, 0.2), one_, K.ROCK)
func lump(s: K, col: Color) -> void:
	s.egg(V(0, 0.32, 0), V(0.62, 0.38, 0.5), col, K.SOFT)
	s.egg(V(0.35, 0.25, 0.2), V(0.36, 0.28, 0.34), col, K.SOFT, 0.2)
	s.egg(V(-0.28, 0.5, 0.05), V(0.32, 0.25, 0.3), col, K.SOFT, 0.2)
	s.gloss(0.3)
func shard(s: K, col: Color, shine: float) -> void:
	for i: Array in [[V(-0.18, 0.4, 0), V(0.42, 0.52, 0.26), 0.3, 0.35], [V(0.42, 0.25, 0.2), V(0.26, 0.34, 0.18), -0.5, -0.4]]:
		s.box(i[0], i[1], col, K.GLASS, i[2], -0.3, i[3], 0.03).gloss(shine)
		for k in 5: s.box(i[0] + V(i[1].x * 1.15 * cos(k * 1.26 + 0.4), i[1].y * 1.15 * sin(k * 1.26 + 0.4), 0.22), V(0.3, 0.3, 0.14), col.lightened(0.12), K.GLASS, k * 1.7, 0.7, k * 2.2 + 0.5, 0.01).cut().gloss(shine)
func ore(s: K, vein: Color) -> void:
	rocks(s, Color(0.22, 0.20, 0.18), Color(0.25, 0.22, 0.20))
	for i in 15:
		var a := s.rnd() * 3.1
		var h := s.rnd(0.05, 0.8)
		s.egg(V(-0.2, 0.32, -0.05) + V(cos(a) * 0.47 * cos(h), sin(h) * 0.37, absf(sin(a)) * 0.42 * cos(h)), V(0.10, 0.07, 0.08), s.vary(vein), K.METAL, 0.02).gloss(0.35)
	for i in 4: s.egg(V(0.42 + s.rnd() * 0.2, 0.38, 0.28 + s.rnd() * 0.1), V(0.07, 0.05, 0.07), s.vary(vein), K.METAL).gloss(0.35)
func bones(s: K) -> void:
	for i in 2:
		s.at = Transform3D(Basis(Vector3.UP, 0.55 - i * 1.15), V(0, i * 0.17, 0))
		s.rod(V(-0.62, 0.13, 0), V(0.62, 0.13, 0), 0.085, 0.085, K.BONE, K.SOFT)
		for e: float in [-1, 1]:
			for z: float in [-1, 1]: s.ball(V(e * 0.70, 0.13, z * 0.10), 0.135, K.BONE, K.SOFT, 0.10)
	s.at = Transform3D()
func claw(s: K, col: Color) -> void:
	for i in 3:
		var o := V(-0.5 + i * 0.5, 0, i * 0.08)
		var was := o + V(0, 0.95, 0)
		for k in range(1, 7):
			var t := k / 6.0
			var p := o + V(0.30 * sin(t * 1.7), 0.95 - t * 1.0, 0)
			s.rod(was, p, 0.17 * (1.0 - (t - 0.166) * 0.95), 0.17 * (1.0 - t * 0.95) + 0.005, col, K.PLAIN, 0.03).gloss(0.6)
			was = p
		s.egg(o + V(0, 0.98, 0), V(0.19, 0.12, 0.17), col.lightened(0.2) if col.r < 0.2 else Color(0.45, 0.28, 0.17), K.SOFT)
func shell(s: K) -> void:
	for i in 9:
		var a := (i - 4) * 0.27
		s.rod(V(0, 0.08, 0), V(sin(a) * 0.85, 0.1 + cos(a) * 0.95, 0.12), 0.05, 0.13, Color(0.68, 0.42, 0.30) if i % 2 else Color(0.76, 0.62, 0.48), K.PLAIN, 0.05).gloss(0.35)
	s.box(V(0, 0.02, 0), V(0.24, 0.09, 0.08), Color(0.62, 0.38, 0.27), K.PLAIN, 0, 0, 0, 0.05)
func skin(s: K, col: Color, wild: bool, pat: int) -> void:
	s.box(V(0, 0.05, 0), V(0.58, 0.045, 0.62), col, pat, 0, 0, 0, 0.04)
	for x: float in [-1, 1]:
		for z: float in [-1, 1]: s.box(V(x * 0.62, 0.05, z * 0.62), V(0.30, 0.04, 0.16), col, pat, x * z * -0.75, 0, 0, 0.04, 0.14)
	if wild:
		s.box(V(0, 0.05, -0.8), V(0.16, 0.04, 0.24), col, pat, 0, 0, 0, 0.04, 0.12)
		s.rod(V(0, 0.05, 0.6), V(0.12, 0.05, 1.15), 0.06, 0.02, col, pat, 0.08)
		s.box(V(0, 0.095, 0.02), V(0.07, 0.01, 0.75), col.darkened(0.4), pat, 0, 0, 0, 0.01)
	else:
		s.tube(V(-0.6, 0.16, 0.62), V(0.6, 0.16, 0.62), 0.13, 0.13, col.lightened(0.05), pat)
		s.ring(V(0.6, 0.16, 0.62), V(1, 0, 0), 0.07, 0.015, col.darkened(0.4), K.PLAIN)
func coil(s: K, col: Color, pat: int) -> void:
	for i in 5: s.ring(V(s.rnd() * 0.03, 0.09 + i * 0.12, s.rnd() * 0.03), V(s.rnd() * 0.08, 1, s.rnd() * 0.08), 0.58 - (i % 2) * 0.05, 0.075, s.vary(col, 0.12), pat)
	s.rod(V(0.55, 0.12, 0.2), V(0.85, 0.06, 0.62), 0.07, 0.06, col, pat)
	for i in 3: s.ring(V(-0.4, 0.33, 0.40), V(0.75, 0, 0.70 + i * 0.01), 0.27 + i * 0.012, 0.04, col.lightened(0.05), pat)
func feather(s: K) -> void:
	for i in 2:
		s.at = Transform3D(Basis(Vector3.BACK, -0.5 + i * 0.75), V(-0.2 + i * 0.35, 0, -0.1 * i))
		var col := Color(0.42, 0.36, 0.28) if i == 0 else Color(0.09, 0.14, 0.17)
		s.blade(V(0, 0.15, 0), V(0, 1.5, 0), 0.24, 0.03, col, K.PLAIN)
		for k in 8: s.rod(V(0, 0.45 + k * 0.11, 0.02), V((0.21 - k * 0.012) * (1 if k % 2 else -1), 0.62 + k * 0.11, 0.025), 0.008, 0.006, col.darkened(0.5), K.PLAIN)
		s.rod(V(0, -0.2, 0.02), V(0, 1.4, 0.03), 0.026, 0.008, Color(0.72, 0.66, 0.52), K.PLAIN)
	s.at = Transform3D()
func comb(s: K, wet: bool) -> void:
	var col := Color(0.62, 0.34, 0.05) if wet else Color(0.66, 0.50, 0.16)
	s.box(V(0, 0.42, 0), V(0.66, 0.42, 0.13), col, K.SOFT, 0, -0.25, 0, 0.12).gloss(0.5)
	for x in 6:
		for y in 4:
			var p := V(-0.5 + x * 0.2 + (y % 2) * 0.1, 0.14 + y * 0.18, 0.18 - y * 0.045)
			if absf(p.x) < 0.58: s.tube(p + V(0, -0.03, -0.09), p + V(0, 0.03, 0.09), 0.076, 0.076, Color(0.42, 0.15, 0.005) if wet else Color(0.36, 0.23, 0.05), K.GLASS).cut()
	if wet:
		s.egg(V(0.32, -0.02, 0.28), V(0.09, 0.2, 0.08), Color(0.72, 0.32, 0.01), K.GLASS, 0.05).glow(0.15)
		s.egg(V(-0.15, 0.0, 0.3), V(0.4, 0.05, 0.22), Color(0.72, 0.32, 0.01), K.GLASS, 0.08).glow(0.15)
func dung(s: K) -> void:
	for i in 4: s.ring(V(0, 0.12 + i * 0.15, 0), V(0.05, 1, 0), 0.42 - i * 0.12, 0.15 - i * 0.012, Color(0.14, 0.085, 0.035), K.SOFT, 0.04)
	s.ball(V(0.02, 0.68, 0), 0.09, Color(0.14, 0.085, 0.035), K.SOFT, 0.08)
func critter(s: K) -> void:
	var col := Color(0.30, 0.25, 0.14)
	s.egg(V(0, 0.25, 0), V(0.55, 0.26, 0.28), col, K.SOFT)
	s.egg(V(0.68, 0.24, 0.05), V(0.24, 0.15, 0.16), col, K.SOFT, 0.15)
	s.rod(V(-0.45, 0.22, 0), V(-0.95, 0.12, 0.25), 0.15, 0.03, col, K.SOFT, 0.12)
	for x: float in [-0.3, 0.3]: s.rod(V(x, 0.2, 0.2), V(x + 0.08, 0.05, 0.55), 0.07, 0.035, col.darkened(0.2), K.SOFT, 0.05)
	for i in 6: s.blade(V(0.45 - i * 0.18, 0.44, -0.02), V(0.38 - i * 0.18, 0.66 - absf(i - 2.5) * 0.03, -0.05), 0.09, 0.025, Color(0.36, 0.15, 0.05), K.PLAIN)
	s.ball(V(0.76, 0.32, 0.15), 0.03, Color.BLACK, K.GLASS)
func spool(s: K) -> void:
	s.tube(V(0, 0, 0), V(0, 1.1, 0), 0.09, 0.09, K.PALE)
	for y: float in [0.12, 0.95]: s.tube(V(0, y - 0.05, 0), V(0, y + 0.05, 0), 0.4, 0.4, K.PALE)
	for i in 10: s.ring(V(0, 0.21 + i * 0.07, 0), V(0.05 * (i % 3), 1, 0), 0.30 - 0.012 * absf(i - 4.5), 0.045, s.vary(Color(0.60, 0.53, 0.36), 0.08), K.ROPE)
	s.rod(V(0.32, 0.5, 0.1), V(0.7, 0.05, 0.35), 0.02, 0.02, Color(0.60, 0.53, 0.36), K.PLAIN)
func folded(s: K, col: Color, pat: int) -> void:
	for i in 4: s.box(V(s.rnd() * 0.03, 0.09 + i * 0.17, 0), V(0.68, 0.085, 0.5), s.vary(col, 0.06), pat, 0.0, 0, 0, 0.08)
	for i in 3: s.box(V(0, 0.625 + i * 0.001, -0.3 + i * 0.3), V(0.69, 0.02, 0.035), Color(0.36, 0.11, 0.05), pat, 0, 0, 0, 0.015)
func rolled(s: K) -> void:
	s.box(V(0.1, 0.04, 0.1), V(0.75, 0.035, 0.55), Color(0.44, 0.36, 0.15), K.WEAVE, 0, 0, 0, 0.02)
	s.tube(V(-0.65, 0.24, -0.4), V(0.85, 0.24, -0.4), 0.22, 0.22, Color(0.40, 0.32, 0.13), K.WEAVE)
	s.tube(V(0.8, 0.24, -0.4), V(0.9, 0.24, -0.4), 0.13, 0.13, Color(0.1, 0.07, 0.03), K.PLAIN).cut()
func knapped(s: K, col: Color, shine: float) -> void:
	for i in 2:
		s.at = Transform3D(Basis(Vector3.BACK, 0.35 - i * 0.8), V(-0.22 + i * 0.45, 0, i * 0.12))
		s.blade(V(0, 0, 0), V(0, 1.25, 0), 0.27, 0.10, col, K.GLASS).gloss(shine)
		for k in 9:
			for sd: float in [-1, 1]: s.egg(V(sd * 0.21 * (1.0 - k * 0.075), 0.2 + k * 0.105, 0.11), V(0.085, 0.07, 0.075), col.lightened(0.10), K.GLASS).cut().gloss(shine)
	s.at = Transform3D()
func bricks(s: K, col: Color) -> void:
	for i: Array in [[V(-0.42, 0.17, 0.05), 0.0], [V(0.42, 0.17, 0.0), 0.05], [V(0.02, 0.53, 0.0), -0.12]]: s.box(i[0], V(0.40, 0.17, 0.27), s.vary(col, 0.15), K.EARTH, i[1], 0, 0, 0.04)
func bars(s: K, col: Color) -> void:
	for i: Array in [[V(0, 0.13, -0.24), 0.0], [V(0, 0.13, 0.20), 0.0], [V(0, 0.40, 0.0), 0.3]]: s.box(i[0], V(0.66, 0.12, 0.17), s.vary(col, 0.1), K.METAL if col != Color(0.27, 0.11, 0.06) else K.EARTH, i[1], 0, 0, 0.05)
func bloom(s: K) -> void:
	s.egg(V(0, 0.35, 0), V(0.62, 0.42, 0.5), Color(0.085, 0.07, 0.065), K.ROCK)
	for i in 9: s.egg(V(s.rnd() * 0.45, 0.45 + s.rnd() * 0.2, 0.3 + s.rnd() * 0.12), V(0.12, 0.05, 0.09), Color(0.75, 0.17, 0.02), K.ROCK).glow(0.7)
func metal_blade(s: K, col: Color) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, -0.6), V(-0.3, 0, 0))
	s.box(V(0, 0.1, 0), V(0.07, 0.25, 0.03), col.darkened(0.3), K.METAL)
	s.blade(V(0, 0.25, 0), V(0, 1.5, 0), 0.30, 0.055, col, K.METAL)
	s.rod(V(0, 0.3, 0.05), V(0, 1.2, 0.045), 0.022, 0.012, col.lightened(0.2), K.METAL)
	s.at = Transform3D()
func nails(s: K) -> void:
	for i in 5:
		var a := -0.7 + i * 0.42
		var w := V(cos(a), 0, sin(a))
		var o := V(s.rnd() * 0.12, 0.05 + 0.05 * i, s.rnd() * 0.2)
		s.rod(o - w * 0.55, o + w * 0.5, 0.05, 0.012, K.IRON, K.METAL)
		s.tube(o - w * 0.60, o - w * 0.54, 0.12, 0.12, K.IRON, K.METAL)

func fire(s: K) -> void:
	for i in 9: s.egg(V(cos(i * TAU / 9) * 0.72, 0.1, sin(i * TAU / 9) * 0.72), V(0.2, 0.15, 0.17), s.vary(K.STONE), K.ROCK)
	for i in 5: s.rod(V(cos(i * 1.257 + 0.3) * 0.5, 0.08, sin(i * 1.257 + 0.3) * 0.5), V(0, 0.42, 0), 0.08, 0.06, K.BARKY, K.BARK)
	s.egg(V(0, 0.50, 0.05), V(0.30, 0.42, 0.26), Color(0.95, 0.24, 0.02), K.PLAIN).glow(1.0)
	s.rod(V(0.02, 0.72, 0.05), V(-0.12, 1.35, 0.05), 0.20, 0.01, Color(0.95, 0.30, 0.02), K.PLAIN, 0.15).glow(1.0)
	s.rod(V(0.12, 0.6, 0.05), V(0.26, 1.02, 0.05), 0.14, 0.01, Color(0.95, 0.30, 0.02), K.PLAIN, 0.12).glow(1.0)
	s.egg(V(0, 0.44, 0.22), V(0.17, 0.28, 0.14), Color(1.0, 0.68, 0.10), K.PLAIN).glow(1.5)
func covered(s: K) -> void:
	bowl(s, Color(0.05, 0.04, 0.03), "")
	s.egg(V(0, 0.55, 0), V(0.80, 0.36, 0.80), CLOTH, K.CLOTH)
	s.box(V(0, 0.24, 0), V(0.62, 0.30, 0.62), CLOTH, K.PLAIN)
	s.rope_round(V(0, 0.50, 0), V(0, 1, 0), 0.80, 1, 0.045)
	s.ball(V(0, 0.93, 0), 0.10, CLOTH.lightened(0.2), K.CLOTH, 0.06)

# ---- vessels
func pot(s: K, col: Color, inside: Color, how: String) -> void:
	var pat := K.METAL if how == "metal" else K.SOFT
	s.egg(V(0, 0.45, 0), V(0.62, 0.50, 0.62), col, pat)
	s.tube(V(0, 0.80, 0), V(0, 1.02, 0), 0.40, 0.47, col, pat, 0.10)
	s.ring(V(0, 1.02, 0), V(0, 1, 0), 0.45, 0.05, col.lightened(0.06), pat)
	s.tube(V(0, 0.90 if inside.r > 0.3 else 0.35, 0), V(0, 1.2, 0), 0.38, 0.41, inside, K.PLAIN).cut()
	if inside.r > 0.3: s.gloss(0.5)
	if how == "metal":
		for x: float in [-1, 1]: s.ring(V(x * 0.60, 0.78, 0), V(0, 0, 1), 0.12, 0.03, col.darkened(0.2), pat)
	else:
		for i in 12: s.egg(V(sin(i * TAU / 12) * 0.605, 0.60, cos(i * TAU / 12) * 0.605), V(0.045, 0.05, 0.045), col.darkened(0.45), K.PLAIN)
		s.ring(V(0, 0.71, 0), V(0, 1, 0), 0.545, 0.016, col.darkened(0.5), K.PLAIN)
func jar(s: K, stain: Color) -> void:
	s.egg(V(0, 0.5, 0), V(0.50, 0.54, 0.50), K.FIRED, K.SOFT)
	s.tube(V(0, 0.95, 0), V(0, 1.15, 0), 0.26, 0.29, K.FIRED, K.SOFT, 0.08)
	s.egg(V(0, 1.18, 0), V(0.34, 0.13, 0.34), CLOTH, K.CLOTH)
	s.rope_round(V(0, 1.07, 0), V(0, 1, 0), 0.31, 2, 0.028)
	s.ring(V(0, 0.55, 0), V(0, 1, 0), 0.475, 0.05, stain, K.PLAIN).gloss(0.4)
	for i in 7: s.egg(V(sin(i * 0.9) * 0.48, 0.42 - 0.03 * (i % 3), cos(i * 0.9) * 0.48), V(0.045, 0.11, 0.045), stain, K.PLAIN, 0.03)
func bowl(s: K, col: Color, what: String) -> void:
	s.egg(V(0, 0.48, 0), V(0.80, 0.50, 0.80), K.PALE.darkened(0.25), K.WOOD)
	s.box(V(0, 0.98, 0), V(1, 0.42, 1), K.PALE, K.WOOD).cut()
	s.ring(V(0, 0.55, 0), V(0, 1, 0), 0.76, 0.045, K.PALE, K.WOOD)
	s.egg(V(0, 0.62, 0), V(0.70, 0.40, 0.70), K.DARK, K.WOOD).cut()
	s.tube(V(0, 0.2, 0), V(0, 0.50, 0), 0.60, 0.70, col, K.PLAIN).gloss(0.55)
	var bits := func(n: int, r: Vector3, c: Color, pat: int) -> void:
		for i in n:
			var a := i * 2.4 + 0.3
			var d := sqrt((i + 0.6) / n) * 0.55
			s.egg(V(cos(a) * d, 0.51, sin(a) * d), r, s.vary(c), pat, 0, a)
	match what:
		"heap": s.egg(V(0, 0.48, 0), V(0.58, 0.20, 0.58), col, K.EARTH, 0.05)
		"stew": bits.call(9, V(0.14, 0.09, 0.11), Color(0.20, 0.07, 0.035), K.SOFT)
		"hearty":
			bits.call(6, V(0.15, 0.10, 0.12), Color(0.20, 0.07, 0.035), K.SOFT)
			for i in 5: s.egg(V(cos(i * 1.3 + 1) * 0.36, 0.53, sin(i * 1.3 + 1) * 0.36), V(0.12, 0.08, 0.10), Color(0.60, 0.45, 0.18) if i % 2 else Color(0.55, 0.20, 0.02), K.PLAIN)
			for i in 6: s.blade(V(cos(i * 2.1) * 0.3, 0.60, sin(i * 2.1) * 0.3), V(cos(i * 2.1) * 0.45, 0.62, sin(i * 2.1) * 0.45 + 0.08), 0.06, 0.012, GREEN, K.PLAIN, Vector3.UP)
		"fish":
			s.egg(V(0.05, 0.52, 0.02), V(0.36, 0.09, 0.15), Color(0.50, 0.30, 0.16), K.SOFT, 0, 0.4)
			s.blade(V(-0.25, 0.54, 0.12), V(-0.56, 0.60, 0.30), 0.16, 0.03, Color(0.50, 0.30, 0.16), K.SOFT, Vector3.UP)
			bits.call(7, V(0.05, 0.03, 0.05), GREEN, K.PLAIN)
		"veg":
			for i in 11: s.egg(V(cos(i * 2.4) * (0.12 + i * 0.04), 0.51, sin(i * 2.4) * (0.12 + i * 0.04)), V(0.10, 0.06, 0.09), [Color(0.62, 0.25, 0.02), GREEN, Color(0.66, 0.55, 0.30)][i % 3], K.PLAIN)
		"beans": bits.call(26, V(0.10, 0.07, 0.07), Color(0.36, 0.07, 0.04), K.GLASS)
		"bone":
			s.rod(V(-0.42, 0.50, 0.12), V(0.42, 0.56, -0.12), 0.07, 0.07, K.BONE, K.SOFT)
			for e: float in [-1, 1]: s.ball(V(e * 0.46, 0.53 + 0.03 * e, -0.12 * e), 0.12, K.BONE, K.SOFT, 0.08)
		"berries": bits.call(9, V(0.09, 0.09, 0.09), BERRY, K.GLASS)
		"mussels":
			for i in 7: s.egg(V(cos(i * 2.4) * (0.1 + i * 0.06), 0.56, sin(i * 2.4) * (0.1 + i * 0.06)), V(0.20, 0.08, 0.11), Color(0.045, 0.05, 0.09) if i % 3 else Color(0.62, 0.32, 0.10), K.GLASS, 0, i * 1.3)
		"leaf": for i in 3: s.blade(V(-0.2 + i * 0.12, 0.52, -0.2 + i * 0.14), V(0.25 - i * 0.2, 0.54, 0.1 + i * 0.13), 0.13, 0.02, GREEN, K.PLAIN, Vector3.UP)
func vial(s: K, col: Color) -> void:
	s.egg(V(0, 0.42, 0), V(0.42, 0.42, 0.42), K.FIRED.darkened(0.3), K.SOFT)
	s.tube(V(0, 0.75, 0), V(0, 1.08, 0), 0.15, 0.19, K.FIRED.darkened(0.3), K.SOFT, 0.08)
	s.tube(V(0, 1.05, 0), V(0, 1.25, 0), 0.13, 0.15, K.PALE)
	for i in 5: s.egg(V(-0.2 + i * 0.1, 0.72 - 0.10 * (i % 2) - 0.2 * float(i == 2), 0.36), V(0.06, 0.16, 0.06), col, K.GLASS, 0.05).glow(0.3)
	s.egg(V(0.45, 0.03, 0.35), V(0.24, 0.045, 0.16), col, K.GLASS).glow(0.3)
func skin_bag(s: K, full: bool, col: Color) -> void:
	var fat := 1.0 if full else 0.62
	s.egg(V(0, 0.46, 0), V(0.50, 0.50, 0.36 * fat), K.LEATHER, K.SOFT)
	s.egg(V(0.22, 0.86, 0), V(0.24, 0.26, 0.18 * fat), K.LEATHER, K.SOFT, 0.2)
	s.rod(V(0.27, 1.0, 0), V(0.38, 1.24, 0), 0.10, 0.085, K.LEATHER, K.SOFT, 0.08)
	s.rope_round(V(0.31, 1.10, 0), V(0.4, 1, 0), 0.10, 2, 0.028)
	s.tube(V(0.38, 1.22, 0), V(0.43, 1.36, 0), 0.07, 0.08, K.PALE)
	for i in 9: s.rod(V(-0.44 + i * 0.03, 0.55 + i * 0.05, 0.12), V(-0.36 + i * 0.03, 0.53 + i * 0.05, 0.2), 0.014, 0.014, Color(0.55, 0.43, 0.26), K.PLAIN)
	if full: s.egg(V(-0.05, 0.34, 0.31), V(0.17, 0.21, 0.08), col, K.GLASS).glow(0.25)
	if full: s.rod(V(-0.05, 0.42, 0.37), V(-0.05, 0.66, 0.35), 0.07, 0.005, col, K.GLASS, 0.05).glow(0.25)
func basket(s: K) -> void:
	s.tube(V(0, 0, 0), V(0, 0.72, 0), 0.50, 0.70, Color(0.42, 0.30, 0.13), K.WEAVE)
	s.tube(V(0, 0.1, 0), V(0, 0.9, 0), 0.44, 0.64, K.DARK, K.WEAVE).cut()
	s.ring(V(0, 0.72, 0), V(0, 1, 0), 0.67, 0.06, K.CORD, K.ROPE)
	s.ring(V(0, 0.70, 0), V(0, 0, 1), 0.64, 0.045, K.CORD, K.ROPE)
func bark_map(s: K) -> void:
	s.box(V(0, 0.05, 0), V(0.85, 0.04, 0.62), Color(0.50, 0.33, 0.17), K.WOOD, 0.12, 0, 0, 0.03)
	s.tube(V(-0.88, 0.13, -0.58), V(-0.72, 0.13, 0.72), 0.12, 0.12, Color(0.30, 0.18, 0.09), K.BARK)
	var ink := Color(0.03, 0.02, 0.02)
	var was := V(-0.45, 0.1, 0.25)
	for i in 11:
		var a := i * TAU / 10 + 2.6
		var p := V(cos(a) * (0.42 + 0.09 * sin(i * 2.3)) + 0.12, 0.095, sin(a) * (0.33 + 0.06 * sin(i * 3.1)))
		if i > 0: s.rod(was, p, 0.022, 0.022, ink, K.PLAIN)
		was = p
	for i in 3: s.rod(V(-0.05 + i * 0.13, 0.095, 0.02), V(0.0 + i * 0.13, 0.095, -0.12), 0.02, 0.012, ink, K.PLAIN)
	for w: float in [-0.7, 0.7]: s.rod(V(0.3, 0.1, 0.12) - V(cos(w), 0, sin(w)) * 0.08, V(0.3, 0.1, 0.12) + V(cos(w), 0, sin(w)) * 0.08, 0.022, 0.022, Color(0.55, 0.05, 0.03), K.PLAIN)

# ---- medicine and seeds
func herb(s: K, col: Color) -> void:
	for i in 5:
		var a := (i - 2) * 0.32
		var tip := V(sin(a) * 1.0, cos(a) * 1.25, 0.05 * (i % 2))
		s.rod(V(0, -0.1, 0), tip, 0.025, 0.012, col.darkened(0.2), K.PLAIN)
		for k in 4:
			var p := tip * (0.42 + k * 0.17)
			for sd: float in [-1, 1]: s.blade(p, p + V(sd * cos(a) * 0.24, 0.14 - sd * sin(a) * 0.2, 0.06), 0.075, 0.015, s.vary(col), K.PLAIN)
		if col.g > 0.26: s.ball(tip, 0.075, Color(0.74, 0.70, 0.60), K.FUR)
	s.rope_round(V(0, 0.18, 0), V(0, 1, 0), 0.10, 3, 0.03)
func bandage(s: K) -> void:
	var col := Color(0.70, 0.64, 0.50)
	s.tube(V(-0.1, 0.42, -0.28), V(-0.1, 0.42, 0.28), 0.42, 0.42, col, K.CLOTH)
	for r: float in [0.12, 0.22, 0.32]: s.ring(V(-0.1, 0.42, 0.285), V(0, 0, 1), r, 0.016, col.darkened(0.45), K.PLAIN)
	s.box(V(0.45, 0.04, 0), V(0.55, 0.03, 0.28), col, K.CLOTH, 0, 0, 0, 0.02, 0.05)
	s.box(V(0.86, 0.05, 0), V(0.15, 0.035, 0.28), Color(0.45, 0.05, 0.04), K.CLOTH, 0, 0, 0, 0.02)
func splint(s: K) -> void:
	for z: float in [-0.2, 0.2]: s.box(V(0, 0.12 - z * 0.2, z), V(0.95, 0.06, 0.10), s.vary(K.PALE), K.WOOD, 0.06 * signf(z), 0, 0, 0.03)
	for x: float in [-0.5, 0.05, 0.6]: s.box(V(x, 0.13, 0), V(0.12, 0.14, 0.36), Color(0.66, 0.60, 0.46), K.CLOTH, 0.0, 0, 0, 0.09)
func poultice(s: K) -> void:
	s.blade(V(-0.85, 0.05, 0.1), V(0.9, 0.05, -0.1), 0.62, 0.05, GREEN, K.PLAIN, Vector3.UP)
	s.egg(V(-0.12, 0.16, 0.05), V(0.44, 0.17, 0.34), Color(0.22, 0.27, 0.07), K.EARTH)
	s.egg(V(-0.1, 0.30, 0.06), V(0.22, 0.05, 0.17), Color(0.62, 0.32, 0.03), K.GLASS).glow(0.15)
func pouch(s: K, col: Color, r: float) -> void:
	s.egg(V(-0.12, 0.42, 0), V(0.48, 0.42, 0.42), CLOTH.darkened(0.25), K.CLOTH)
	s.tube(V(-0.12, 0.76, 0), V(-0.12, 1.02, 0), 0.20, 0.34, CLOTH.darkened(0.25), K.CLOTH, 0.10)
	s.rope_round(V(-0.12, 0.80, 0), V(0, 1, 0), 0.23, 2, 0.032, K.LEATHER)
	for i in 14 if r < 0.1 else 5:
		var a := i * 2.4
		var d := sqrt((i + 0.5) / 14.0) * 0.34 if r < 0.1 else i * 0.08
		s.egg(V(0.48 + cos(a) * d, r * 0.8 + (0.09 if i < 4 else 0.0), 0.34 + sin(a) * d * 0.8), V(r * 1.35, r * 0.85, r), s.vary(col), K.GLASS, 0, a).gloss(0.35)
func bait(s: K) -> void:
	for i in 4:
		var o := V(-0.45 + i * 0.3, 0.08, -0.15 + 0.12 * (i % 2))
		for k in 7: s.rod(o + V(0.12 * sin(k * 1.1 + i), 0.03 * (k % 2), k * 0.10), o + V(0.12 * sin((k + 1) * 1.1 + i), 0.03 * ((k + 1) % 2), (k + 1) * 0.10), 0.07, 0.07, Color(0.48, 0.17, 0.13), K.ROPE, 0.03).gloss(0.4)

# ---- food
func berries(s: K) -> void:
	for i: Array in [[V(-0.32, 0.26, 0.05), 0.27], [V(0.28, 0.27, 0.15), 0.28], [V(-0.02, 0.24, 0.45), 0.24], [V(0.02, 0.62, 0.05), 0.27]]:
		s.ball(i[0], i[1], s.vary(BERRY, 0.15), K.GLASS)
		s.ball(i[0] + V(0, i[1] * 0.85, i[1] * 0.45), 0.05, Color(0.12, 0.03, 0.02), K.PLAIN)
	s.blade(V(0.05, 0.85, 0), V(0.75, 1.05, 0.12), 0.22, 0.03, GREEN)
	s.blade(V(0.0, 0.85, 0), V(-0.62, 1.12, 0.05), 0.20, 0.03, GREEN.lightened(0.05))
	s.rod(V(0, 0.8, 0), V(0.06, 1.2, -0.05), 0.03, 0.02, K.BARKY, K.WOOD)
func steak(s: K, col: Color, rim: Color) -> void:
	s.at = Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3.ZERO)
	s.egg(V(0, 0.2, 0.02), V(0.86, 0.19, 0.62), rim, K.SOFT)
	s.egg(V(0.3, 0.2, 0.2), V(0.5, 0.18, 0.46), rim, K.SOFT, 0.2)
	s.egg(V(-0.03, 0.25, 0.05), V(0.74, 0.19, 0.50), col, K.SOFT, 0.01)
	s.egg(V(0.28, 0.25, 0.20), V(0.40, 0.17, 0.36), col, K.SOFT, 0.1)
	s.tube(V(-0.35, 0.2, -0.02), V(-0.35, 0.46, -0.02), 0.15, 0.15, K.BONE, K.SOFT)
	s.tube(V(-0.35, 0.44, -0.02), V(-0.35, 0.475, -0.02), 0.08, 0.08, Color(0.32, 0.08, 0.05), K.SOFT)
	for i in 4: s.rod(V(-0.05 + i * 0.14, 0.44 - i * 0.012, -0.22 + i * 0.05), V(0.1 + i * 0.15, 0.43 - i * 0.012, 0.18 + i * 0.05), 0.016, 0.01, rim, K.PLAIN)
	s.at = Transform3D()
func fat(s: K) -> void:
	s.box(V(-0.1, 0.25, 0), V(0.52, 0.24, 0.36), FAT, K.SOFT, 0.35, 0, 0, 0.14)
	s.box(V(0.45, 0.17, 0.35), V(0.28, 0.17, 0.22), FAT.lightened(0.05), K.SOFT, -0.4, 0, 0, 0.12)
	s.egg(V(-0.15, 0.42, 0.18), V(0.32, 0.06, 0.08), Color(0.52, 0.15, 0.11), K.SOFT, 0, 0.35)
func organs(s: K, col: Color) -> void:
	s.egg(V(-0.2, 0.28, 0), V(0.55, 0.28, 0.40), col, K.SOFT).gloss(0.5)
	s.egg(V(0.18, 0.24, 0.12), V(0.42, 0.22, 0.32), col, K.SOFT, 0.10).gloss(0.5)
	s.egg(V(0.55, 0.26, 0.42), V(0.26, 0.24, 0.20), col.lightened(0.08), K.SOFT).gloss(0.5)
	s.rod(V(0.6, 0.40, 0.35), V(0.72, 0.66, 0.22), 0.07, 0.05, Color(0.5, 0.20, 0.16), K.SOFT, 0.05)
func eggs(s: K, n: int, col: Color) -> void:
	for i in n:
		s.egg(V(-0.32 + i * 0.62, 0.44 - i * 0.05, i * 0.22), V(0.35, 0.46, 0.35), s.vary(col, 0.1), K.PLAIN, 0, 0, 0, 0.25 - i * 0.6).gloss(0.2)
		for k in 9: s.ball(V(-0.32 + i * 0.62, 0.44 - i * 0.05, i * 0.22) + V(s.rnd() * 0.24, s.rnd() * 0.3, 0.29), 0.028, Color(0.24, 0.16, 0.09), K.PLAIN)
func coconut(s: K) -> void:
	s.ball(V(-0.28, 0.45, -0.1), 0.46, Color(0.17, 0.095, 0.04), K.FUR)
	s.at = Transform3D(Basis(Vector3.RIGHT, 0.55), V(0.42, 0.28, 0.32))
	s.ball(V(0, 0, 0), 0.42, Color(0.17, 0.095, 0.04), K.FUR)
	s.box(V(0, 0.5, 0), V(0.6, 0.45, 0.6), Color(0.80, 0.78, 0.70), K.PLAIN).cut()
	s.ball(V(0, 0.05, 0), 0.30, Color(0.84, 0.82, 0.74), K.PLAIN).cut()
	s.at = Transform3D()
func nuts(s: K, col: Color) -> void:
	for i in 11:
		var a := i * 2.4
		var r := sqrt((i + 0.3) / 11.0) * 0.62
		s.egg(V(cos(a) * r, 0.17 + (0.24 if i < 3 else 0.0), sin(a) * r * 0.8), V(0.22, 0.16, 0.16), s.vary(col, 0.25), K.PLAIN, 0, a).gloss(0.35)
func mushroom(s: K, col: Color) -> void:
	for i: Array in [[V(-0.18, 0, 0), 1.0], [V(0.48, 0, 0.25), 0.62]]:
		var o: Vector3 = i[0]
		var k: float = i[1]
		s.rod(o, o + V(0.03, 0.62, 0) * k, 0.17 * k, 0.13 * k, Color(0.66, 0.57, 0.42) if col.r > 0.2 else Color(0.35, 0.23, 0.12), K.SOFT)
		s.egg(o + V(0.03, 0.62, 0) * k, V(0.52, 0.40, 0.52) * k, col, K.SOFT)
		s.egg(o + V(0.03, 0.42, 0) * k, V(0.60, 0.22, 0.60) * k, Color(0.58, 0.46, 0.32), K.PLAIN).cut()
		for t in 5: s.egg(o + V(cos(t * 1.26 + 0.5) * 0.28, 0.93 - 0.03 * t, 0.12 + sin(t * 1.26) * 0.25) * k, V(0.07, 0.04, 0.07) * k, Color(0.62, 0.50, 0.34), K.PLAIN)
func mushroom_slices(s: K) -> void:
	for i in 4:
		s.at = Transform3D(Basis(Vector3.UP, i * 0.7 - 1.0), V(-0.45 + i * 0.3, 0.04 + i * 0.05, 0.15 * (i % 2)))
		s.egg(V(0, 0, -0.12), V(0.32, 0.05, 0.22), Color(0.38, 0.24, 0.12), K.SOFT)
		s.box(V(0, 0, 0.16), V(0.08, 0.045, 0.20), Color(0.55, 0.41, 0.24), K.SOFT, 0, 0, 0, 0.03, 0.05)
		s.egg(V(0, 0.03, -0.1), V(0.23, 0.035, 0.13), Color(0.58, 0.44, 0.27), K.SOFT)
	s.at = Transform3D()
func root(s: K, col: Color) -> void:
	for i in 2:
		s.at = Transform3D(Basis(Vector3.BACK, 0.75 - i * 0.55), V(-0.05 + i * 0.4, 0.4, i * 0.2))
		s.rod(V(0, 0.2, 0), V(0.03, -0.75, 0), 0.19, 0.03, s.vary(col), K.SOFT)
		for k in 4: s.rod(V(0, 0.05 - k * 0.16, 0.1), V(0.22 * (1 if k % 2 else -1), -0.1 - k * 0.17, 0.12), 0.018, 0.006, col, K.PLAIN)
		for k in 4: s.blade(V(0, 0.3, 0), V(-0.36 + k * 0.24, 0.85, 0.05), 0.10, 0.02, GREEN)
	s.at = Transform3D()
func seaweed(s: K) -> void:
	for i in 6:
		var x := -0.5 + i * 0.2
		for k in 5: s.box(V(x + 0.09 * sin(k * 1.4 + i), 0.12 + k * 0.24, 0.06 * (i % 3)), V(0.085, 0.15, 0.018), s.vary(Color(0.08, 0.15, 0.04)), K.PLAIN, 0.4 * sin(k + i), 0, 0.35 * cos(k * 1.4 + i), 0.015, 0.04).gloss(0.6)
	for i in 5: s.ball(V(-0.4 + i * 0.2, 0.35 + 0.2 * (i % 3), 0.2), 0.06, Color(0.22, 0.24, 0.05), K.GLASS)
func tubers(s: K, col: Color) -> void:
	for i: Array in [[V(-0.28, 0.27, 0), V(0.44, 0.27, 0.29), 0.3], [V(0.38, 0.22, 0.22), V(0.35, 0.22, 0.24), -0.5], [V(0.05, 0.62, 0.0), V(0.36, 0.22, 0.25), 0.1]]:
		s.egg(i[0], i[1], s.vary(col), K.SOFT, 0, i[2])
		for k in 5: s.ball(i[0] + V(s.rnd() * 0.25, 0.08 + s.rnd() * 0.08, i[1].z * 0.88), 0.025, col.darkened(0.6), K.PLAIN)
func split_tuber(s: K) -> void:
	s.egg(V(0, 0.27, 0), V(0.72, 0.31, 0.40), Color(0.21, 0.11, 0.05), K.SOFT)
	s.egg(V(0, 0.52, 0.05), V(0.55, 0.13, 0.17), Color(0.74, 0.60, 0.28), K.EARTH)
	s.box(V(0.05, 0.63, 0.05), V(0.10, 0.05, 0.08), Color(0.80, 0.66, 0.28), K.GLASS, 0.3, 0, 0, 0.03)
func squash(s: K, col: Color) -> void:
	for i in 10:
		var a := i * TAU / 10
		s.egg(V(cos(a) * 0.34, 0.42, sin(a) * 0.34), V(0.33, 0.42, 0.33), s.vary(col, 0.1), K.PLAIN, 0.03).gloss(0.3)
	s.rod(V(0, 0.76, 0), V(0.12, 1.1, 0), 0.10, 0.06, Color(0.20, 0.22, 0.07), K.WOOD)
	s.blade(V(0.05, 0.86, 0), V(-0.62, 0.95, 0.35), 0.3, 0.03, GREEN, K.PLAIN, V(0, 1, 0.5))
func squash_half(s: K, stuffed: bool) -> void:
	s.at = Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO)
	s.egg(V(0, 0.42, 0), V(0.78, 0.44, 0.62), Color(0.42, 0.17, 0.03), K.SOFT)
	s.box(V(0, 0.90, 0), V(1, 0.42, 1), Color(0.66, 0.32, 0.04), K.SOFT).cut()
	s.egg(V(0, 0.52, 0), V(0.52, 0.24, 0.38), Color(0.52, 0.20, 0.02), K.SOFT).cut()
	if stuffed:
		s.egg(V(0, 0.46, 0), V(0.50, 0.24, 0.36), Color(0.24, 0.10, 0.045), K.EARTH)
		for i in 7: s.egg(V(cos(i * 2.4) * i * 0.055, 0.66, sin(i * 2.4) * i * 0.04), V(0.06, 0.04, 0.05), GREEN if i % 2 else Color(0.70, 0.52, 0.25), K.PLAIN)
	else:
		for i in 7: s.egg(V(-0.33 + i * 0.11, 0.36, 0.06 * sin(i * 2.0)), V(0.06, 0.04, 0.04), Color(0.75, 0.60, 0.35), K.PLAIN)
	s.at = Transform3D()
func grain(s: K) -> void:
	for i in 3:
		var a := (i - 1) * 0.38
		var tip := V(sin(a) * 1.3, cos(a) * 1.35, 0)
		s.rod(V(0, -0.1, 0), tip, 0.022, 0.012, Color(0.52, 0.38, 0.13), K.PLAIN)
		for k in 7:
			var p := tip * (0.55 + k * 0.07)
			for sd: float in [-1, 1]:
				s.egg(p + V(cos(a) * sd * 0.085, -sin(a) * sd * 0.085, 0.02), V(0.055, 0.11, 0.055), s.vary(Color(0.62, 0.42, 0.12)), K.PLAIN, 0, 0, 0, -a - sd * 0.4).gloss(0.2)
			s.rod(p, p + tip.normalized() * 0.34 + V(cos(a) * 0.1 * (1 if k % 2 else -1), 0, 0), 0.007, 0.004, Color(0.62, 0.45, 0.16), K.PLAIN)
	s.rope_round(V(0, 0.25, 0), V(0, 1, 0), 0.11, 2, 0.03)
func loaf(s: K, col: Color, cuts: int) -> void:
	s.egg(V(0, 0.32, 0), V(0.82, 0.40, 0.50), col, K.SOFT)
	s.box(V(0, -0.2, 0), V(1, 0.25, 1), col, K.PLAIN).cut()
	for i in cuts: s.egg(V(-0.36 + i * 0.36, 0.68 - 0.06 * absf(i - 1), 0.04), V(0.055, 0.06, 0.28), Color(0.74, 0.58, 0.34), K.EARTH, 0, 0.5)
	if cuts == 0: s.egg(V(0.35, 0.18, 0.3), V(0.4, 0.2, 0.3), col, K.SOFT, 0.2)
func flatbread(s: K) -> void:
	for i in 3:
		s.egg(V(0.04 * i, 0.07 + i * 0.13, 0.03 * i), V(0.74, 0.085, 0.66), Color(0.56, 0.37, 0.17), K.SOFT)
	for i in 12: s.egg(V(cos(i * 2.4) * i * 0.048 + 0.08, 0.405 - i * 0.004, sin(i * 2.4) * i * 0.042 + 0.06), V(0.08, 0.018, 0.07), Color(0.19, 0.085, 0.03), K.SOFT)
func cake(s: K) -> void:
	s.tube(V(0, 0, 0), V(0, 0.42, 0), 0.66, 0.70, Color(0.42, 0.21, 0.06), K.EARTH)
	s.egg(V(0, 0.42, 0), V(0.68, 0.11, 0.68), Color(0.62, 0.29, 0.02), K.GLASS).glow(0.12)
	for i in 7: s.egg(V(cos(i * 0.9) * 0.66, 0.32 - 0.05 * (i % 3), sin(i * 0.9) * 0.66), V(0.08, 0.17, 0.08), Color(0.62, 0.29, 0.02), K.GLASS, 0.04).glow(0.12)
	for i in 5: s.egg(V(cos(i * 1.26) * 0.3, 0.55, sin(i * 1.26) * 0.3), V(0.11, 0.07, 0.08), Color(0.30, 0.15, 0.05), K.PLAIN, 0, i)
func pie(s: K) -> void:
	s.tube(V(0, 0, 0), V(0, 0.32, 0), 0.60, 0.74, K.FIRED, K.SOFT)
	s.egg(V(0, 0.32, 0), V(0.70, 0.24, 0.70), Color(0.50, 0.27, 0.09), K.SOFT)
	for i in 18: s.ball(V(cos(i * TAU / 18) * 0.71, 0.36, sin(i * TAU / 18) * 0.71), 0.085, Color(0.46, 0.24, 0.08), K.SOFT, 0.05)
	for i in 4: s.egg(V(cos(i * PI / 2 + 0.4) * 0.26, 0.54, sin(i * PI / 2 + 0.4) * 0.26), V(0.15, 0.04, 0.04), Color(0.14, 0.04, 0.02), K.PLAIN, 0, -i * PI / 2 - 0.4)
func fried_egg(s: K) -> void:
	s.egg(V(0, 0.05, 0), V(0.72, 0.07, 0.62), Color(0.84, 0.82, 0.76), K.SOFT)
	s.egg(V(0.4, 0.05, 0.25), V(0.42, 0.06, 0.36), Color(0.84, 0.82, 0.76), K.SOFT, 0.12)
	s.egg(V(-0.03, 0.12, 0), V(0.30, 0.20, 0.29), Color(0.75, 0.34, 0.01), K.GLASS)
func omelette(s: K) -> void:
	s.egg(V(0, 0.12, 0), V(0.86, 0.16, 0.56), Color(0.68, 0.45, 0.09), K.SOFT)
	s.egg(V(0, 0.27, -0.12), V(0.82, 0.17, 0.40), Color(0.66, 0.40, 0.07), K.SOFT)
	for i in 6: s.egg(V(-0.5 + i * 0.2, 0.26 + 0.02 * (i % 2), 0.28), V(0.08, 0.05, 0.06), GREEN if i % 2 else Color(0.42, 0.24, 0.13), K.PLAIN)
func fish(s: K, back: Color, belly: Color) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, 0.22) * Basis(Vector3.RIGHT, -0.5), V(0, 0.4, 0))
	s.egg(V(0.1, 0, 0), V(0.72, 0.30, 0.16), belly, K.PLAIN).gloss(0.6)
	s.egg(V(0.1, 0.09, 0), V(0.70, 0.235, 0.167), back, K.PLAIN).gloss(0.6)
	s.blade(V(-0.5, 0, 0), V(-1.0, 0.34, 0), 0.22, 0.03, back, K.PLAIN)
	s.blade(V(-0.5, 0, 0), V(-1.0, -0.32, 0), 0.22, 0.03, back, K.PLAIN)
	s.blade(V(0.3, 0.24, 0), V(-0.3, 0.45, 0), 0.20, 0.02, back.darkened(0.2), K.PLAIN)
	s.blade(V(0.28, -0.06, 0.15), V(-0.05, -0.2, 0.22), 0.12, 0.02, back, K.PLAIN)
	s.ball(V(0.60, 0.07, 0.11), 0.055, Color(0.75, 0.68, 0.40), K.GLASS)
	s.ball(V(0.61, 0.07, 0.145), 0.032, Color.BLACK, K.GLASS)
	s.ring(V(0.42, 0.0, 0.02), V(1, 0, 0.25), 0.21, 0.014, back.darkened(0.5), K.PLAIN)
	s.at = Transform3D()
func eel(s: K) -> void:
	var was := V(-0.9, 0.1, 0.3)
	for i in range(1, 15):
		var t := i / 14.0
		var p := V(-0.9 + t * 1.75, 0.12, 0.42 * cos(t * 9.0) - 0.05)
		s.rod(was, p, 0.03 + 0.12 * minf(1.0, t * 2.2 - 0.1), 0.03 + 0.12 * minf(1.0, t * 2.2), Color(0.09, 0.10, 0.05), K.PLAIN, 0.02).gloss(0.8)
		was = p
	s.egg(was + V(0.12, 0, 0.02), V(0.22, 0.13, 0.14), Color(0.09, 0.10, 0.05), K.PLAIN, 0.08).gloss(0.8)
	s.ball(was + V(0.2, 0.08, 0.08), 0.03, Color(0.70, 0.60, 0.3), K.GLASS)
func crab(s: K, col: Color) -> void:
	s.egg(V(0, 0.25, 0), V(0.50, 0.20, 0.36), col, K.SOFT).gloss(0.5)
	for x: float in [-1, 1]:
		for k in 3:
			var z := -0.16 + k * 0.17
			s.rod(V(x * 0.4, 0.2, z), V(x * 0.78, 0.34, z * 1.6), 0.055, 0.045, col, K.PLAIN)
			s.rod(V(x * 0.78, 0.34, z * 1.6), V(x * 0.95, 0.0, z * 2.1), 0.045, 0.015, col, K.PLAIN)
		s.rod(V(x * 0.38, 0.22, 0.24), V(x * 0.62, 0.28, 0.58), 0.07, 0.07, col, K.PLAIN)
		s.egg(V(x * 0.50, 0.30, 0.74), V(0.14, 0.12, 0.20), col.lightened(0.08), K.PLAIN, 0.05).gloss(0.5)
		s.rod(V(x * 0.42, 0.30, 0.82), V(x * 0.26, 0.30, 0.98), 0.055, 0.015, col.lightened(0.08), K.PLAIN)
		s.rod(V(x * 0.14, 0.36, 0.3), V(x * 0.16, 0.48, 0.34), 0.02, 0.02, col, K.PLAIN)
		s.ball(V(x * 0.16, 0.50, 0.35), 0.045, Color.BLACK, K.GLASS)
func mussels(s: K, col: Color) -> void:
	for i: Array in [[V(-0.35, 0.2, 0.1), 0.5], [V(0.38, 0.2, 0.2), -0.5], [V(0.02, 0.42, -0.1), 1.3]]:
		s.egg(i[0], V(0.42, 0.17, 0.22), s.vary(col), K.PLAIN, 0, i[1], 0, 0.2).gloss(0.9)
		s.ring(i[0], V(0.0, 1, 0.1), 0.24, 0.012, col.lightened(0.2), K.PLAIN)
func strips(s: K, col: Color) -> void:
	s.rod(V(-0.95, 1.2, 0), V(0.95, 1.2, 0), 0.045, 0.045, K.PALE)
	for i in 5:
		for k in 4: s.box(V(-0.68 + i * 0.34 + 0.02 * sin(k * 2.0 + i), 1.05 - k * 0.22, 0.04 * sin(k * 1.7 + i)), V(0.12, 0.15, 0.045), s.vary(col, 0.12), K.WOOD, 0.3 * sin(k + i), 0, 0.12 * sin(k * 2.0 + i), 0.03, 0.05)
func ham(s: K) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, 0.7), V(0.05, 0.4, 0))
	s.egg(V(0, 0.1, 0), V(0.46, 0.55, 0.40), Color(0.30, 0.10, 0.03), K.SOFT).gloss(0.45)
	s.rod(V(0, -0.2, 0), V(0, -0.72, 0), 0.22, 0.10, Color(0.26, 0.085, 0.03), K.SOFT, 0.18).gloss(0.4)
	s.rod(V(0, -0.7, 0), V(0, -0.98, 0), 0.075, 0.075, K.BONE, K.SOFT)
	for x: float in [-1, 1]: s.ball(V(x * 0.07, -1.02, 0), 0.10, K.BONE, K.SOFT, 0.05)
	for i in 3:
		s.ring(V(0, -0.08 + i * 0.22, 0), V(0.15, 1, 0), 0.46 - absf(i - 1.0) * 0.06, 0.022, K.CORD, K.ROPE)
	s.at = Transform3D()
func split_fish(s: K, col: Color) -> void:
	for x: float in [-1, 1]:
		s.egg(V(x * 0.21, 0.72, 0), V(0.24, 0.58, 0.06), col, K.SOFT, 0.02)
		s.blade(V(0, 0.22, 0), V(x * 0.34, -0.12, 0), 0.17, 0.03, col.darkened(0.2), K.PLAIN)
		for k in 6: s.rod(V(x * 0.03, 0.42 + k * 0.12, 0.07), V(x * 0.3, 0.50 + k * 0.11, 0.055), 0.012, 0.008, col.darkened(0.35), K.PLAIN)
	s.rod(V(0, 0.2, 0.05), V(0, 1.2, 0.05), 0.03, 0.03, col.lightened(0.25), K.PLAIN)
	s.ring(V(0, 1.38, 0), V(0, 0, 1), 0.12, 0.025, K.CORD, K.ROPE)
func cheese(s: K) -> void:
	s.tube(V(0, 0, 0), V(0, 0.45, 0), 0.74, 0.74, Color(0.62, 0.42, 0.12), K.SOFT)
	s.box(V(0.45, 0.3, 0.55), V(0.42, 0.5, 0.5), Color(0.78, 0.66, 0.32), K.SOFT, 0.25).cut()
	for i in 7: s.ball(V(0.05 + s.rnd() * 0.25, 0.12 + s.rnd(0, 0.2), 0.05 + s.rnd() * 0.14), 0.06, Color(0.52, 0.38, 0.12), K.PLAIN).cut()
func rotten(s: K) -> void:
	heap(s, Color(0.13, 0.13, 0.05), K.EARTH, 0.0)
	for i in 6: s.egg(V(s.rnd() * 0.5, 0.40 + s.rnd() * 0.05, 0.2 + s.rnd() * 0.3), V(0.13, 0.05, 0.11), Color(0.42, 0.50, 0.38), K.FUR)
	s.rod(V(-0.3, 0.4, 0.2), V(0.1, 0.62, 0.05), 0.045, 0.045, K.BONE.darkened(0.4), K.SOFT)

# ---- tools
func tool(s: K, what: String) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, -0.72), Vector3.ZERO)
	var h := Color(0.32, 0.20, 0.10)
	match what:
		"axe":
			s.rod(V(0, -0.9, 0), V(0.02, 0.85, 0), 0.065, 0.055, h)
			s.blade(V(-0.28, 0.55, 0), V(0.62, 0.55, 0), 0.0, 0.0, K.STONE)
			s.egg(V(0.12, 0.58, 0), V(0.36, 0.22, 0.12), K.STONE, K.ROCK)
			s.egg(V(0.38, 0.58, 0), V(0.16, 0.30, 0.055), K.STONE.lightened(0.12), K.ROCK, 0.12)
			for i in 4: s.ring(V(0.01, 0.42 + i * 0.09, 0), V(0.25 * (1 if i % 2 else -1), 1, 0), 0.105, 0.028, K.CORD, K.ROPE)
		"spear":
			s.rod(V(0, -1.35, 0), V(0, 0.95, 0), 0.05, 0.042, h)
			s.blade(V(0, 0.85, 0), V(0, 1.5, 0), 0.21, 0.07, FLINT.lightened(0.1), K.GLASS)
			s.rope_round(V(0, 0.86, 0), V(0, 1, 0), 0.06, 5, 0.022)
			for x: float in [-1, 1]: s.blade(V(0, 0.72, 0.03), V(x * 0.22, 0.36, 0.05), 0.07, 0.012, Color(0.45, 0.10, 0.05))
		"torch":
			s.rod(V(0, -0.95, 0), V(0, 0.35, 0), 0.06, 0.075, h, K.BARK)
			s.egg(V(0, 0.48, 0), V(0.17, 0.27, 0.17), Color(0.10, 0.06, 0.035), K.FUR)
			s.rope_round(V(0, 0.32, 0), V(0, 1, 0), 0.13, 3, 0.03)
			s.egg(V(-0.05, 0.80, 0), V(0.20, 0.30, 0.18), Color(0.95, 0.28, 0.02), K.PLAIN, 0.12).glow(1.1)
			s.rod(V(-0.06, 0.9, 0), V(-0.30, 1.32, 0), 0.15, 0.01, Color(0.95, 0.34, 0.02), K.PLAIN, 0.12).glow(1.1)
			s.egg(V(-0.05, 0.76, 0.12), V(0.11, 0.18, 0.10), Color(1.0, 0.70, 0.12), K.PLAIN).glow(1.6)
		"knife":
			s.rod(V(0, -0.72, 0), V(0, -0.05, 0), 0.10, 0.085, K.BONE, K.SOFT)
			s.rope_round(V(0, -0.12, 0), V(0, 1, 0), 0.10, 4, 0.03, K.LEATHER)
			s.blade(V(0, -0.1, 0), V(0.03, 0.95, 0), 0.21, 0.07, FLINT.lightened(0.05), K.GLASS)
			for k in 6: s.egg(V(0.17 - k * 0.018, 0.12 + k * 0.12, 0.08), V(0.07, 0.06, 0.06), FLINT.lightened(0.18), K.GLASS).cut()
		"pick":
			s.rod(V(0, -0.95, 0), V(0, 0.8, 0), 0.065, 0.06, h)
			s.rod(V(0, 0.66, 0), V(0.62, 0.42, 0), 0.13, 0.02, K.STONE, K.ROCK)
			s.rod(V(0, 0.66, 0), V(-0.62, 0.42, 0), 0.13, 0.02, K.STONE, K.ROCK, 0.05)
			for i in 4: s.ring(V(0, 0.52 + i * 0.09, 0), V(0.3 * (1 if i % 2 else -1), 1, 0), 0.12, 0.028, K.CORD, K.ROPE)
		"hammer":
			s.rod(V(0, -0.9, 0), V(0, 0.7, 0), 0.065, 0.06, h)
			s.box(V(0, 0.62, 0), V(0.40, 0.21, 0.19), K.STONE, K.ROCK, 0, 0, 0, 0.09)
			for x: float in [-0.12, 0, 0.12]: s.box(V(x, 0.62, 0), V(0.032, 0.235, 0.215), K.CORD, K.ROPE, 0, 0, 0, 0.03)
		"stick":
			s.rod(V(0, -1.0, 0), V(0, 0.95, 0), 0.10, 0.075, h, K.BARK)
			s.blade(V(0, -0.75, 0), V(0, -1.4, 0), 0.17, 0.07, Color(0.07, 0.045, 0.03), K.WOOD)
			s.rod(V(-0.26, 0.92, 0), V(0.26, 0.92, 0), 0.08, 0.08, h, K.BARK)
		"spade":
			s.rod(V(0, -0.35, 0), V(0, 1.1, 0), 0.06, 0.06, h)
			s.rod(V(-0.2, 1.1, 0), V(0.2, 1.1, 0), 0.065, 0.065, h)
			s.box(V(0, -0.68, 0), V(0.27, 0.36, 0.05), K.STONE, K.ROCK, 0, 0, 0, 0.05)
			s.egg(V(0, -1.0, 0), V(0.27, 0.26, 0.05), K.STONE, K.ROCK, 0.05)
			s.rope_round(V(0, -0.36, 0), V(0, 1, 0), 0.075, 5, 0.026)
		"sickle":
			s.rod(V(0, -0.9, 0), V(0, 0.05, 0), 0.075, 0.065, h)
			var was := V(0, 0, 0)
			for i in range(1, 9):
				var a := i / 8.0 * 2.7
				var p := V(0.48 - cos(a) * 0.48, sin(a) * 0.62 + 0.05, 0)
				s.plank(was, p, 0.05, 0.10 * (1.15 - i / 8.0), FLINT.lightened(0.12), K.GLASS, V(0, 0, 1), 0.02)
				s.rod(was, p, 0.055 * (1.2 - i / 8.0), 0.055 * (1.1 - i / 8.0), FLINT.lightened(0.12), K.GLASS, 0.02)
				was = p
			s.rope_round(V(0, 0.0, 0), V(0, 1, 0), 0.08, 4, 0.026)
		"saw":
			s.plank(V(-0.12, -0.55, 0), V(-0.02, 1.1, 0), 0.025, 0.17, K.COPPER, K.METAL, V(1, 0, 0))
			for i in 12: s.box(V(0.08 + i * 0.006, -0.45 + i * 0.13, 0), V(0.05, 0.05, 0.02), K.COPPER, K.METAL, 0, 0, 0.785, 0.004)
			s.box(V(-0.15, -0.78, 0), V(0.13, 0.27, 0.07), h, K.WOOD, 0, 0, 0.1, 0.06)
		"club":
			s.rod(V(0, -1.0, 0), V(0, 0.35, 0), 0.08, 0.13, h, K.BARK)
			s.egg(V(0, 0.58, 0), V(0.25, 0.42, 0.25), h, K.BARK, 0.12)
			for i in 8: s.rod(V(cos(i * 2.4) * 0.18, 0.35 + i * 0.06, 0.1 + 0.08 * (i % 2)), V(cos(i * 2.4) * 0.40, 0.38 + i * 0.065, 0.2), 0.05, 0.008, K.BONE, K.SOFT)
			s.rope_round(V(0, -0.72, 0), V(0, 1, 0), 0.09, 5, 0.026, K.LEATHER)
		"rod":
			s.rod(V(0, -1.2, 0), V(0, 1.25, 0), 0.055, 0.018, Color(0.36, 0.34, 0.12))
			for i in 5: s.ring(V(0, -0.9 + i * 0.45, 0), V(0, 1, 0), 0.055 - i * 0.008, 0.015, K.BARKY, K.PLAIN)
			s.rod(V(0, 1.25, 0), V(0.75, 0.35, 0), 0.011, 0.011, Color(0.7, 0.66, 0.55), K.PLAIN)
			s.egg(V(0.72, 0.38, 0), V(0.09, 0.13, 0.09), Color(0.60, 0.07, 0.03), K.PLAIN)
			s.rod(V(0.75, 0.3, 0), V(0.92, 0.05, 0), 0.011, 0.011, Color(0.7, 0.66, 0.55), K.PLAIN)
			s.ring(V(0.88, -0.02, 0), V(0, 0, 1), 0.08, 0.022, K.BONE, K.PLAIN)
		"atlatl":
			s.plank(V(0, -1.0, 0), V(0, 0.95, 0), 0.10, 0.07, h, K.WOOD, V(0, 0, 1))
			s.rod(V(0, 0.92, 0.05), V(0, 0.80, 0.20), 0.06, 0.03, K.BONE, K.SOFT)
			s.egg(V(0, 0.1, 0.06), V(0.13, 0.22, 0.10), K.STONE, K.ROCK)
			s.rope_round(V(0, -0.65, 0), V(0, 1, 0), 0.12, 7, 0.026, K.LEATHER)
			for x: float in [-1, 1]: s.ring(V(x * 0.14, -0.35, 0), V(0, 0, 1), 0.09, 0.022, K.LEATHER, K.PLAIN)
		"blowgun":
			s.tube(V(0, -1.35, 0), V(0, 1.35, 0), 0.085, 0.075, Color(0.38, 0.36, 0.12), K.PLAIN)
			for i in 6: s.ring(V(0, -1.0 + i * 0.4, 0), V(0, 1, 0), 0.085, 0.018, Color(0.20, 0.17, 0.05), K.PLAIN)
			s.rope_round(V(0, -0.6, 0), V(0, 1, 0), 0.09, 5, 0.026)
			s.tube(V(0, 1.2, 0), V(0, 1.4, 0), 0.05, 0.05, Color.BLACK, K.PLAIN).cut()
	s.at = Transform3D()
func bow(s: K, long: bool) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, -0.72), Vector3.ZERO)
	var l := 1.25 if long else 1.0
	var pts := []
	for i in 13:
		var t := i / 6.0 - 1.0
		pts.append(V(0.52 * (1.0 - t * t) + (0.10 * maxf(0.0, absf(t) - 0.75) * 4.0 if long else 0.0), t * l, 0))
	for i in 12:
		var r := 0.068 - 0.036 * absf(i - 5.5) / 5.5
		s.rod(pts[i], pts[i + 1], r, r, Color(0.36, 0.20, 0.09) if not long else Color(0.24, 0.10, 0.045), K.WOOD, 0.01)
	s.rod(pts[0], pts[12], 0.014, 0.014, Color(0.70, 0.64, 0.50), K.PLAIN)
	s.rope_round(V(0.52, 0, 0), V(0, 1, 0), 0.075, 6, 0.028, K.LEATHER)
	if long:
		for i: int in [2, 9]: s.rope_round((pts[i] + pts[i + 1]) * 0.5, pts[i + 1] - pts[i], 0.055, 3, 0.02, Color(0.62, 0.52, 0.36))
	s.at = Transform3D()
func sling(s: K) -> void:
	for x: float in [-1, 1]:
		var was := V(x * 0.25, 0.2, 0.2)
		for i in range(1, 8):
			var p := V(x * (0.25 + 0.55 * sin(i / 7.0 * 2.2)), 0.2 + i * 0.16, 0.2 - i * 0.05)
			s.rod(was, p, 0.038, 0.038, K.CORD, K.ROPE)
			was = p
	s.egg(V(0, 0.16, 0.22), V(0.40, 0.17, 0.26), K.LEATHER, K.SOFT)
	s.egg(V(0, 0.32, 0.22), V(0.30, 0.14, 0.18), K.LEATHER.darkened(0.4), K.SOFT).cut()
	s.egg(V(0, 0.30, 0.22), V(0.22, 0.19, 0.18), K.STONE.lightened(0.1), K.ROCK)
func bola(s: K) -> void:
	for i in 3:
		var a := i * TAU / 3 + 0.5
		var p := V(cos(a) * 0.72, 0.22, sin(a) * 0.62)
		s.rod(V(0, 0.3, 0), p + V(0, 0.15, 0), 0.034, 0.034, K.CORD, K.ROPE)
		s.ball(p, 0.25, K.STONE, K.ROCK)
		s.ring(p, V(sin(a), 0, -cos(a)), 0.265, 0.026, K.LEATHER, K.PLAIN)
		s.ring(p, V(0, 1, 0), 0.265, 0.026, K.LEATHER, K.PLAIN)
	s.ball(V(0, 0.3, 0), 0.085, K.CORD, K.ROPE)
func arrows(s: K, n: int, tip: Color) -> void:
	var small := n == 4
	for i in n:
		s.at = Transform3D(Basis(Vector3.BACK, -0.72 + (i - (n - 1) * 0.5) * 0.26), V(0, 0, i * 0.08))
		s.rod(V(0, -1.0, 0), V(0, 0.8, 0), 0.034 if n > 1 else 0.05, 0.034 if n > 1 else 0.045, K.PALE)
		if small: s.rod(V(0, 0.75, 0), V(0, 1.15, 0), 0.03, 0.006, tip, K.GLASS).glow(0.4)
		else: s.blade(V(0, 0.74, 0), V(0, 1.18, 0), 0.13, 0.05, tip, K.GLASS)
		if small: s.egg(V(0, -0.95, 0), V(0.11, 0.18, 0.11), Color(0.62, 0.56, 0.44), K.FUR)
		else:
			for x: float in [-1, 1]: s.plank(V(x * 0.075, -0.98, 0), V(x * 0.075, -0.52, 0), 0.02, 0.075, Color(0.62, 0.56, 0.46) if n > 1 else Color(0.42, 0.10, 0.05), K.PLAIN, V(1, 0, 0))
		s.rope_round(V(0, 0.72, 0), V(0, 1, 0), 0.04, 3, 0.016)
	s.at = Transform3D()

# ---- clothes
func hat(s: K, col: Color, pat: int, how: String) -> void:
	s.egg(V(0, 0.35, 0), V(0.52, 0.52, 0.52), col, pat)
	if how == "brim":
		for i in 12:
			var a := i * TAU / 12
			s.blade(V(cos(a) * 0.05, 0.86, sin(a) * 0.05), V(cos(a) * 0.98, 0.16, sin(a) * 0.98), 0.27, 0.025, s.vary(col), K.PLAIN, V(cos(a) * 0.4, 1, sin(a) * 0.4))
		s.rope_round(V(0, 0.62, 0), V(0, 1, 0), 0.40, 2, 0.03)
		return
	s.egg(V(0, 0.12, 0.05), V(0.47, 0.40, 0.47), Color(0.03, 0.02, 0.02), K.PLAIN).cut()
	s.box(V(0, -0.25, 0), V(0.8, 0.35, 0.8), Color(0.03, 0.02, 0.02), K.PLAIN).cut()
	match how:
		"flaps":
			s.ring(V(0, 0.22, 0), V(0, 1, 0), 0.48, 0.14, col.lightened(0.12), pat)
			for x: float in [-1, 1]:
				s.egg(V(x * 0.52, -0.08, 0.05), V(0.12, 0.30, 0.20), col, pat, 0.06)
				s.rod(V(x * 0.52, -0.35, 0.05), V(x * 0.42, -0.62, 0.12), 0.025, 0.02, K.CORD, K.ROPE)
		"cap":
			s.ring(V(0, 0.14, 0), V(0, 1, 0), 0.49, 0.055, col.lightened(0.1), pat)
			s.ring(V(0, 0.35, 0), V(1, 0, 0), 0.51, 0.025, col.darkened(0.3), pat)
			if pat == K.METAL:
				for i in 9: s.ball(V(cos(i * 0.4 - 0.05) * 0.53, 0.14, sin(i * 0.4 - 0.05) * 0.53), 0.035, col.lightened(0.25), pat)
				s.box(V(0, 0.0, 0.52), V(0.055, 0.22, 0.03), col, pat)
		"bone":
			for i in 7: s.rod(V(-0.45 + i * 0.15, 0.12, 0.30 + 0.17 * cos((i - 3) * 0.5)), V(-0.27 + i * 0.09, 0.84, 0.08), 0.06, 0.045, K.BONE, K.SOFT)
			for x: float in [-1, 1]: s.rod(V(x * 0.42, 0.6, 0), V(x * 0.82, 1.05, 0.05), 0.09, 0.015, K.BONE.darkened(0.2), K.SOFT)
			s.ring(V(0, 0.14, 0), V(0, 1, 0), 0.50, 0.06, K.LEATHER, K.SOFT)
func shirt(s: K, col: Color, pat: int, how: String) -> void:
	var low := -0.75 if how == "long" else -0.45
	s.box(V(0, 0.1 + low * 0.5 + 0.22, 0), V(0.44, 0.45 - low * 0.5, 0.17), col, pat, 0, 0, 0, 0.15)
	for x: float in [-1, 1]:
		s.rod(V(x * 0.36, 0.66, 0), V(x * 0.86, 0.12, 0.05), 0.18, 0.15, col, pat, 0.08)
		s.ring(V(x * 0.87, 0.10, 0.05), V(x * 0.7, -0.7, 0), 0.12, 0.045, col.lightened(0.12), pat)
	s.egg(V(0, 0.88, 0.06), V(0.20, 0.20, 0.22), col.darkened(0.65), K.PLAIN).cut()
	s.ring(V(0, 0.80, 0.03), V(0, 1, 0.5), 0.20, 0.035, col.lightened(0.15), pat)
	match how:
		"belt", "long":
			s.box(V(0, 0.0, 0), V(0.455, 0.05, 0.185), K.DARK, K.SOFT, 0, 0, 0, 0.03)
			s.rod(V(0.06, 0, 0.19), V(0.12, -0.25, 0.21), 0.03, 0.025, K.DARK, K.SOFT)
			if how == "long":
				s.box(V(0, -0.33, 0.165), V(0.012, 0.36, 0.02), col.darkened(0.6), K.PLAIN)
				s.box(V(0, low + 0.25, 0), V(0.46, 0.05, 0.185), col.lightened(0.2), pat, 0, 0, 0, 0.04)
		"ribs":
			for i in 5:
				for x: float in [-1, 1]: s.rod(V(x * 0.05, 0.52 - i * 0.17, 0.20), V(x * 0.40, 0.44 - i * 0.17, 0.14), 0.055, 0.045, K.BONE, K.SOFT)
			s.rod(V(0, 0.6, 0.2), V(0, -0.3, 0.2), 0.035, 0.035, K.LEATHER.lightened(0.15), K.SOFT)
			for x: float in [-1, 1]: s.egg(V(x * 0.45, 0.68, 0.05), V(0.20, 0.13, 0.18), K.BONE, K.SOFT)
		"scales":
			for y in 6:
				for x in 7: s.egg(V(-0.36 + x * 0.12 + (y % 2) * 0.06, 0.56 - y * 0.15, 0.185 - absf(x - 3) * 0.008), V(0.075, 0.11, 0.025), s.vary(K.COPPER, 0.2), K.METAL)
			for x: float in [-1, 1]: s.egg(V(x * 0.47, 0.66, 0.04), V(0.20, 0.14, 0.19), K.COPPER, K.METAL)
func skirt(s: K) -> void:
	for i in 24:
		var a := i * TAU / 24
		s.rod(V(cos(a) * 0.40, 0.7, sin(a) * 0.32), V(cos(a) * 0.68, -0.1 + s.rnd() * 0.06, sin(a) * 0.56), 0.06, 0.035, s.vary(Color(0.42, 0.39, 0.17), 0.25), K.STRAW)
	s.ring(V(0, 0.72, 0), V(0, 1, 0), 0.40, 0.065, K.CORD, K.ROPE)
	s.tube(V(0, 0.5, 0), V(0, 0.9, 0), 0.32, 0.32, Color(0.05, 0.04, 0.02), K.PLAIN).cut()
func trousers(s: K, col: Color, pat: int) -> void:
	s.box(V(0, 0.75, 0), V(0.40, 0.18, 0.18), col, pat, 0, 0, 0, 0.12)
	for x: float in [-1, 1]:
		s.rod(V(x * 0.19, 0.66, 0), V(x * 0.27, -0.45, 0.03), 0.20, 0.145, col, pat, 0.05)
		s.ring(V(x * 0.27, -0.50, 0.03), V(0, 1, 0), 0.11, 0.045, col.lightened(0.15), pat)
	s.box(V(0, 0.90, 0), V(0.405, 0.05, 0.19), K.DARK, K.SOFT, 0, 0, 0, 0.03)
	s.rod(V(0.02, 0.88, 0.2), V(-0.05, 0.62, 0.22), 0.025, 0.02, K.CORD, K.ROPE)
	s.rod(V(0.02, 0.88, 0.2), V(0.10, 0.66, 0.22), 0.025, 0.02, K.CORD, K.ROPE)
func shoes(s: K, col: Color, pat: int, high: int) -> void:
	for i in 2:
		s.at = Transform3D(Basis(Vector3.UP, 0.95), V(-0.34 + i * 0.62, 0, -0.1 + i * 0.22))
		s.box(V(0, 0.05, 0.12), V(0.19, 0.05, 0.46), K.DARK if high > 0 else col, K.SOFT if high > 0 else pat, 0, 0, 0, 0.05)
		if high == 0:
			for x: float in [-1, 1]:
				s.rod(V(0, 0.12, 0.42), V(x * 0.19, 0.28, 0.0), 0.035, 0.035, K.CORD, K.ROPE)
				s.rod(V(x * 0.19, 0.28, 0.0), V(x * 0.14, 0.2, -0.28), 0.035, 0.035, K.CORD, K.ROPE)
			s.ring(V(0, 0.42, -0.18), V(0, 1, 0), 0.17, 0.03, K.CORD, K.ROPE)
		else:
			s.egg(V(0, 0.18, 0.26), V(0.20, 0.19, 0.32), col, pat)
			s.rod(V(0, 0.22, -0.12), V(0, 0.72, -0.16), 0.20, 0.20, col, pat, 0.12)
			s.tube(V(0, 0.72, -0.16), V(0, 1.1, -0.16), 0.15, 0.17, Color(0.03, 0.02, 0.015), K.PLAIN).cut()
			s.box(V(0, 1.05, -0.16), V(0.3, 0.17, 0.3), Color(0.03, 0.02, 0.015), K.PLAIN).cut()
			s.ring(V(0, 0.84, -0.16), V(0, 1, 0), 0.19, 0.055 if high == 1 else 0.10, col.lightened(0.15), pat)
			for k in 3: s.rod(V(-0.11, 0.38 + k * 0.13, 0.08 - k * 0.03), V(0.11, 0.42 + k * 0.13, 0.08 - k * 0.03), 0.022, 0.022, K.CORD, K.ROPE)
	s.at = Transform3D()
func gloves(s: K, col: Color, pat: int, fingers: bool) -> void:
	for x: float in [-1, 1]:
		s.at = Transform3D(Basis(Vector3.BACK, x * -0.22), V(x * 0.44, 0.1 * x, 0.1 * x))
		s.box(V(0, 0.32, 0), V(0.23, 0.26, 0.11), col, pat, 0, 0, 0, 0.10)
		if fingers:
			for i in 4: s.rod(V(-0.16 + i * 0.108, 0.5, 0), V(-0.19 + i * 0.127, 0.92 - absf(i - 1.6) * 0.07, 0), 0.066, 0.055, col, pat, 0.03)
		else: s.egg(V(0, 0.62, 0), V(0.235, 0.32, 0.14), col, pat, 0.10)
		s.rod(V(x * -0.18, 0.2, 0.02), V(x * -0.38, 0.52, 0.06), 0.085, 0.065, col, pat, 0.05)
		s.tube(V(0, -0.12, 0), V(0, 0.12, 0), 0.22, 0.19, col.lightened(0.12), pat, 0.04)
	s.at = Transform3D()
func cloak(s: K, col: Color, pat: int) -> void:
	for i in 13:
		var a := -1.45 + i * 0.242
		s.rod(V(sin(a) * 0.20, 1.0, cos(a) * 0.14 - 0.05), V(sin(a) * 0.72, -0.45 + 0.03 * (i % 2), cos(a) * 0.26 - 0.05), 0.09, 0.115, s.vary(col, 0.14 if pat != K.STRAW else 0.25), pat, 0.03)
	s.ring(V(0, 1.03, -0.02), V(0, 1, 0.2), 0.20, 0.075, col.lightened(0.14), pat)
	s.egg(V(0, 1.1, 0), V(0.14, 0.16, 0.12), Color(0.03, 0.02, 0.015), K.PLAIN).cut()
	s.rod(V(-0.12, 0.93, 0.18), V(0.12, 0.93, 0.18), 0.035, 0.035, K.BONE, K.SOFT)
func pack(s: K, how: String) -> void:
	match how:
		"basket":
			s.tube(V(0, 0, 0), V(0, 1.05, 0), 0.40, 0.56, Color(0.42, 0.30, 0.13), K.WEAVE)
			s.tube(V(0, 0.2, 0), V(0, 1.2, 0), 0.36, 0.52, K.DARK, K.WEAVE).cut()
			s.ring(V(0, 1.05, 0), V(0, 1, 0), 0.54, 0.055, K.CORD, K.ROPE)
			for x: float in [-1, 1]:
				s.rod(V(x * 0.2, 0.95, 0.52), V(x * 0.34, 0.55, 0.72), 0.045, 0.045, K.LEATHER, K.SOFT)
				s.rod(V(x * 0.34, 0.55, 0.72), V(x * 0.2, 0.12, 0.44), 0.045, 0.045, K.LEATHER, K.SOFT)
		_:
			var col := K.HIDE if how == "hide" else K.LEATHER
			s.box(V(0, 0.52, 0), V(0.44, 0.46, 0.26), col, K.SOFT, 0, 0, 0, 0.20)
			s.box(V(0, 0.88, 0.06), V(0.46, 0.17, 0.27), col.lightened(0.10), K.FUR if how == "hide" else K.SOFT, 0, 0.15, 0, 0.12)
			for x: float in [-1, 1]:
				s.box(V(x * 0.2, 0.62, 0.32), V(0.035, 0.16, 0.02), K.DARK, K.SOFT)
				s.egg(V(x * 0.2, 0.52, 0.34), V(0.05, 0.05, 0.03), K.BONE, K.SOFT)
			if how == "frame":
				for x: float in [-1, 1]:
					s.rod(V(x * 0.52, -0.12, -0.1), V(x * 0.44, 1.4, -0.16), 0.045, 0.045, K.PALE)
					s.box(V(x * 0.50, 0.38, 0.05), V(0.10, 0.22, 0.17), K.LEATHER, K.SOFT, 0, 0, 0, 0.08)
				s.rod(V(-0.5, 1.22, -0.16), V(0.5, 1.22, -0.16), 0.04, 0.04, K.PALE)
				s.tube(V(-0.52, 1.13, 0.06), V(0.52, 1.13, 0.06), 0.13, 0.13, FURRY, K.FUR)
				for x: float in [-0.25, 0.25]: s.ring(V(x, 1.13, 0.06), V(1, 0, 0), 0.135, 0.022, K.CORD, K.ROPE)
