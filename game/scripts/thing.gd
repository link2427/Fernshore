class_name Thing extends Node2D
## Anything that grows or lies on the ground, or a campfire.

static var night := 0.0        # lights only show when it is dark
static var chill := 0.0        # what the season adds to the climate
static var bare := false       # winter: broad-leaved trees have no leaves
static var burnt := Callable() # (place) -> 0 to 1, how badly it burned here
const LUSH := [World3.MANGROVE, World3.SWAMP, World3.BAMBOO, World3.REDWOOD]      # wet enough to stay green in any heat
static var STONE := {               # what rock looks like in each kind of land
	World3.BADLANDS: Color(1.06, 0.92, 0.79), World3.VOLCANO: Color(0.42, 0.40, 0.43), World3.GLACIER: Color(0.98, 1.22, 1.45), World3.SALT: Color(1.5, 1.42, 1.32),
	World3.TAR: Color(0.62, 0.56, 0.50), World3.BEACH: Color(1.15, 1.08, 0.95), World3.SPRINGS: Color(1.25, 1.05, 0.80), World3.SWAMP: Color(0.75, 0.85, 0.62),
	World3.REDWOOD: Color(0.80, 0.88, 0.66), World3.ALPINE: Color(1.10, 1.10, 1.12), World3.CORAL: Color(1.2, 1.0, 0.9),
}
## [how much it sways, how much its leaves turn in autumn]
static var WAYS := {"leafy": [1.3, 0.18], "conifer": [0.7, 0.12], "redwood": [0.8, 0.08], "palm": [2.0, 0.0], "mangrove": [0.6, 0.0], "cypress": [0.8, 0.5], "bamboo": [2.4, 0.0],
	"ginkgo": [1.05, 0.88], "archaeanthus": [1.15, 1.0], "cheiro": [0.45, 0.12], "araucar": [0.72, 0.08], "wollemi": [0.88, 0.10], "nypa": [1.9, 0.0], "cycad": [0.84, 0.04],
	"acacia": [0.8, 0.3], "bush": [1.0, 0.8], "tuft": [1.6, 0.3], "fern": [1.4, 0.6], "blades": [1.2, 0.5], "dryblade": [1.2, 0.0], "flower": [1.2, 0.0], "reed": [2.4, 0.4], "cattail": [2.0, 0.4]}

static var looks := {}         # materials, shared by everything that is alike

const Harvest := preload("res://scripts/harvest_motion.gd")
signal landed(at: Vector2, heft: float)

var kind := ""
var left := 1
var felled := false
var look := 0
var climate := 0.0             # below 0 is warm and dry, above 0 is cold
var biome := -1                # a number from World3.NAMES, -1 on the older islands
var fuel := 0.0
var sown := false              # came up later, so it is small until it is full-grown
var dry := 0.0                 # short of water, 0 to 1: see nature.gd
var own_colour := Color.WHITE
var flick := 0.0
var art := Sprite2D.new()
var shadow := Sprite2D.new()
var light: PointLight2D
var fire: Sprite2D
var motion: Harvest

func setup(k: String, p: Vector2, n: int, id: int, c := 0.0, b := -1, own := -1) -> void:
	climate = c
	kind = k
	position = p
	left = n
	biome = b
	look = own if own >= 0 else absi(id * 7919 + id / 7)
	add_child(shadow)
	add_child(art)
	if k == "campfire":
		fire = Art.flame(self, 34.0, 52.0)
		fire.position = Vector2(0, 5)
		light = Art.glow(self, 2.5, Color(1.0, 0.62, 0.30), Vector2(0, -6))
	change(n)

func _ready() -> void:
	set_process(kind == "campfire")

static func cover(c: float) -> int: return roundi(smoothstep(0.24, 0.50, c + chill) * 3.0)      # how much snow lies on it, 0 to 3

## The material for a picture, with so much snow on it
static func dressed(family: String, snow: int) -> ShaderMaterial:
	var way: Array = WAYS.get(family, [0.0, 0.0])
	var k := "%s%d" % [family if WAYS.has(family) or family == "coral" else "still", snow]
	if not looks.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/plant.gdshader")
		m.set_shader_parameter("sway", way[0])
		m.set_shader_parameter("submerged", family == "coral")
		m.set_shader_parameter("flex", {"blades": 1.0, "dryblade": 1.0, "flower": 0.95, "fern": 0.86, "tuft": 0.74, "cattail": 0.72, "reed": 0.62, "bush": 0.33}.get(family, 0.0))
		m.set_shader_parameter("canopy", family in Art.CROWNS)
		m.set_shader_parameter("leaves", way[1])
		m.set_shader_parameter("snow", snow / 3.0)
		m.set_shader_parameter("noise", load("res://art/noise.png"))
		m.set_shader_parameter("tremble", {"conifer": 0.0011, "redwood": 0.0008, "leafy": 0.0016, "bush": 0.0022, "mangrove": 0.0016, "cypress": 0.0011,
			"ginkgo": 0.0019, "archaeanthus": 0.0017, "cheiro": 0.0008, "araucar": 0.0009, "wollemi": 0.0011, "nypa": 0.0018, "cycad": 0.0012}.get(family, 0.0))
		looks[k] = m
	return looks[k]

## World3's old tree groups still determine the solid trunks and saved resources.
## Use the remaining digits of the same seed for the canopy. leafy0 and leafy2 are tree ferns.
const CANOPY := {
	"leafy": ["leafy0", "leafy2", "cycad1", "cycad2", "ginkgo0", "ginkgo1", "ginkgo2", "archaeanthus0", "archaeanthus1", "archaeanthus2"],
	"conifer": ["conifer2", "araucar0", "araucar1", "araucar2", "wollemi0", "wollemi1", "wollemi2"],
	"conifer_snow": ["conifer_snow0", "conifer_snow1", "conifer_snow2", "wollemi0", "wollemi2"],
	"redwood": ["redwood0", "redwood1"],
	"palm": ["cycad0", "cycad1", "cycad2", "cycad3", "cheiro1", "archaeanthus1"],
	"cypress": ["cypress0", "cypress1", "archaeanthus0", "archaeanthus2", "leafy2"],
	"mangrove": ["nypa0", "nypa1", "nypa2", "mangrove0", "mangrove1"],
	"bamboo_tall": ["leafy0", "leafy2", "wollemi1", "wollemi2", "cycad1", "cycad2", "archaeanthus2"],
	"acacia": ["cheiro0", "cheiro1", "cheiro2", "cycad0", "cycad3"],
	"cactus": ["cheiro0", "cheiro1", "cheiro2", "cycad3"],
	"deadtree": ["deadtree0", "deadtree1", "deadtree2"],
}
const CUT := {"leafy": "leafy_stem", "conifer": "conifer_bare", "redwood": "redwood_bare",
	"mangrove": "leafy_bare", "cypress": "leafy_bare", "deadtree": "deadtree2"}

func _tree() -> String:
	var sort := ""
	if biome >= 0: sort = World3.tree_of(biome, look, climate)
	else:
		sort = "leafy" if look % 100 < clampf(34.0 - climate * 260.0, 0.0, 92.0) else "conifer"
		if climate > 0.36: sort = "conifer_snow"
	var stand: Array = CANOPY[sort]
	var picture: String = stand[look / 100 % stand.size()]
	var family := Art.family(picture)
	if (left <= 0 and not felled) or (bare and family in ["ginkgo", "archaeanthus"]):
		return CUT.get(family, family + "_cut")
	return picture

func _motion() -> Harvest:
	if not motion:
		motion = Harvest.new()
		add_child(motion)
	return motion

## Capture the standing crown before the ordinary stock update replaces it.
func struck(from: Vector2, action: String, remaining: int) -> void:
	if left <= remaining or not art.visible or kind == "campfire": return
	if kind == "tree" and remaining <= 0 and action in ["chop", "trample"]:
		_motion().fell(self, position - from)
	elif remaining > 0 or kind in ["tree", "bush", "tuft", "rock"]:
		_motion().kick(self, position - from, action, remaining)

func brush(force: Vector2) -> bool:
	if left <= 0 or kind not in ["tuft", "bush", "reed", "bamboo"]: return false
	if motion and motion.is_processing(): return false
	_motion().brush(force, art.scale)
	return true

func _tree_scale() -> float:
	return (0.80 + (look % 41) / 100.0) * (0.62 if biome == World3.ALPINE else 1.0)

func change(n: int) -> void:
	if motion and n > left:
		motion.stop(self)
		motion.queue_free()
		motion = null
	left = n
	if kind == "tree" and left <= 0 and felled:
		art.hide()
		shadow.hide()
		var radius := 16.0 if _tree().begins_with("redwood") else 7.5
		_motion().stump(radius * _tree_scale() * (0.57 if sown else 1.0), cover(climate))
		return
	var name := kind
	match kind:
		"tree": name = _tree()
		"bush": name = "bush%d_%d" % [look % 2, clampi(left, 0, 3)]
		"tuft": name = "tuft%d" % (look % 3) if left > 0 else "tuft_cut"
		"rock": name = "rock%d" % (look % 4)
		_:      # other kinds say for themselves: THINGS[kind].picture is a Callable(thing) -> name in art/, "" for nothing
			if Items.THINGS.get(kind, {}).has("picture"): name = Items.THINGS[kind].picture.call(self)
	art.visible = name != ""
	shadow.visible = art.visible
	if name == "": return
	Art.dress(art, name)
	Art.dress(shadow, name, true)
	# Keep low grass with the ground cover. Sorting it against the hip of a
	# large animal would draw it over the animal's shoulders and neck.
	if kind == "tuft": art.z_index = -6
	if kind != "campfire":
		art.modulate = Color.WHITE.lerp(Color(1.16, 1.04, 0.80), smoothstep(-0.12, -0.42, climate)) if kind in ["tree", "bush", "tuft"] and not biome in LUSH else Color.WHITE
		if kind == "rock": art.modulate = STONE.get(biome, Color.WHITE)
		if biome in [World3.VOLCANO, World3.TAR] and kind == "tree": art.modulate = Color(0.42, 0.38, 0.38)
		elif biome == World3.SWAMP and kind != "rock": art.modulate = Color(0.86, 0.95, 0.74)
		elif biome == World3.BAMBOO and kind != "rock": art.modulate = Color(1.04, 1.0, 0.84)
		if kind == "tree":
			var hue := (look / 1000 % 31) / 30.0
			art.modulate *= Color(0.90, 0.97, 1.06).lerp(Color(1.08, 1.04, 0.89), hue)
		if burnt.is_valid():
			var b: float = burnt.call(position)
			if b > 0.05: art.modulate = art.modulate.lerp(Color(0.16, 0.14, 0.14), b * 0.9)
		art.material = dressed(Art.family(name), cover(climate))
		own_colour = art.modulate
		tint()
	var size := 1.0
	if kind == "tree":
		size = _tree_scale()
		# Overlapping crowns still let some skylight reach the ground.
		shadow.self_modulate.a = 0.46
		var spread := 0.87 + (look / 41 % 27) / 100.0
		art.scale.x *= spread
		shadow.scale.x *= spread
	elif kind == "rock": size = (0.62 + 0.095 * left) * (0.9 + (look % 23) / 100.0) * (1.35 if biome in [World3.BADLANDS, World3.VOLCANO, World3.GLACIER] and look % 5 == 0 else 1.0)
	elif kind != "campfire": size = 0.9 + (look % 29) / 100.0
	if sown and Items.THINGS.has(kind): size *= 0.42 + 0.58 * left / Items.THINGS[kind].left
	art.scale *= size
	shadow.scale *= size
	if motion: motion.rest_scale = art.scale

func tint() -> void: if dry > 0.0 or art.modulate != own_colour: art.modulate = own_colour * Color.WHITE.lerp(Color(1.25, 0.92, 0.55), dry * (0.7 if kind == "tree" else 0.85))

func _process(dt: float) -> void:
	flick += dt
	var big := clampf(fuel / 120.0, 0.0, 1.0)
	light.enabled = fuel > 0.0
	light.energy = lerpf(0.10, 1.35, night) * (0.6 + 0.4 * big) * (1.0 + 0.07 * sin(flick * 13.0) + 0.05 * sin(flick * 23.0))
	fire.visible = fuel > 0.0
	var m: ShaderMaterial = fire.material
	m.set_shader_parameter("strength", 0.35 + 0.65 * big)
	m.set_shader_parameter("night", night)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for s: Node in [art, shadow]: if is_instance_valid(s) and s.get_parent() == null: s.free()
