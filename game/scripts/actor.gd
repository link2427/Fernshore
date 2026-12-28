class_name Actor extends Node2D
## A player or an animal. The host decides what they do; everybody else's screen follows smoothly.
## People are drawn in layers: body, coat, armour, pack, hair, beard, hat, tool, and marks such as bandages.
##
## Traits that show (all optional): "clothes" {slot: item}, "wounds", "bandage", "splint", "scars" (a list of body parts, or {part: how bad}),
## "limp", "wet", "mud", "burnt", "pale", "cold", "faint" (0 to 1 or true), "crouch", "crawl", "swim", "climb", "sleep", "sit", "down", "aim", "dodge" (true),
## "carry" (an item), "look" (see LOOK), "beard" (0 to 3), "fly" (metres above the ground, animals)

static var FULL := {"player": 100.0, "fernback": 45.0, "duskrunner": 70.0}
static var PICTURE := {      # metres wide, how far down the ground point is, how much wider the shadow picture is; then, if not 13 and 8: frames, directions
	"player": [2.1, 0.68, 1.7, 56, 16], "fernback": [3.9, 0.62, 1.6], "duskrunner": [3.7, 0.66, 1.6],
}
static var STEPS := {"player": 0.125, "fernback": 0.15, "duskrunner": 0.115}      # frames for every unit walked
const FRAMES := 13             # animals: 0 standing, 1-8 walking, 9-11 hitting, 12 lying dead
const POSES := {               # people: first frame, how many
	"stand": [0, 1], "walk": [1, 8], "hit": [9, 3], "dead": [12, 1], "run": [13, 8], "crouch": [21, 1], "sneak": [22, 4], "crawl": [26, 4], "swim": [30, 4], "climb": [34, 4],
	"carry": [38, 1], "haul": [39, 4], "sleep": [43, 1], "stagger": [44, 2], "eat": [46, 2], "dodge": [48, 2], "aim": [50, 1], "bow": [51, 1], "draw": [52, 1], "faint": [53, 1], "sit": [54, 1], "breathe": [55, 1],
}
const LOOK := {
	"skin": [Color(1, 1, 1), Color(1.13, 1.20, 1.24), Color(1.05, 1.08, 1.08), Color(0.84, 0.76, 0.68), Color(0.60, 0.50, 0.43), Color(0.40, 0.32, 0.28)],
	"tone": [Color(0.23, 0.14, 0.09), Color(0.08, 0.07, 0.07), Color(0.42, 0.25, 0.12), Color(0.86, 0.66, 0.36), Color(0.52, 0.24, 0.13), Color(0.80, 0.79, 0.77)],
	"hair": ["", "hair_tail", "hair_long", "hair_knot", "hair_curls", "hair_braids"],
	"cloth": [Color(0.58, 0.40, 0.27), Color(0.34, 0.44, 0.50), Color(0.38, 0.44, 0.28), Color(0.54, 0.27, 0.22), Color(0.64, 0.55, 0.38), Color(0.40, 0.33, 0.44), Color(0.27, 0.30, 0.32), Color(0.66, 0.62, 0.54)],
}
const TILT := 0.87
const LEFT_FROM := {"left_arm": [3, 4], "right_arm": [5, 6], "left_leg": [7, 8], "right_leg": [9, 10]}
static var stand_ins := {      # what a tool looks like in the hand when it has no picture of its own; the first word found in its name or tags wins
	"spear": "spear", "lance": "spear", "harpoon": "spear", "arrow": "spear", "torch": "torch", "lantern": "torch", "lamp": "torch", "pickaxe": "pick", "pick": "pick", "axe": "axe", "hatchet": "axe",
	"knife": "knife", "dagger": "knife", "scraper": "knife", "sickle": "knife", "machete": "knife", "blade": "knife", "bow": "bow", "club": "club", "mace": "club", "hammer": "hammer", "mallet": "hammer", "maul": "hammer",
	"shovel": "shovel", "spade": "shovel", "digging": "shovel", "hoe": "hoe", "rod": "rod", "fishing": "rod", "pole": "rod", "staff": "spear", "crutch": "rod", "pot": "pot", "bucket": "pot", "waterskin": "pot", "bowl": "pot",
}
static var MATERIAL := {       # colours of what things are made of, by a word in their name
	"fur": Color(0.52, 0.38, 0.26), "wool": Color(0.92, 0.88, 0.78), "hide": Color(0.66, 0.48, 0.32), "leather": Color(0.50, 0.32, 0.20), "bone": Color(0.74, 0.68, 0.55), "tooth": Color(1.0, 0.94, 0.80),
	"grass": Color(0.72, 0.68, 0.36), "straw": Color(0.94, 0.78, 0.44), "fibre": Color(0.66, 0.66, 0.42), "bark": Color(0.46, 0.34, 0.24), "linen": Color(0.94, 0.90, 0.80), "cloth": Color(0.80, 0.72, 0.58), "feather": Color(0.46, 0.60, 0.66),
	"scale": Color(0.42, 0.50, 0.36), "plate": Color(0.60, 0.58, 0.50), "bronze": Color(0.98, 0.66, 0.32), "copper": Color(0.98, 0.52, 0.32), "iron": Color(0.60, 0.62, 0.68), "steel": Color(0.80, 0.84, 0.92), "obsidian": Color(0.20, 0.18, 0.26), "flint": Color(0.50, 0.44, 0.40),
}
const WIDE := {"held_axe": 2.2, "held_spear": 2.2, "held_torch": 1.1, "held_knife": 1.1, "held_club": 1.3, "held_hammer": 1.1, "held_pick": 1.3, "held_bow": 1.5, "held_shovel": 2.0, "held_rod": 2.3, "held_hoe": 1.6, "held_pot": 1.1,
	"pack_basket": 1.3, "pack_leather": 1.3, "pack_quiver": 1.3}
static var where := []         # people: joints of every frame, from art/person.json
static var spots_of := {}      # direction * 100 + frame -> joints as they lie on the screen
static var grain: Texture2D

var main: Node2D
var traits := {}               # what everybody can see about it, set by the host: {"limp": 0.5, "bandage": ["left_arm"], ...}
var id := 0
var kind := "player"
var title := ""
var goal := Vector2.ZERO       # where the other computer says it is
var turn := 2                  # the way it faces: 0 right, 2 towards you, 4 left, 6 away
var moving := false
var running := false
var dead := false
var hold := ""
var hp := 100.0
var local := false             # moved by this computer, so not smoothed
var walk := 0.0
var swing := 0.0
var flash := 0.0
var coat := Color(0.66, 0.40, 0.23)
var body: Body                 # players only
var wind := 100.0              # breath left for running; each player keeps their own
var winded := false
var camp := Vector2.INF       # where they wake up after dying
var was := Vector2.INF
var view := PI / 2.0           # the way it is drawn facing; turns smoothly
var way16 := 4
var pose := "stand"
var doing := ""                # a short movement such as eating, and how long it still takes
var doing_for := 0.0
var doing_all := 1.0
var pace := 0.0                # units a second, smoothed
var since := 0.0
var hurt_at := -99.0

var art := Sprite2D.new()
var held := Sprite2D.new()
var held_behind := Sprite2D.new()
var shadow := Sprite2D.new()
var over := Node2D.new()
var marks: Node2D
var layers := {}
var light: PointLight2D
var flame: Sprite2D
var look := ShaderMaterial.new()
var tool_look := ShaderMaterial.new()

# only used by the host
var bag := {}
var busy := 0.0
var back := 0.0
var meat := 0
var mind := {}

func person() -> bool: return kind == "player"
func frames() -> int: return PICTURE[kind][3] if PICTURE[kind].size() > 3 else FRAMES
func ways() -> int: return PICTURE[kind][4] if PICTURE[kind].size() > 4 else 8

func _ready() -> void:
	since = randf() * 9.0
	view = turn * PI / 4.0
	look.shader = load("res://art/person.gdshader" if person() else "res://art/figure.gdshader")
	look.set_shader_parameter("cloth", Vector3(coat.r, coat.g, coat.b))
	add_child(shadow)
	if person():
		if where.is_empty(): where = JSON.parse_string(FileAccess.get_file_as_string("res://art/person.json"))
		if grain == null: grain = load("res://art/noise.png")
		look.set_shader_parameter("grain", grain)
		tool_look.shader = load("res://art/figure.gdshader")
		for s: Sprite2D in [held_behind, held]:
			s.material = tool_look
			s.visible = false
			s.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(held_behind)
	add_child(art)
	art.material = look
	if person():
		for s: Sprite2D in [art, shadow]: s.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		marks = Node2D.new()
		marks.draw.connect(_draw_marks)
		add_child(marks)
		add_child(held)
	for s: Sprite2D in [shadow, art]:
		s.hframes = frames()
		s.vframes = ways()
	Art.as_shadow(shadow)
	wear(art, "person_fit" if person() else kind)
	wear(shadow, "person_shadow" if person() else kind + "_shadow", PICTURE[kind][2])
	over.draw.connect(_draw_over)
	over.z_index = 5
	add_child(over)

func wear(s: Sprite2D, name: String, wide := 1.0) -> void:
	var t := Art.picture(name)
	if s.texture == t: return
	s.texture = t
	var cell := t.get_width() / float(frames())
	s.scale = Vector2.ONE * PICTURE[kind][0] * wide * Art.M / cell
	s.offset = Vector2(0, (0.5 - PICTURE[kind][1]) * cell)
	if s == art and person(): look.set_shader_parameter("mask", load("res://art/%s_m.png" % name))

func face(way: Vector2) -> void:
	if way.length() <= 0.05: return
	turn = posmod(roundi(way.angle() / (PI / 4.0)), 8)
	if local: exact = way.angle()
var exact := NAN

func ahead() -> Vector2:
	return Vector2.from_angle(turn * PI / 4.0)

func build() -> String:
	if body.fat > 17.0: return "person_heavy"
	if body.muscle > 34.0: return "person_strong"
	return "person_lean" if body.muscle < 23.5 else "person_fit"

## A short movement: "eat", "stagger", "dodge"
func play(what: String, long := 0.5) -> void:
	doing = what
	doing_for = long
	doing_all = long

func much(trait_name: String) -> float:
	var v: Variant = traits.get(trait_name, 0.0)
	if v is bool: return 1.0 if v else 0.0
	if v is float or v is int: return clampf(v, 0.0, 1.0)
	return 0.0 if v == null or (v is String or v is Array or v is Dictionary) and v.is_empty() else 1.0

func _process(dt: float) -> void:
	if not local:
		position = goal if position.distance_to(goal) > 260.0 else position.lerp(goal, 1.0 - exp(-14.0 * dt))
	var step := position - was if was != Vector2.INF else Vector2.ZERO
	var gone := step.length()
	was = position
	since += dt
	if gone < 60.0 and dt > 0.0: pace = lerpf(pace, gone / dt, 1.0 - exp(-9.0 * dt))
	if moving and not dead: walk += clampf(gone * STEPS[kind], dt * 3.0, dt * 26.0) if gone < 60.0 else 0.0
	swing = maxf(0.0, swing - dt * 3.2)
	if flash >= 1.0:
		hurt_at = since
		if person() and doing == "": play("stagger", 0.28)
	flash = maxf(0.0, flash - dt * 4.0)
	doing_for -= dt
	if doing_for <= 0.0: doing = ""
	_look_round(step, dt)
	var f := _person_frame() if person() else _animal_frame()
	art.frame = way16 * frames() + f
	shadow.frame = art.frame
	shadow.self_modulate.a = 0.62 * (1.0 - 0.75 * Thing.night)
	look.set_shader_parameter("flash", flash)
	if person(): _dress(f)
	else:
		var up: float = traits.get("fly", 0.0) * Art.M
		art.position.y = -up * TILT
		shadow.self_modulate.a *= clampf(1.0 - up / 400.0, 0.3, 1.0)
	over.queue_redraw()

func _look_round(step: Vector2, dt: float) -> void:
	var n := ways()
	var to := turn * PI / 4.0
	if n == 8:
		way16 = turn
		return
	if not is_nan(exact) and local: to = exact
	elif moving and step.length() > dt * 30.0:
		if absf(angle_difference(step.angle(), to)) < 0.6: to = step.angle()
	elif absf(angle_difference(view, to)) < 0.42: to = view
	view = lerp_angle(view, to, 1.0 - exp(-(20.0 if local else 13.0) * dt))
	var part := TAU / n
	if absf(angle_difference(view, way16 * part)) > part * 0.62: way16 = posmod(roundi(view / part), n)

func _animal_frame() -> int:
	if dead: return 12
	if swing > 0.0: return 9 + clampi(int((1.0 - swing) * 3.0), 0, 2)
	return 1 + int(walk) % 8 if moving else 0

func _person_frame() -> int:
	pose = _pose()
	var p: Array = POSES[pose]
	match pose:
		"hit": return p[0] + clampi(int((1.0 - swing) * 3.0), 0, 2)
		"stagger", "eat": return p[0] + int(since * 5.0) % 2
		"dodge": return p[0] + (1 if doing_for < doing_all * 0.65 or doing == "" and int(since * 6.0) % 2 == 0 else 0)
		"walk", "run": return p[0] + int(walk * (0.72 if pose == "run" else 1.0)) % 8
		"swim": return p[0] + int(since * (5.0 if moving else 2.0)) % 4
		"sneak", "crawl", "haul", "climb": return p[0] + int(walk * 0.6) % 4
	return p[0]

func _pose() -> String:
	if dead: return "dead"
	if much("sleep") > 0.0: return "sleep"
	if much("faint") > 0.5: return "faint"
	if much("down") > 0.0: return "crawl" if moving else "faint"
	if doing != "" and swing <= 0.0 and POSES.has(doing) and (doing != "stagger" or not moving): return doing
	if much("dodge") > 0.0: return "dodge"
	if much("swim") > 0.0: return "swim"
	if much("climb") > 0.0: return "climb"
	var bow := held_kind() == "bow"
	if swing > 0.0: return "draw" if bow else "hit"
	if much("aim") > 0.0: return "draw" if bow else "aim"
	if much("crawl") > 0.0: return "crawl"
	if much("crouch") > 0.0: return "sneak" if moving else "crouch"
	if much("carry") > 0.0: return "haul" if moving else "carry"
	if moving: return "run" if running and local or not local and pace > 158.0 else "walk"
	if much("sit") > 0.0: return "sit"
	return "breathe" if sin(since * 2.1) > 0.0 else "stand"

# ------------------------------------------------------------ where things are on the screen
static func seen(v: Vector3) -> Vector2: return Vector2(v.x, v.z * sin(TILT) - v.y * cos(TILT)) * Art.M
static func turned(v: Vector3, a: float) -> Vector3: return Vector3(cos(a) * v.x - sin(a) * v.z, v.y, sin(a) * v.x + cos(a) * v.z)

## Every joint of a frame, already turned: [places in metres, tool direction, how far the chest leans, how far the head does]
func joints() -> Array:
	var f := art.frame % frames()
	var k := way16 * 100 + f
	if not spots_of.has(k):
		var w: Dictionary = where[f]
		var a := way16 * TAU / 16.0 - PI / 2.0
		var list := PackedVector3Array()
		for i in 14: list.append(turned(Vector3(w.j[i * 3], w.j[i * 3 + 1], w.j[i * 3 + 2]), a))
		spots_of[k] = [list, turned(Vector3(w.tool[0], w.tool[1], w.tool[2]), a), float(w.back), float(w.head)]
	return spots_of[k]

func layer(name: String, before: Node = marks) -> Sprite2D:
	if not layers.has(name):
		var s := Sprite2D.new()
		s.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.material = ShaderMaterial.new()
		s.material.shader = load("res://art/figure.gdshader")
		add_child(s)
		move_child(s, before.get_index())
		layers[name] = s
	return layers[name]

## Something stiff: the picture nearest to how it is turned
func stiff(s: Sprite2D, file: String, at: Vector3, facing: float, tilt: float, first: float) -> void:
	var t := Art.picture(file)
	if s.texture != t:
		s.texture = t
		s.hframes = 16
		s.vframes = 7
		s.scale = Vector2.ONE * WIDE.get(file, 0.9) * Art.M / (t.get_width() / 16.0)
	s.position = seen(at)
	s.frame = clampi(roundi((tilt - first) / 30.0), 0, 6) * 16 + posmod(roundi(facing / (TAU / 16.0)), 16)
	s.visible = true

func tint(s: Sprite2D, c: Color) -> void:
	s.material.set_shader_parameter("cloth", Vector3(c.r, c.g, c.b))
	s.material.set_shader_parameter("flash", flash)

# ------------------------------------------------------------ clothes and tools
static func words_of(item: String) -> String:
	return item + " " + " ".join(PackedStringArray(Items.DATA.get(item, {}).get("tags", [])))

static func material(item: String, usual: Color) -> Color:
	var d: Dictionary = Items.DATA.get(item, {})
	if d.has("tint"): return d.tint
	for w: String in MATERIAL:
		if w in item: return MATERIAL[w]
	return usual

func held_kind() -> String:
	if hold == "": return ""
	if not kinds.has(hold):
		var found := "club"
		var w := words_of(hold)
		for k: String in stand_ins:
			if k in w:
				found = stand_ins[k]
				break
		kinds[hold] = found
	return kinds[hold]
static var kinds := {}

## Which picture a piece of clothing uses: [layer, picture, colour]. An item may say so itself with DATA[item].look = ["coat"|"armour"|"hat_fur"|"pack_basket"|"tunic"|"trousers"|"boots", colour]
static func garment(slot: String, item: String) -> Array:
	var d: Variant = Items.DATA.get(item, {}).get("look")
	if d is Array and not d.is_empty():
		return [String(d[0]).get_slice("_", 0), d[0], d[1] if d.size() > 1 else material(item, Color(0.8, 0.7, 0.55))]
	var has := func(list: Array) -> bool: return list.any(func(w: String) -> bool: return w in item)
	match slot:
		"head", "hat", "face":
			var hat := "hat_band"
			if has.call(["straw", "sun", "grass", "leaf", "wide"]): hat = "hat_straw"
			elif has.call(["fur", "hood", "wool", "warm"]): hat = "hat_fur"
			elif has.call(["helm", "bone", "skull", "horn"]): hat = "hat_helmet"
			elif has.call(["leather", "hide", "cap", "hat"]): hat = "hat_leather"
			return ["hat", hat, material(item, Color(0.8, 0.68, 0.5))]
		"back", "pack": return ["pack", "pack_quiver" if "quiver" in item else "pack_basket" if has.call(["basket", "wicker", "frame"]) else "pack_leather", material(item, Color(0.7, 0.55, 0.4))]
		"legs", "trousers": return ["trousers", "", material(item, Color(0.55, 0.45, 0.33))]
		"feet", "boots", "shoes": return ["boots", "", material(item, Color(0.9, 0.8, 0.7))]
		"hands", "neck", "belt": return ["", "", Color.WHITE]
	if has.call(["armour", "armor", "plate", "scale", "bone", "shield"]) or slot in ["armour", "armor"]: return ["armour", "wear_armour", material(item, Color(0.8, 0.74, 0.6))]
	if has.call(["fur", "coat", "cloak", "parka", "cape", "poncho", "wool"]) or slot in ["outer", "cloak"]: return ["coat", "wear_coat", material(item, Color(0.55, 0.42, 0.3))]
	return ["tunic", "", material(item, Color(0.7, 0.6, 0.45))]

func looks() -> Dictionary:
	var l: Dictionary = traits.get("look", {})
	if l.is_empty():
		var h := absi(hash(title) * 7919 + hash(title + "x"))
		l = {"skin": h % 6, "hair": h / 7 % 6, "tone": [0, 0, 1, 2, 3, 0, 2, 4, 1][h / 43 % 9], "beard": h / 11 % 2 == 0, "cloth": h / 101 % 8}
	return l

func _dress(f: int) -> void:
	wear(art, build())
	var j := joints()
	var facing := way16 * TAU / 16.0
	var l := looks()
	var cloth: Color = LOOK.cloth[posmod(int(l.cloth), 8)] if l.has("cloth") else coat
	var tone: Color = LOOK.tone[posmod(int(l.get("tone", 0)), 6)]
	var skin: Color = LOOK.skin[posmod(int(l.get("skin", 0)), 6)]
	var legs := Vector4.ZERO
	var leather := Color.WHITE
	var on := {}
	var worn: Variant = traits.get("clothes", {})
	if worn is Dictionary:
		for slot: String in worn:
			if not worn[slot] is String or worn[slot] == "": continue
			var g := garment(slot, worn[slot])
			var c: Color = g[2]
			match g[0]:
				"tunic": cloth = c
				"trousers": legs = Vector4(c.r, c.g, c.b, 1.0)
				"boots": leather = c * 1.25
				"coat": on.coat = ["wear_coat", c]
				"armour": on.armour = ["wear_armour", c]
				"hat", "pack": on[g[0]] = [g[1], c]
	if much("sleep") > 0.0: on.erase("pack")
	var style: String = LOOK.hair[posmod(int(l.get("hair", 0)), 6)]
	var grown: int = traits.get("beard", 0)
	if style != "" and (not on.has("hat") or on.hat[0] in ["hat_band", "hat_straw"]): on.hair = [style, tone]
	if l.get("beard", false) and grown > 1: on.beard = ["beard_long" if grown > 3 else "beard_short", tone]
	var dip := 0.0
	var tilt := 0.0
	var limp := much("limp")
	if limp > 0.0 and moving and pose in ["walk", "run", "sneak"]:
		var beat := maxf(0.0, sin((f - 1) / 8.0 * TAU))
		dip = beat * 1.6 * limp
		tilt = beat * 0.07 * limp
	art.position.y = dip
	art.rotation = tilt
	for k: String in ["coat", "armour", "pack", "beard", "hair", "hat"]:
		if not on.has(k):
			if layers.has(k): layers[k].visible = false
			continue
		if not layers.has(k) and layers.is_empty(): for n: String in ["coat", "armour", "pack", "beard", "hair", "hat"]: layer(n).visible = false      # so that they lie in this order
		var s := layer(k)
		if k in ["coat", "armour"]:
			if s.hframes == 1:
				s.hframes = 56
				s.vframes = 16
			wear(s, on[k][0])
			s.scale.x = s.scale.y * {"person_heavy": 1.20, "person_strong": 1.07}.get(build(), 1.0)
			s.frame = art.frame
			s.visible = true
		elif k == "pack": stiff(s, on[k][0], j[0][1], facing, rad_to_deg(j[2]), -90.0)
		else: stiff(s, on[k][0], j[0][2], facing, rad_to_deg(j[3]), -90.0)
		if not k in ["coat", "armour"]: s.position.y += dip
		else: s.position.y = dip
		tint(s, on[k][1])
	look.set_shader_parameter("cloth", Vector3(cloth.r, cloth.g, cloth.b))
	look.set_shader_parameter("skin", Vector3(skin.r, skin.g, skin.b))
	look.set_shader_parameter("hair", Vector3(tone.r, tone.g, tone.b))
	look.set_shader_parameter("leather", Vector3(leather.r, leather.g, leather.b))
	look.set_shader_parameter("legs", legs)
	for k: String in ["wet", "mud", "burnt", "pale", "cold"]: look.set_shader_parameter(k, much(k))
	shadow.visible = pose != "swim"
	marks.position.y = dip
	marks.queue_redraw()
	_take_in_hand(j, facing)

func _take_in_hand(j: Array, facing: float) -> void:
	var there := hold != "" and not dead and not pose in ["sleep", "carry", "haul", "climb", "swim", "eat"]
	held.visible = false
	held_behind.visible = false
	if there:
		var d: Vector3 = j[1]
		var hand: Vector3 = j[0][6]
		var front: bool = (hand + d * 0.2).z > -0.06 or j[2] > 1.2
		var s := held if front else held_behind
		var own := "tool_" + hold
		var sheet := Art.has(own)
		var file := "held_" + (hold if Art.has("held_" + hold) else held_kind())
		var level := Vector2(d.x, d.z)
		var a := level.angle() if level.length() > 0.25 else facing
		var c := Color.WHITE
		if sheet and Art.picture(own).get_width() / 13 == Art.picture(own).get_height() / 8:      # made with bake.gd: 13 frames, 8 directions, as the hand of a standing person holds it
			if s.texture != Art.picture(own):
				s.texture = Art.picture(own)
				s.hframes = 13
				s.vframes = 8
				s.scale = Vector2.ONE * 2.9 * Art.M / (s.texture.get_width() / 13.0)
				s.offset = Vector2(0, (0.5 - 0.76) * s.texture.get_width() / 13.0)
			var w := posmod(roundi(facing / (PI / 4.0)), 8)
			var old := {9: 9, 10: 10, 11: 11}.get(art.frame % 56, 0) as int
			s.frame = w * 13 + old
			s.rotation = 0.0
			s.position = seen(hand) - seen(turned(Vector3(0.28, 0.98, 0.20) if old == 0 else [Vector3(0.30, 1.58, -0.02), Vector3(0.18, 1.36, 0.42), Vector3(0.05, 1.0, 0.42)][old - 9], w * PI / 4.0 - PI / 2.0))
			s.visible = true
		elif sheet:      # one picture, lying from the lower left to the upper right
			s.texture = Art.picture(own)
			s.hframes = 1
			s.vframes = 1
			s.offset = Vector2.ZERO
			var long: float = Items.DATA.get(hold, {}).get("long", 0.8)
			s.scale = Vector2.ONE * long * Art.M / (s.texture.get_width() * 1.2)
			s.rotation = seen(d).angle() + PI / 4.0
			s.position = seen(hand + d * long * 0.25)
			s.visible = true
		else:
			s.offset = Vector2.ZERO
			var tilt := rad_to_deg(acos(clampf(d.y, -1.0, 1.0)))
			stiff(s, file, hand, a, tilt, 0.0)
			var row := deg_to_rad(roundf(tilt / 30.0) * 30.0)
			var col := roundf(a / (TAU / 16.0)) * TAU / 16.0
			var baked := seen(Vector3(cos(col) * sin(row), cos(row), sin(col) * sin(row)))
			s.rotation = angle_difference(baked.angle(), seen(d).angle()) if baked.length() > 8.0 else 0.0
			c = material(hold, Color(0.62, 0.62, 0.62))
		tool_look.set_shader_parameter("cloth", Vector3(c.r, c.g, c.b))
		tool_look.set_shader_parameter("flash", flash)
	var lit := there and held_kind() == "torch" and not traits.has("unlit")
	if lit and light == null:
		light = Art.glow(self, 1.9, Color(1.0, 0.66, 0.34), Vector2.ZERO)
		flame = Art.flame(self, 13.0, 22.0)
	if light == null: return
	light.enabled = lit
	flame.visible = lit
	if not lit: return
	flame.position = seen(j[0][6] + j[1] * 0.42) + Vector2(0, 2)
	light.position = flame.position * Vector2(1, 0.4)
	var t := since * 1.0
	light.energy = lerpf(0.06, 1.0, Thing.night) * (1.0 + 0.05 * sin(t * 17.0) + 0.04 * sin(t * 29.0 + 1.0))
	flame.material.set_shader_parameter("night", Thing.night)

# ------------------------------------------------------------ bandages, wounds, what is carried
## Accepts ["left_arm"], {"left_arm": 0.6}, [["left_arm", "cut", 0.6]] and [{"part": "left_arm", "bad": 0.6}]
static func parts_of(v: Variant) -> Dictionary:
	var out := {}
	if v is String: out[v] = 1.0
	elif v is Dictionary:
		for k: Variant in v: out[str(k)] = float(v[k]) if v[k] is float or v[k] is int else 1.0
	elif v is Array:
		for e: Variant in v:
			if e is String: out[e] = 1.0
			elif e is Dictionary and e.has("part"): out[e.part] = maxf(out.get(e.part, 0.0), e.get("bad", 1.0))
			elif e is Array:
				var part := ""
				var bad := 1.0
				for x: Variant in e:
					if x is String and x in Medical.PARTS: part = x
					elif x is float or x is int: bad = x
				if part != "": out[part] = maxf(out.get(part, 0.0), bad)
	return out

## The ends of a body part on the screen, or nothing when it is hidden: [from, to, width]
func limb(part: String) -> Array:
	var p: PackedVector3Array = joints()[0]
	var a := way16 * TAU / 16.0 - PI / 2.0
	var front := turned(Vector3(0, 0, 1), a).z
	if LEFT_FROM.has(part):
		var i: Array = LEFT_FROM[part]
		var m := (p[i[0]] + p[i[1]]) * 0.5
		if part.ends_with("arm") and m.z < -0.14: return []
		return [seen(p[i[0]]), seen(p[i[1]]), 2.6 if part.ends_with("arm") else 3.5]
	if part == "head":
		var side := turned(Vector3(0.10, 0.06, 0.0), a)
		return [seen(p[2] - side + Vector3(0, 0.10, 0)), seen(p[2] + side + Vector3(0, 0.02, 0)), 2.4]
	if front < -0.1 or joints()[2] > 1.2: return []
	var c := p[1] if part == "chest" else p[0].lerp(p[1], 0.35)
	var out := turned(Vector3(0, 0, 0.15 + maxf(0.0, body.fat - 12.0) * 0.006), a)
	var wide := turned(Vector3(0.13, 0.0, 0.0), a)
	return [seen(c + out - wide), seen(c + out + wide), 4.4]

func _draw_marks() -> void:
	var tied := parts_of(traits.get("bandage"))
	var hurt := parts_of(traits.get("wounds"))
	var old := parts_of(traits.get("scars"))
	for part: String in old:
		if hurt.has(part) or tied.has(part): continue
		var l := limb(part)
		if l.is_empty(): continue
		var m: Vector2 = l[0].lerp(l[1], 0.55)
		marks.draw_line(m + Vector2(-1.1, -0.9), m + Vector2(1.1, 0.8), Color(0.93, 0.70, 0.62, 0.75), 0.55, true)
	for part: String in hurt:
		if tied.has(part): continue
		var l := limb(part)
		if l.is_empty(): continue
		var n := 1 + int(clampf(hurt[part], 0.0, 1.0) * 2.9)
		for i in n:
			var m: Vector2 = l[0].lerp(l[1], 0.35 + 0.17 * i)
			var d: Vector2 = Vector2(1.2, 0.75 - 0.5 * (i % 2)) * (0.5 + 0.35 * hurt[part])
			marks.draw_line(m - d, m + d, Color(0.26, 0.03, 0.03, 0.8), 0.8, true)
			marks.draw_line(m - d * 0.7, m + d * 0.7, Color(0.62, 0.09, 0.07), 0.4, true)
		if hurt[part] > 0.6: marks.draw_line(l[0].lerp(l[1], 0.5), l[0].lerp(l[1], 0.98), Color(0.45, 0.03, 0.02, 0.7), 0.9, true)
	for part: String in tied:
		var l := limb(part)
		if l.is_empty(): continue
		var a: Vector2 = l[0].lerp(l[1], 0.22 if LEFT_FROM.has(part) else 0.0)
		var b: Vector2 = l[0].lerp(l[1], 0.80 if LEFT_FROM.has(part) else 1.0)
		var across: Vector2 = (b - a).orthogonal().normalized() * l[2] * 0.5
		marks.draw_line(a, b, Color(0.55, 0.50, 0.42), l[2] + 0.5, true)
		marks.draw_line(a, b, Color(0.90, 0.86, 0.76), l[2], true)
		if LEFT_FROM.has(part):
			for i in 4:
				var m := a.lerp(b, (i + 0.5) / 4.0)
				marks.draw_line(m - across + (b - a) * 0.06, m + across - (b - a) * 0.06, Color(0.66, 0.61, 0.52), 0.35, true)
		if hurt.get(part, 0.0) > 0.35: marks.draw_circle(a.lerp(b, 0.5), 0.9, Color(0.66, 0.10, 0.08, 0.85))
	for part: String in parts_of(traits.get("splint")):
		var l := limb(part)
		if l.is_empty() or not LEFT_FROM.has(part): continue
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var across: Vector2 = (b - a).orthogonal().normalized() * l[2] * 0.55
		for s: float in [-1.0, 1.0]:
			marks.draw_line(a + across * s, b + across * s, Color(0.24, 0.15, 0.08), 1.3, true)
			marks.draw_line(a + across * s, b + across * s, Color(0.56, 0.39, 0.23), 0.8, true)
		for t: float in [0.2, 0.75]: marks.draw_line(a.lerp(b, t) - across * 1.3, a.lerp(b, t) + across * 1.3, Color(0.86, 0.80, 0.66), 0.9, true)
	if pose in ["carry", "haul"]:
		var p: PackedVector3Array = joints()[0]
		var at := seen((p[4] + p[6]) * 0.5 + Vector3(0, 0.05, 0))
		var what: Variant = traits.get("carry")
		var picture: Texture2D = UI.icon(what) if what is String else null
		if (p[4] + p[6]).z > -0.1 and picture: marks.draw_texture_rect(picture, Rect2(at - Vector2(9, 10), Vector2(18, 18)), false)

func _draw_over() -> void:
	if person() or dead or hp >= FULL[kind] or since - hurt_at > 6.0: return
	var a := clampf(6.0 - (since - hurt_at), 0.0, 1.0)
	var y: float = -44.0 - traits.get("fly", 0.0) * Art.M
	over.draw_rect(Rect2(-17, y - 1, 34, 5), Color(0.05, 0.06, 0.06, 0.7 * a))
	over.draw_rect(Rect2(-16, y, 32.0 * hp / FULL[kind], 3), Color(0.83, 0.32, 0.26, a))

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for s: Node in [held, held_behind, over, art, shadow]: if is_instance_valid(s) and s.get_parent() == null: s.free()      # parts an animal never used
