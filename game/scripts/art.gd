class_name Art extends RefCounted
## Finds the pictures in art/ and puts them on the ground in the right size. 26 units are a metre.

const M := 26.0
const CROWNS := ["conifer", "leafy", "redwood", "mangrove", "acacia", "palm", "cypress", "bamboo",
	"ginkgo", "archaeanthus", "cheiro", "araucar", "wollemi", "nypa", "cycad"]
static var SIZE := {      # metres wide and high, and how far down the picture the ground point is
	"ginkgo": [6.2, 6.6, 0.85], "archaeanthus": [6.4, 5.8, 0.82], "cheiro": [5.6, 5.0, 0.78],
	"araucar": [7.6, 8.0, 0.87], "wollemi": [5.4, 7.0, 0.86], "nypa": [6.6, 6.2, 0.69], "cycad": [5.6, 5.2, 0.82],
	"conifer": [4.4, 6.6, 0.86], "leafy": [5.2, 5.2, 0.78], "bush": [1.9, 1.7, 0.72], "tuft": [1.7, 1.6, 0.70],
	"fern": [1.9, 1.7, 0.60], "blades": [1.0, 0.9, 0.66], "rock": [2.2, 2.2, 0.66], "herb": [1.3, 1.3, 0.72], "campfire": [1.6, 1.6, 0.55],
}
static var SHADOW_WIDER := {"rock": 1.5, "campfire": 1.3}
static var kept := {}
static var there := {}

## Whether there is a picture with this name
static func has(name: String) -> bool:
	if not there.has(name): there[name] = ResourceLoader.exists("res://art/%s.png" % name)
	return there[name]

static func picture(name: String) -> Texture2D:
	if not kept.has(name):
		var file := name
		if name.begins_with("tool_") and not ResourceLoader.exists("res://art/%s.png" % name): file = "tool_" + Items.DATA.get(name.trim_prefix("tool_"), {}).get("held", "spear")      # tools without a picture of their own in the hand
		var t := CanvasTexture.new()
		t.diffuse_texture = load("res://art/%s.png" % file)
		if ResourceLoader.exists("res://art/%s_n.png" % file): t.normal_texture = load("res://art/%s_n.png" % file)
		kept[name] = t
	return kept[name]

static func family(name: String) -> String:
	for k: String in SIZE:
		if name.begins_with(k): return k
	return ""

static func dress(s: Sprite2D, name: String, shadow := false) -> void:
	var f := family(name)
	var m: Array = SIZE[f]
	var wide: float = SHADOW_WIDER.get(f, 2.4) if shadow else 1.0
	s.texture = picture(name + "_shadow") if shadow else picture(name)
	var px := s.texture.get_size()
	s.scale = Vector2(m[0], m[1]) * wide * M / px
	s.offset = Vector2(0, (0.5 - m[2]) * px.y)
	if shadow: as_shadow(s, f in CROWNS or f == "deadtree")

static var shade := {}
static func as_shadow(s: Sprite2D, tall := false) -> void:
	if not shade.has(tall):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://art/cast.gdshader")
		mat.set_shader_parameter("tall", tall)
		shade[tall] = mat
	s.material = shade[tall]
	s.z_index = -5
	s.light_mask = 0
	s.self_modulate = Color(0.05, 0.07, 0.12, 0.62)

static var _soft: ShaderMaterial
static func glow(to: Node2D, size: float, tint: Color, at: Vector2) -> PointLight2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1), Color(0.72, 0.72, 0.72), Color(0.30, 0.30, 0.30), Color(0.07, 0.07, 0.07), Color(0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var l := PointLight2D.new()
	l.texture = tex
	l.texture_scale = size
	l.color = tint
	l.height = 34.0
	if tint.r > tint.b: l.add_to_group("hearth_lights")
	l.position = at
	to.add_child(l)
	return l

static func flame(to: Node2D, wide: float, high: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://art/noise.png")
	s.scale = Vector2(wide, high) / 256.0
	s.offset = Vector2(0, -128)
	var m := ShaderMaterial.new()
	m.shader = load("res://art/flame.gdshader")
	m.set_shader_parameter("noise", s.texture)
	s.material = m
	to.add_child(s)
	return s
