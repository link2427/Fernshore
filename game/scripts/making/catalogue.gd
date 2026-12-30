class_name Catalogue extends RefCounted
## Every item and hand recipe, as tables. Craft puts them into Items when the game starts.

## Tags that stand for "any of these" in recipes
const TAGS := {"blade": "Blade", "shaft": "Shaft", "binding": "Binding", "hafting": "Heavy head", "skin": "Skin", "weave": "Weave", "plank": "Timber", "tip": "Point",
	"grip": "Grip", "finish": "Treatment", "meat": "Raw meat", "fish": "Raw fish", "fat": "Fat", "fruit": "Fruit", "veg": "Vegetable", "starch": "Starch", "cover": "Covering", "pot": "Pot", "seed": "Seed", "smoke": "Kindling", "spin": "Fibre"}

# These modifiers apply only when the item is used in the specified role.
const EXTRAS := {
	"#grip": {"bark": [1.04, 1.02], "cloth": [1.08, 1.05], "leather_strip": [1.12, 1.12], "sinew": [1.06, 1.16]},
	"#finish": {"resin": [1.03, 1.12], "beeswax": [1.0, 1.25], "glue": [1.04, 1.35]},
}
const STARTERS := ["axe", "campfire", "torch"]
const PROCESSES := {
	"Tanning": ["Cure hide with bark on a tanning rack. Cut finished leather into strips.", ["leather", "leather_strip", "fur", "belt", "hide_pack"]],
	"Pottery": ["Shape wet clay by hand. Fire it in a fuelled kiln.", ["raw_pot", "clay_pot", "raw_brick", "brick"]],
	"Woodworking": ["Fit timber and stone by hand. At a workbench, seal dense hardwood shafts with resin for heavier, longer-lasting tools.", ["hammer", "shield", "hardwood", "saw", "framed_pack", "longbow"]],
	"Metallurgy": ["Burn wood to charcoal. Smelt ore, then hammer hot metal on an anvil.", ["charcoal", "copper", "copper_blade", "iron_bloom", "iron", "iron_blade", "nails"]],
	"Fermentation": ["Fill jars with fruit, honey, greens or milk. Give them time to ferment.", ["berry_wine", "mead", "sour_greens", "yoghurt", "cheese"]],
	"Preservation": ["Dry food under cover, salt it or hang it in a smokehouse to slow spoilage.", ["salt", "salted_meat", "dried_meat", "dried_fish", "smoked_fish", "smoked_meat", "pemmican"]],
	"Knapping": ["Collect flint from rock. Shape an edge on the knapping stone.", ["knife", "flint_blade", "obsidian_blade", "pickaxe"]],
	"Weaving": ["Spin fibre into thread. Weave on the loom, then sew clothing.", ["thread", "cloth", "cloth_shirt", "cloth_trousers"]],
}

# item: [name, kilos, litres, tags, more]. mat = how a material changes what is made from it: [damage, how long it lasts]
static var ITEMS := {
	# from plants
	"stick": ["Stick", 0.35, 1.0, ["shaft", "smoke"], {"mat": [1.0, 1.0]}],
	"bamboo": ["Giant horsetail", 0.3, 1.4, ["shaft"], {"mat": [0.95, 1.25], "fuel": 25.0}],
	"wood": ["Wood", 1.6, 3.0, ["plank", "shaft"], {"mat": [1.08, 1.5]}],
	"hardwood": ["Seasoned hardwood", 2.05, 2.4, ["shaft"], {"mat": [1.17, 1.95], "about": "A dense, resin-sealed shaft. It hits harder and lasts longer. Each piece adds 1.75 kg over bamboo."}],
	"fibre": ["Fibre", 0.06, 0.4, ["binding", "weave", "smoke", "spin"], {"mat": [1.0, 0.85]}],
	"reed": ["Reedmace", 0.1, 0.8, ["weave", "cover"], {"fuel": 10.0}],
	"bark": ["Bark", 0.2, 0.8, ["cover", "smoke"], {"fuel": 20.0}],
	"big_leaf": ["Broad leaf", 0.08, 0.6, ["cover"], {}],
	"moss": ["Moss", 0.05, 0.6, ["smoke"], {}],
	"resin": ["Resin", 0.1, 0.1, [], {"fuel": 40.0}],
	"flax": ["Bast stalks", 0.1, 0.8, ["spin"], {}],
	"straw": ["Straw", 0.1, 1.0, ["weave", "cover", "smoke"], {"fuel": 8.0}],
	# from the ground
	"stone": ["Stone", 0.8, 0.5, ["blade", "hafting"], {"mat": [1.0, 1.0]}],
	"flint": ["Flint", 0.5, 0.3, ["blade", "tip"], {"mat": [1.22, 0.9]}],
	"obsidian": ["Obsidian", 0.45, 0.3, ["blade", "tip"], {"mat": [1.5, 0.5]}],
	"clay": ["Clay", 1.0, 0.7, [], {}],
	"sand": ["Sand", 1.0, 0.7, [], {}],
	"salt": ["Salt", 0.1, 0.1, [], {}],
	"copper_ore": ["Copper ore", 1.4, 0.5, [], {}],
	"iron_ore": ["Iron ore", 1.6, 0.5, [], {}],
	"coal": ["Coal", 0.6, 0.5, [], {"fuel": 180.0}],
	"charcoal": ["Charcoal", 0.3, 0.6, [], {"fuel": 140.0}],
	"ash": ["Ash", 0.1, 0.3, [], {}],
	"compost": ["Compost", 0.8, 1.0, [], {}],
	# from animals and the shore
	"bone": ["Bone", 0.35, 0.5, ["blade", "shaft", "tip"], {"mat": [0.92, 1.15]}],
	"claw": ["Claw", 0.05, 0.05, ["tip", "blade"], {"mat": [1.12, 0.8]}],
	"tooth": ["Tooth", 0.03, 0.03, ["tip"], {"mat": [1.05, 0.9]}],
	"shell": ["Shell", 0.12, 0.2, ["tip"], {"mat": [0.85, 0.6]}],
	"hide": ["Raw hide", 1.6, 3.0, ["cover"], {}],
	"leather": ["Leather", 1.0, 2.0, ["skin", "cover"], {"mat": [1.0, 1.4]}],
	"fur": ["Fur", 1.3, 3.5, ["skin", "cover"], {"mat": [1.0, 1.1]}],
	"leather_strip": ["Leather strip", 0.08, 0.1, ["binding"], {"mat": [1.05, 1.45]}],
	"sinew": ["Sinew", 0.05, 0.05, ["binding"], {"mat": [1.05, 1.25]}],
	"feather": ["Feather", 0.01, 0.1, [], {}],
	"beeswax": ["Beeswax", 0.1, 0.1, [], {"fuel": 60.0}],
	"dung": ["Dung", 0.5, 0.6, [], {"fuel": 45.0}],
	"small_game": ["Small game", 1.4, 2.0, [], {"spoil": 420.0, "rots": "rotten_food"}],
	# made materials
	"rope": ["Rope", 0.4, 0.8, ["binding"], {"mat": [1.0, 1.6]}],
	"thread": ["Thread", 0.03, 0.05, [], {}],
	"cloth": ["Cloth", 0.3, 0.8, ["skin", "cover"], {"mat": [0.9, 0.8]}],
	"mat": ["Woven mat", 0.5, 1.5, ["cover"], {"fuel": 20.0}],
	"flint_blade": ["Flint blade", 0.2, 0.1, ["blade", "tip"], {"mat": [1.35, 1.1]}],
	"obsidian_blade": ["Obsidian blade", 0.18, 0.1, ["blade", "tip"], {"mat": [1.68, 0.6]}],
	"raw_brick": ["Wet brick", 1.3, 0.8, [], {}],
	"brick": ["Brick", 1.1, 0.8, [], {}],
	"copper": ["Copper bar", 0.9, 0.1, [], {}],
	"iron_bloom": ["Iron bloom", 1.6, 0.3, [], {}],
	"iron": ["Iron bar", 1.0, 0.1, [], {}],
	"copper_blade": ["Copper blade", 0.4, 0.1, ["blade", "tip", "hafting"], {"mat": [1.4, 2.0]}],
	"iron_blade": ["Iron blade", 0.85, 0.15, ["blade", "tip", "hafting"], {"mat": [1.75, 3.2]}],
	"nails": ["Nails", 0.2, 0.05, [], {}],
	"tallow": ["Tallow", 0.3, 0.3, ["fat"], {"fuel": 60.0, "spoil": 9600.0}],
	"glue": ["Hide glue", 0.2, 0.2, [], {}],
	"poison": ["Poison", 0.1, 0.1, [], {}],
	# vessels
	"raw_pot": ["Wet clay pot", 1.6, 4.0, [], {}],
	"clay_pot": ["Clay pot", 1.3, 4.0, ["pot"], {}],
	"copper_pot": ["Copper pot", 1.5, 4.0, ["pot"], {}],
	"waterskin": ["Waterskin", 0.3, 0.8, [], {}],
	"basket": ["Basket", 0.7, 3.0, [], {}],
	"bark_map": ["Bark map", 0.1, 0.4, [], {}],
	# medicine
	"herb": ["Healing herb", 0.04, 0.2, [], {"spoil": 2400.0}],
	"dried_herb": ["Dried herb", 0.02, 0.1, [], {}],
	"bandage": ["Bandage", 0.1, 0.2, [], {"medicine": {"for": ["cut", "bite", "puncture"], "blood": 0.9}}],
	"splint": ["Splint", 0.5, 1.0, [], {"medicine": {"for": ["fracture"]}}],
	"poultice": ["Herb poultice", 0.15, 0.2, [], {"medicine": {"for": ["cut", "bite", "burn"], "infection": 0.6}, "spoil": 1900.0}],
	# seeds
	"grain_seed": ["Nardoo seed", 0.03, 0.03, ["seed"], {"crop": "grain"}],
	"bean_seed": ["Lotus seed", 0.03, 0.03, ["seed"], {"crop": "beans"}],
	"squash_seed": ["Arum seed", 0.03, 0.03, ["seed"], {"crop": "squash"}],
	"tuber_seed": ["Seed tuber", 0.08, 0.08, ["seed"], {"crop": "tuber"}],
	"flax_seed": ["Bast plant seed", 0.03, 0.03, ["seed"], {"crop": "flax"}],
	"herb_seed": ["Herb seed", 0.01, 0.02, ["seed"], {"crop": "herb"}],
	"bait": ["Bait", 0.05, 0.05, [], {"spoil": 960.0}],
}

# food: item: [name, kilos, tags, [calories, protein, water, room, health], [carbs, fat, fibre, salt, c, d], seconds until it goes off at 20 degrees, more]
static var FOODS := {
	"berries": ["Berries", 0.15, ["fruit"], [100.0, 1.0, 5.0, 8.0, 0.0], [22, 0, 4, 0, 14, 0], 1200.0, {}],
	"raw_meat": ["Raw meat", 0.9, ["meat"], [400.0, 35.0, 2.0, 22.0, -8.0], [0, 22, 0, 0, 1, 1], 520.0, {"raw": 0.35}],
	"cooked_meat": ["Cooked meat", 0.7, [], [500.0, 35.0, 0.0, 22.0, 4.0], [0, 24, 0, 1, 0, 1], 1300.0, {}],
	"animal_fat": ["Animal fat", 0.4, ["fat"], [450.0, 1.0, 0.0, 9.0, 0.0], [0, 50, 0, 0, 0, 2], 1900.0, {"fuel": 50.0, "raw": 0.05}],
	"organs": ["Organs", 0.6, ["meat"], [260.0, 28.0, 3.0, 14.0, 0.0], [4, 9, 0, 1, 16, 9], 380.0, {"raw": 0.3}],
	"egg": ["Egg", 0.12, [], [110.0, 11.0, 2.0, 7.0, 0.0], [1, 9, 0, 0, 0, 5], 3400.0, {"raw": 0.12}],
	"milk": ["Nut milk", 0.5, [], [160.0, 9.0, 22.0, 11.0, 0.0], [12, 9, 0, 0, 1, 4], 600.0, {"raw": 0.04}],
	"honey": ["Honey", 0.25, [], [300.0, 0.0, 2.0, 6.0, 1.0], [76, 0, 0, 0, 0, 0], 0.0, {}],
	"coconut": ["Nypa fruit", 1.2, ["fruit"], [280.0, 3.0, 24.0, 16.0, 0.0], [14, 27, 8, 0, 4, 0], 7200.0, {}],
	"nuts": ["Nuts", 0.15, [], [260.0, 8.0, 0.0, 7.0, 0.0], [10, 24, 6, 0, 0, 0], 14000.0, {}],
	"mushroom": ["Mushroom", 0.1, ["veg"], [35.0, 4.0, 4.0, 6.0, 0.0], [4, 0, 2, 0, 1, 6], 900.0, {"raw": 0.12}],
	"greens": ["Wild greens", 0.1, ["veg"], [30.0, 2.0, 5.0, 7.0, 0.0], [5, 0, 5, 0, 24, 0], 800.0, {}],
	"wild_root": ["Wild root", 0.2, ["veg", "starch"], [120.0, 2.0, 3.0, 11.0, 0.0], [27, 0, 6, 0, 6, 0], 4800.0, {"raw": 0.05}],
	"seaweed": ["Seaweed", 0.1, ["veg"], [40.0, 3.0, 4.0, 7.0, 0.0], [7, 0, 4, 3, 6, 0], 1400.0, {}],
	"tuber": ["Tuber", 0.25, ["veg", "starch"], [150.0, 3.0, 3.0, 13.0, 0.0], [34, 0, 4, 0, 9, 0], 9600.0, {"raw": 0.06}],
	"squash": ["Arum root", 1.1, ["veg"], [150.0, 4.0, 12.0, 18.0, 0.0], [32, 0, 7, 0, 18, 0], 12000.0, {}],
	"beans": ["Lotus beans", 0.2, ["starch"], [220.0, 15.0, 0.0, 13.0, 0.0], [40, 1, 12, 0, 1, 0], 0.0, {"raw": 0.3}],
	"grain": ["Nardoo", 0.2, ["starch"], [200.0, 6.0, 0.0, 14.0, 0.0], [44, 1, 7, 0, 0, 0], 0.0, {}],
	"flour": ["Nardoo flour", 0.2, [], [200.0, 6.0, 0.0, 14.0, 0.0], [43, 1, 5, 0, 0, 0], 0.0, {}],
	"dough": ["Dough", 0.4, [], [210.0, 6.0, 6.0, 16.0, 0.0], [43, 1, 5, 0, 0, 0], 1200.0, {"raw": 0.1}],
	"river_fish": ["River fish", 0.6, ["fish"], [240.0, 30.0, 3.0, 16.0, 0.0], [0, 10, 0, 0, 0, 12], 420.0, {"raw": 0.22}],
	"sea_fish": ["Sea fish", 0.8, ["fish"], [300.0, 34.0, 2.0, 17.0, 0.0], [0, 15, 0, 1, 0, 18], 420.0, {"raw": 0.15}],
	"eel": ["Eel", 0.7, ["fish"], [380.0, 28.0, 2.0, 17.0, 0.0], [0, 27, 0, 0, 0, 22], 420.0, {"raw": 0.3}],
	"crab": ["Crab", 0.5, [], [140.0, 22.0, 2.0, 11.0, 0.0], [0, 3, 0, 2, 1, 2], 420.0, {"raw": 0.3}],
	"mussels": ["Mussels", 0.3, [], [110.0, 16.0, 3.0, 9.0, 0.0], [4, 3, 0, 2, 5, 2], 360.0, {"raw": 0.25}],
	# cooked
	"cooked_fish": ["Cooked fish", 0.5, [], [310.0, 31.0, 1.0, 16.0, 4.0], [0, 12, 0, 0, 0, 14], 1100.0, {}],
	"cooked_organs": ["Fried organs", 0.5, [], [320.0, 28.0, 1.0, 14.0, 4.0], [4, 13, 0, 1, 10, 9], 1000.0, {}],
	"cooked_egg": ["Cooked egg", 0.12, [], [130.0, 12.0, 1.0, 7.0, 1.0], [1, 10, 0, 0, 0, 5], 2200.0, {}],
	"cooked_crab": ["Boiled crab", 0.4, [], [180.0, 24.0, 2.0, 11.0, 4.0], [0, 4, 0, 2, 1, 2], 900.0, {}],
	"cooked_mussels": ["Steamed mussels", 0.3, [], [150.0, 18.0, 3.0, 9.0, 3.0], [4, 4, 0, 2, 3, 2], 800.0, {}],
	"baked_tuber": ["Baked tuber", 0.25, [], [230.0, 4.0, 2.0, 13.0, 2.0], [48, 0, 5, 0, 7, 0], 2600.0, {}],
	"roast_squash": ["Roast squash", 0.9, [], [240.0, 5.0, 9.0, 18.0, 3.0], [46, 2, 7, 0, 12, 0], 1900.0, {}],
	"roast_mushroom": ["Roast mushrooms", 0.1, [], [60.0, 5.0, 2.0, 6.0, 1.0], [5, 1, 2, 0, 0, 6], 1500.0, {}],
	"roast_nuts": ["Roast nuts", 0.15, [], [310.0, 9.0, 0.0, 7.0, 1.0], [11, 26, 6, 0, 0, 0], 14000.0, {}],
	"meat_stew": ["Meat stew", 1.0, [], [680.0, 42.0, 16.0, 25.0, 9.0], [34, 26, 6, 2, 9, 2], 1500.0, {}],
	"hearty_stew": ["Hearty stew", 1.2, [], [920.0, 52.0, 18.0, 29.0, 14.0], [66, 34, 13, 3, 14, 3], 1500.0, {}],
	"fish_soup": ["Fish soup", 1.0, [], [480.0, 36.0, 22.0, 22.0, 8.0], [26, 15, 5, 2, 9, 15], 1300.0, {}],
	"veg_soup": ["Vegetable soup", 1.0, [], [330.0, 8.0, 26.0, 20.0, 6.0], [62, 3, 13, 1, 22, 2], 1700.0, {}],
	"bean_pot": ["Lotus pot", 1.0, [], [560.0, 30.0, 14.0, 23.0, 7.0], [82, 10, 24, 2, 8, 1], 1900.0, {}],
	"bone_broth": ["Bone broth", 0.8, [], [190.0, 16.0, 30.0, 14.0, 8.0], [3, 10, 0, 3, 1, 3], 1300.0, {}],
	"porridge": ["Porridge", 0.8, [], [340.0, 10.0, 16.0, 18.0, 4.0], [68, 4, 10, 1, 0, 0], 1500.0, {}],
	"sweet_porridge": ["Berry porridge", 0.9, [], [470.0, 11.0, 18.0, 19.0, 7.0], [98, 4, 13, 1, 12, 0], 1500.0, {}],
	"berry_jam": ["Berry jam", 0.4, [], [360.0, 1.0, 5.0, 10.0, 3.0], [88, 0, 6, 0, 12, 0], 0.0, {}],
	"flatbread": ["Flatbread", 0.3, [], [330.0, 9.0, 0.0, 14.0, 3.0], [66, 3, 7, 1, 0, 0], 3800.0, {}],
	"bread": ["Bread", 0.5, [], [480.0, 14.0, 1.0, 18.0, 6.0], [94, 4, 10, 1, 0, 0], 4300.0, {}],
	"honey_cake": ["Honey cake", 0.4, [], [620.0, 13.0, 1.0, 16.0, 8.0], [104, 18, 6, 1, 0, 3], 5200.0, {}],
	"meat_pie": ["Meat pie", 0.7, [], [820.0, 40.0, 3.0, 24.0, 11.0], [72, 38, 6, 2, 1, 2], 2100.0, {}],
	"omelette": ["Omelette", 0.4, [], [340.0, 26.0, 3.0, 14.0, 6.0], [6, 25, 3, 1, 8, 13], 1100.0, {}],
	"stuffed_squash": ["Stuffed squash", 1.3, [], [700.0, 38.0, 10.0, 26.0, 11.0], [50, 27, 9, 1, 14, 2], 1500.0, {}],
	"herb_tea": ["Herb tea", 0.4, [], [15.0, 0.0, 34.0, 6.0, 5.0], [2, 0, 0, 0, 10, 0], 0.0, {}],
	"odd_stew": ["Odd stew", 0.9, [], [260.0, 12.0, 14.0, 22.0, 0.0], [24, 9, 5, 1, 3, 1], 1200.0, {}],
	"burnt_food": ["Burnt food", 0.3, [], [80.0, 3.0, 0.0, 10.0, -2.0], [14, 1, 4, 0, 0, 0], 0.0, {}],
	"rotten_food": ["Rotten food", 0.4, [], [60.0, 3.0, 2.0, 12.0, 0.0], [6, 2, 1, 0, 0, 0], 0.0, {"raw": 0.9}],
	# kept food
	"dried_meat": ["Dried meat", 0.35, [], [430.0, 36.0, -4.0, 14.0, 1.0], [0, 14, 0, 2, 0, 1], 19000.0, {}],
	"smoked_meat": ["Smoked meat", 0.5, [], [490.0, 35.0, -2.0, 17.0, 3.0], [0, 22, 0, 2, 0, 1], 14000.0, {}],
	"salted_meat": ["Salted meat", 0.7, ["meat"], [410.0, 34.0, -8.0, 18.0, 0.0], [0, 20, 0, 9, 0, 1], 24000.0, {}],
	"dried_fish": ["Dried fish", 0.25, [], [280.0, 32.0, -4.0, 11.0, 1.0], [0, 9, 0, 2, 0, 12], 19000.0, {}],
	"smoked_fish": ["Smoked fish", 0.4, [], [320.0, 32.0, -2.0, 13.0, 3.0], [0, 13, 0, 2, 0, 14], 14000.0, {}],
	"salted_fish": ["Salted fish", 0.5, ["fish"], [250.0, 30.0, -8.0, 13.0, 0.0], [0, 10, 0, 9, 0, 11], 24000.0, {}],
	"dried_berries": ["Dried berries", 0.06, ["fruit"], [100.0, 1.0, 0.0, 4.0, 0.0], [23, 0, 4, 0, 6, 0], 24000.0, {}],
	"dried_mushroom": ["Dried mushroom", 0.03, ["veg"], [35.0, 4.0, 0.0, 3.0, 0.0], [4, 0, 2, 0, 0, 5], 24000.0, {}],
	"pemmican": ["Pemmican", 0.4, [], [780.0, 34.0, -2.0, 14.0, 3.0], [22, 52, 4, 2, 5, 3], 40000.0, {}],
	"cheese": ["Cheese", 0.4, [], [420.0, 26.0, 0.0, 12.0, 2.0], [2, 34, 0, 3, 0, 4], 15000.0, {}],
	"yoghurt": ["Yoghurt", 0.5, [], [190.0, 11.0, 16.0, 11.0, 5.0], [10, 9, 0, 0, 1, 4], 2900.0, {}],
	"sour_greens": ["Soured greens", 0.4, ["veg"], [60.0, 2.0, 4.0, 9.0, 3.0], [8, 0, 7, 4, 32, 0], 24000.0, {}],
	"berry_wine": ["Berry wine", 0.7, [], [210.0, 0.0, 18.0, 9.0, 2.0], [22, 0, 0, 0, 5, 0], 0.0, {}],
	"mead": ["Mead", 0.7, [], [260.0, 0.0, 18.0, 9.0, 3.0], [30, 0, 0, 0, 0, 0], 0.0, {}],
	# water
	"waterskin_full": ["Waterskin, untreated water", 1.3, [], [0.0, 0.0, 45.0, 6.0, 0.0], [0, 0, 0, 0, 0, 0], 0.0, {"raw": 0.12, "ill": "parasites", "leaves": "waterskin", "bulk": 1.5, "about": "Untreated water can make you ill. Boil it in a pot over a fire."}],
	"waterskin_clean": ["Waterskin, clean water", 1.3, [], [0.0, 0.0, 45.0, 6.0, 0.0], [0, 0, 0, 0, 0, 0], 0.0, {"leaves": "waterskin", "bulk": 1.5}],
}

# tools: item: [name, kilos, litres, damage, reach, uses until it breaks, looks like in the hand, more]
static var TOOLS := {
	"axe": ["Axe", 1.0, 2.0, 13.0, 50.0, 90, "axe", {}],
	"spear": ["Spear", 1.1, 3.0, 20.0, 72.0, 60, "spear", {}],
	"torch": ["Torch", 0.5, 1.5, 8.0, 48.0, 60, "torch", {}],
	"knife": ["Knife", 0.25, 0.3, 11.0, 42.0, 90, "axe", {}],
	"pickaxe": ["Pickaxe", 1.5, 2.5, 12.0, 50.0, 80, "axe", {}],
	"hammer": ["Hammer", 1.1, 1.5, 12.0, 46.0, 140, "axe", {}],
	"digging_stick": ["Digging stick", 0.7, 2.0, 8.0, 54.0, 60, "spear", {}],
	"spade": ["Spade", 1.4, 3.0, 11.0, 56.0, 130, "spear", {}],
	"sickle": ["Sickle", 0.5, 1.0, 10.0, 46.0, 100, "axe", {}],
	"saw": ["Saw", 0.8, 1.5, 7.0, 42.0, 160, "axe", {}],
	"club": ["Club", 1.6, 2.5, 17.0, 50.0, 110, "axe", {}],
	"shield": ["Shield", 2.2, 4.0, 7.0, 40.0, 140, "shield", {}],
	"fishing_rod": ["Fishing rod", 0.5, 3.0, 4.0, 50.0, 60, "spear", {}],
	"bow": ["Bow", 0.7, 3.0, 5.0, 44.0, 90, "spear", {"ranged": {"ammo": "arrow", "speed": 620.0, "damage": 27.0, "kind": "arrow"}}],
	"longbow": ["Longbow", 1.0, 4.0, 5.0, 44.0, 120, "spear", {"ranged": {"ammo": "arrow", "speed": 780.0, "damage": 38.0, "kind": "arrow"}}],
	"sling": ["Sling", 0.1, 0.2, 4.0, 40.0, 80, "torch", {"ranged": {"ammo": "stone", "speed": 520.0, "damage": 15.0, "kind": "stone"}}],
	"atlatl": ["Atlatl", 0.4, 2.0, 6.0, 44.0, 80, "axe", {"ranged": {"ammo": "dart", "speed": 700.0, "damage": 34.0, "kind": "arrow"}}],
	"blowgun": ["Blowgun", 0.3, 2.0, 4.0, 44.0, 120, "spear", {"ranged": {"ammo": "poison_dart", "speed": 480.0, "damage": 4.0, "kind": "poison"}}],
	"bola": ["Bola", 0.9, 1.0, 6.0, 42.0, 20, "torch", {"thrown": true, "ranged": {"ammo": "bola", "speed": 420.0, "damage": 5.0, "kind": "bola"}}],
	"arrow": ["Arrow", 0.05, 0.2, 0.0, 0.0, 0, "", {}],
	"dart": ["Throwing dart", 0.2, 0.6, 0.0, 0.0, 0, "", {}],
	"poison_dart": ["Poison dart", 0.02, 0.05, 0.0, 0.0, 0, "", {}],
}

# clothes: item: [name, kilos, slot, warm (degrees), dry (0 to 1), armour (0 to 1), look, more room when carried on the back [kilos, litres]]
static var CLOTHES := {
	"leaf_hat": ["Leaf hat", 0.2, "head", 0.5, 0.30, 0.0, "leaf"],
	"fur_hat": ["Fur hat", 0.4, "head", 3.0, 0.20, 0.02, "fur"],
	"leather_cap": ["Leather cap", 0.4, "head", 1.2, 0.35, 0.05, "leather"],
	"bone_helmet": ["Bone helmet", 1.2, "head", 0.8, 0.20, 0.10, "bone"],
	"copper_helmet": ["Copper helmet", 1.5, "head", 0.8, 0.40, 0.14, "copper"],
	"fibre_shirt": ["Fibre shirt", 0.4, "body", 1.2, 0.05, 0.01, "fibre"],
	"cloth_shirt": ["Cloth shirt", 0.3, "body", 2.0, 0.08, 0.01, "cloth"],
	"hide_tunic": ["Hide tunic", 1.6, "body", 3.5, 0.25, 0.07, "hide"],
	"leather_coat": ["Leather coat", 2.0, "body", 4.0, 0.45, 0.12, "leather"],
	"fur_coat": ["Fur coat", 2.8, "body", 8.0, 0.30, 0.09, "fur"],
	"bone_armour": ["Bone armour", 3.6, "body", 2.0, 0.15, 0.24, "bone"],
	"copper_armour": ["Copper scales", 5.5, "body", 2.0, 0.25, 0.34, "copper"],
	"fibre_skirt": ["Fibre skirt", 0.3, "legs", 0.6, 0.05, 0.0, "fibre"],
	"cloth_trousers": ["Cloth trousers", 0.4, "legs", 1.6, 0.08, 0.01, "cloth"],
	"leather_trousers": ["Leather trousers", 1.2, "legs", 2.5, 0.35, 0.06, "leather"],
	"fur_trousers": ["Fur trousers", 1.8, "legs", 5.0, 0.25, 0.05, "fur"],
	"sandals": ["Sandals", 0.2, "feet", 0.3, 0.05, 0.0, "fibre"],
	"leather_boots": ["Leather boots", 0.8, "feet", 1.8, 0.50, 0.03, "leather"],
	"fur_boots": ["Fur boots", 1.0, "feet", 3.5, 0.40, 0.03, "fur"],
	"leather_gloves": ["Leather gloves", 0.2, "hands", 1.0, 0.30, 0.02, "leather"],
	"fur_mittens": ["Fur mittens", 0.3, "hands", 2.5, 0.25, 0.01, "fur"],
	"reed_cloak": ["Reed cloak", 0.8, "cloak", 1.0, 0.70, 0.01, "reed"],
	"leather_cloak": ["Leather cloak", 1.5, "cloak", 2.5, 0.75, 0.04, "leather"],
	"fur_cloak": ["Fur cloak", 2.2, "cloak", 6.0, 0.45, 0.04, "fur"],
	"back_basket": ["Back basket", 1.0, "back", 0.0, 0.0, 0.0, "basket", [10.0, 45.0]],
	"belt": ["Utility belt", 0.4, "belt", 0.0, 0.0, 0.02, "leather", [3.0, 8.0]],
	"hide_pack": ["Hide pack", 1.3, "back", 0.0, 0.0, 0.02, "hide", [14.0, 55.0]],
	"framed_pack": ["Framed pack", 2.0, "back", 0.0, 0.0, 0.02, "leather", [24.0, 90.0]],
}
const SLOTS := {"head": "Head", "cloak": "Shoulders", "body": "Body", "hands": "Hands", "legs": "Legs", "feet": "Feet", "back": "Back", "belt": "Belt"}

# recipes: what: [group, need, rule]
static var RECIPES := {
	"campfire": ["Camp", {"stick": 4, "stone": 3}, {}],
	# tools
	"axe": ["Tools", {"#shaft": 1, "#blade": 1, "#binding": 1}, {}],
	"torch": ["Tools", {"#shaft": 1, "fibre": 3}, {}],
	"knife": ["Tools", {"#blade": 1, "#binding": 1}, {}],
	"digging_stick": ["Tools", {"#shaft": 2}, {}],
	"hammer": ["Tools", {"#shaft": 1, "#hafting": 1, "#binding": 1}, {}],
	"pickaxe": ["Tools", {"#shaft": 1, "#blade": 2, "#binding": 2}, {"skill": ["knapping", 0.03]}],
	"sickle": ["Tools", {"#shaft": 1, "#blade": 1, "#binding": 1, "resin": 1}, {"skill": ["knapping", 0.03]}],
	"spade": ["Tools", {"#shaft": 2, "#hafting": 2, "#binding": 2}, {"skill": ["digging", 0.03]}],
	"saw": ["Tools", {"#plank": 1, "copper_blade": 2}, {"at": "workbench"}],
	"fishing_rod": ["Tools", {"#shaft": 2, "thread": 1, "#tip": 1}, {}],
	"bark_map": ["Tools", {"bark": 2, "charcoal": 1}, {}],
	# weapons
	"spear": ["Weapons", {"#shaft": 2, "#blade": 1, "#binding": 2}, {}],
	"club": ["Weapons", {"#shaft": 1, "#hafting": 1, "#binding": 2}, {}],
	"shield": ["Weapons", {"#shaft": 3, "#cover": 2, "#binding": 2}, {}],
	"sling": ["Weapons", {"#binding": 3}, {}],
	"bola": ["Weapons", {"stone": 3, "#binding": 3}, {}],
	"bow": ["Weapons", {"#shaft": 2, "#binding": 3}, {"skill": ["hunting", 0.02]}],
	"longbow": ["Weapons", {"wood": 2, "sinew": 4, "glue": 1}, {"at": "workbench", "skill": ["hunting", 0.15]}],
	"atlatl": ["Weapons", {"#shaft": 1, "#tip": 1, "#binding": 1}, {}],
	"blowgun": ["Weapons", {"bamboo": 2, "resin": 1}, {}],
	"arrow": ["Weapons", {"stick": 2, "#tip": 1, "feather": 2}, {"makes": 4}],
	"dart": ["Weapons", {"stick": 2, "#tip": 2, "#binding": 1}, {"makes": 2}],
	"poison_dart": ["Weapons", {"stick": 1, "poison": 1, "feather": 1}, {"makes": 6}],
	# materials
	"leather_strip": ["Materials", {"leather": 1}, {"makes": 6}],
	"thread": ["Materials", {"#spin": 2}, {"makes": 2}],
	"rope": ["Materials", {"fibre": 6}, {}],
	"mat": ["Materials", {"#weave": 5}, {}],
	"flint_blade": ["Materials", {"flint": 1}, {"at": "knapping_stone", "time": 8.0, "makes": 2, "skill": ["knapping", 0.02]}],
	"obsidian_blade": ["Materials", {"obsidian": 1}, {"at": "knapping_stone", "time": 8.0, "makes": 2, "skill": ["knapping", 0.08]}],
	"cloth": ["Materials", {"thread": 6}, {"at": "loom", "time": 30.0}],
	"leather": ["Materials", {"hide": 1, "bark": 2}, {"at": "tanning_rack", "time": 90.0}],
	"fur": ["Materials", {"hide": 1, "salt": 1, "animal_fat": 1}, {"at": "tanning_rack", "time": 90.0}],
	"glue": ["Materials", {"hide": 1, "ash": 1}, {"at": "campfire", "keep": ["clay_pot"]}],
	"tallow": ["Materials", {"animal_fat": 2}, {"at": "campfire", "keep": ["clay_pot"], "makes": 2}],
	"poison": ["Materials", {"mushroom": 3, "resin": 1}, {"at": "herb_table", "time": 12.0, "makes": 2}],
	"charcoal": ["Materials", {"wood": 3}, {"at": "kiln", "time": 60.0, "makes": 4}],
	"hardwood": ["Materials", {"wood": 3, "resin": 1}, {"at": "workbench", "time": 45.0, "makes": 2}],
	"salt": ["Materials", {}, {"at": "campfire", "keep": ["clay_pot"], "by": "sea", "makes": 2}],
	"bait": ["Materials", {"#fish": 1}, {"makes": 5}],
	"compost": ["Materials", {"rotten_food": 2, "straw": 1}, {"makes": 3}],
	# clay and metal
	"raw_pot": ["Clay and metal", {"clay": 3}, {}],
	"raw_brick": ["Clay and metal", {"clay": 2, "straw": 1}, {"makes": 2}],
	"clay_pot": ["Clay and metal", {"raw_pot": 1}, {"at": "kiln", "time": 45.0}],
	"brick": ["Clay and metal", {"raw_brick": 2}, {"at": "kiln", "time": 40.0, "makes": 2}],
	"copper": ["Clay and metal", {"copper_ore": 2, "charcoal": 1}, {"at": "kiln", "time": 60.0, "skill": ["pottery", 0.03]}],
	"iron_bloom": ["Clay and metal", {"iron_ore": 2, "charcoal": 2}, {"at": "forge", "time": 90.0, "skill": ["smithing", 0.08]}],
	"iron": ["Clay and metal", {"iron_bloom": 1}, {"at": "anvil", "time": 25.0, "keep": ["hammer"]}],
	"copper_blade": ["Clay and metal", {"copper": 1}, {"at": "forge", "time": 25.0}],
	"iron_blade": ["Clay and metal", {"iron": 1}, {"at": "anvil", "time": 30.0, "keep": ["hammer"]}],
	"nails": ["Clay and metal", {"iron": 1}, {"at": "anvil", "time": 20.0, "makes": 4, "keep": ["hammer"]}],
	"copper_pot": ["Clay and metal", {"copper": 3}, {"at": "anvil", "time": 40.0, "keep": ["hammer"]}],
	# carrying
	"basket": ["Carrying", {"#weave": 8}, {}],
	"belt": ["Carrying", {"leather_strip": 3, "#binding": 2}, {}],
	"back_basket": ["Carrying", {"#weave": 10, "#binding": 3}, {}],
	"hide_pack": ["Carrying", {"leather": 3, "#binding": 4}, {}],
	"framed_pack": ["Carrying", {"leather": 4, "#shaft": 4, "leather_strip": 4}, {"at": "workbench"}],
	"waterskin": ["Carrying", {"leather": 1, "sinew": 1, "resin": 1}, {}],
	# clothes
	"leaf_hat": ["Clothes", {"#cover": 3, "fibre": 2}, {}],
	"fur_hat": ["Clothes", {"fur": 1, "sinew": 1}, {}],
	"leather_cap": ["Clothes", {"leather": 1, "thread": 1}, {}],
	"bone_helmet": ["Clothes", {"bone": 5, "leather": 1, "#binding": 3}, {"skill": ["sewing", 0.05]}],
	"copper_helmet": ["Clothes", {"copper": 2, "leather": 1}, {"at": "anvil", "time": 40.0, "keep": ["hammer"]}],
	"fibre_shirt": ["Clothes", {"fibre": 12}, {}],
	"cloth_shirt": ["Clothes", {"cloth": 2, "thread": 2}, {}],
	"hide_tunic": ["Clothes", {"hide": 2, "#binding": 3}, {}],
	"leather_coat": ["Clothes", {"leather": 3, "thread": 4}, {"skill": ["sewing", 0.05]}],
	"fur_coat": ["Clothes", {"fur": 3, "sinew": 4}, {"skill": ["sewing", 0.05]}],
	"bone_armour": ["Clothes", {"bone": 12, "leather": 2, "sinew": 5}, {"skill": ["sewing", 0.10]}],
	"copper_armour": ["Clothes", {"copper": 6, "leather": 2, "leather_strip": 6}, {"at": "anvil", "time": 80.0, "keep": ["hammer"]}],
	"fibre_skirt": ["Clothes", {"fibre": 8}, {}],
	"cloth_trousers": ["Clothes", {"cloth": 2, "thread": 2}, {}],
	"leather_trousers": ["Clothes", {"leather": 2, "thread": 3}, {}],
	"fur_trousers": ["Clothes", {"fur": 2, "sinew": 3}, {}],
	"sandals": ["Clothes", {"#weave": 4}, {}],
	"leather_boots": ["Clothes", {"leather": 1, "#binding": 2, "resin": 1}, {}],
	"fur_boots": ["Clothes", {"fur": 1, "#binding": 2, "resin": 1}, {}],
	"leather_gloves": ["Clothes", {"leather": 1, "thread": 2}, {}],
	"fur_mittens": ["Clothes", {"fur": 1, "thread": 2}, {}],
	"reed_cloak": ["Clothes", {"#weave": 14, "#binding": 1}, {}],
	"leather_cloak": ["Clothes", {"leather": 3, "#binding": 2}, {}],
	"fur_cloak": ["Clothes", {"fur": 3, "#binding": 2}, {}],
	# medicine
	"bandage": ["Medicine", {"#weave": 4}, {}],
	"splint": ["Medicine", {"stick": 2, "#binding": 2}, {}],
	"poultice": ["Medicine", {"herb": 2, "honey": 1}, {"at": "herb_table", "time": 10.0}],
	# food by hand
	"raw_meat": ["Food", {"small_game": 1}, {"keep": ["knife"]}],
	"flour": ["Food", {"grain": 2}, {"keep": ["stone"], "makes": 2}],
	"dough": ["Food", {"flour": 2, "waterskin_clean": 1}, {}],
	"salted_meat": ["Food", {"raw_meat": 2, "salt": 1}, {"makes": 2}],
	"salted_fish": ["Food", {"#fish": 2, "salt": 1}, {"makes": 2}],
	"pemmican": ["Food", {"dried_meat": 1, "tallow": 1, "dried_berries": 1}, {}],
	"dried_meat": ["Food", {"#meat": 1}, {"at": "drying_rack", "time": 140.0}],
	"dried_fish": ["Food", {"#fish": 1}, {"at": "drying_rack", "time": 120.0}],
	"dried_berries": ["Food", {"berries": 2}, {"at": "drying_rack", "time": 90.0, "makes": 2}],
	"dried_mushroom": ["Food", {"mushroom": 2}, {"at": "drying_rack", "time": 90.0, "makes": 2}],
	"dried_herb": ["Food", {"herb": 2}, {"at": "drying_rack", "time": 80.0, "makes": 2}],
	"smoked_meat": ["Food", {"#meat": 1}, {"at": "smokehouse", "time": 100.0}],
	"smoked_fish": ["Food", {"#fish": 1}, {"at": "smokehouse", "time": 90.0}],
	"sour_greens": ["Food", {"greens": 3, "salt": 1}, {"at": "jars", "time": 200.0, "makes": 3}],
	"berry_wine": ["Food", {"#fruit": 4}, {"at": "jars", "time": 280.0, "makes": 2}],
	"mead": ["Food", {"honey": 2}, {"at": "jars", "time": 280.0, "makes": 2}],
	"milk": ["Food", {"nuts": 2, "waterskin_clean": 1}, {"time": 8.0, "makes": 2}],
	"yoghurt": ["Food", {"milk": 1}, {"at": "jars", "time": 80.0}],
	"cheese": ["Food", {"milk": 2, "salt": 1}, {"at": "jars", "time": 240.0, "makes": 2}],
}
# what else comes out of a recipe
const ALSO := {"raw_meat": {"hide": 1, "bone": 1, "sinew": 1}, "dough": {"waterskin": 1}, "milk": {"waterskin": 1}, "charcoal": {"ash": 1}}
# which skill a recipe practises; the group's skill when it is not here
const SKILL_OF := {"Tools": "knapping", "Weapons": "knapping", "Materials": "knapping", "Clay and metal": "pottery", "Carrying": "sewing", "Clothes": "sewing", "Medicine": "healing", "Food": "cooking", "Camp": "building",
	"copper": "smithing", "copper_blade": "smithing", "iron_bloom": "smithing", "iron": "smithing", "iron_blade": "smithing", "nails": "smithing", "copper_pot": "smithing",
	"hardwood": "chopping", "cloth": "sewing", "leather": "sewing", "fur": "sewing", "thread": "sewing", "rope": "sewing", "mat": "sewing", "copper_helmet": "smithing", "copper_armour": "smithing"}
const SKILLS := {"knapping": "Knapping", "chopping": "Woodcutting", "mining": "Mining", "digging": "Digging", "building": "Building", "sewing": "Sewing", "pottery": "Pottery", "smithing": "Smithing",
	"cooking": "Cooking", "farming": "Farming", "fishing": "Fishing", "hunting": "Hunting", "tracking": "Tracking", "healing": "Healing", "taming": "Taming", "climbing": "Climbing", "sailing": "Sailing"}
const AGES := [["Iron", ["iron", "iron_blade"]], ["Copper", ["copper", "copper_blade"]], ["Clay", ["clay_pot", "brick"]], ["Bone and hide", ["bone", "leather", "hide"]], ["Stone", []]]

static func fill() -> void:
	for t: String in TAGS: Items.NAMES["#" + t] = TAGS[t]
	for k: String in ITEMS:
		var i: Array = ITEMS[k]
		var d := {"weight": i[1], "bulk": i[2], "tags": i[3]}
		for role: String in EXTRAS:
			if EXTRAS[role].has(k) and not role.substr(1) in d.tags: d.tags.append(role.substr(1))
		d.merge(i[4])
		Items.add(k, i[0], d)
	for k: String in FOODS:
		var f: Array = FOODS[k]
		var d := {"weight": f[1], "bulk": f[1] * 1.3, "tags": f[2], "food": f[3], "rots": "rotten_food"}
		d.nutrition = {"carbs": float(f[4][0]), "fat": float(f[4][1]), "fibre": float(f[4][2]), "salt": float(f[4][3]), "c": float(f[4][4]), "d": float(f[4][5])}
		if f[5] > 0.0: d.spoil = f[5]
		d.merge(f[6], true)
		Items.add(k, f[0], d)
	for k: String in TOOLS:
		var t: Array = TOOLS[k]
		var d := {"weight": t[1], "bulk": t[2], "uses": t[5], "held": t[6]}
		if t[4] > 0.0:
			d.tool = [t[3], t[4]]
			d.tags = [k]
			if k in ["bow", "longbow"]: d.hands = 2
		else: d.tags = ["ammo"]
		d.merge(t[7])
		Items.add(k, t[0], d)
	for k: String in CLOTHES:
		var c: Array = CLOTHES[k]
		var d := {"weight": c[1], "bulk": c[1] * 3.0, "clothes": {"slot": c[2], "warm": c[3], "dry": c[4], "armour": c[5], "look": c[6]}}
		if c.size() > 7: d.carry = c[7]
		Items.add(k, c[0], d)
	for k: String in RECIPES:
		var r: Array = RECIPES[k]
		var rule: Dictionary = r[2].duplicate()
		rule.group = r[0]
		Items.recipe(k, r[1], rule)
