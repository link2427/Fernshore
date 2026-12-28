class_name Art extends RefCounted
## Finds the pictures in art/ and puts them on the ground in the right size. 26 units are a metre.

const M := 26.0
const SIZE := {      # metres wide and high, and how far down the picture the ground point is
	"conifer": [4.4, 6.6, 0.86], "leafy": [5.2, 5.2, 0.78], "bush": [1.9, 1.7, 0.72], "tuft": [1.7, 1.6, 0.70],
	"fern": [1.9, 1.7, 0.60], "blades": [1.0, 0.9, 0.66], "rock": [2.2, 2.2, 0.66], "campfire": [1.6, 1.6, 0.55],
}
const SHADOW_WIDER := {"rock": 1.5, "campfire": 1.3}
static var kept := {}

static func picture(name: String) -> Texture2D:
	if not kept.has(name):
		var t := CanvasTexture.new()
		t.diffuse_texture = load("res://art/%s.png" % name)
		if ResourceLoader.exists("res://art/%s_n.png" % name): t.normal_texture = load("res://art/%s_n.png" % name)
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
	if not shadow: s.material = wind(name)
	if shadow: as_shadow(s)

static var _wind := {}
## Plants of a family share one wind; higher plants bend further
static func wind(name: String) -> ShaderMaterial:
	var f := family(name)
	if f in ["rock", "campfire", ""]: return null
	if not _wind.has(f):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/wind.gdshader")
		m.set_shader_parameter("noise", load("res://art/noise.png"))
		m.set_shader_parameter("foot", SIZE[f][2])
		m.set_shader_parameter("bend", {"conifer": 4.0, "leafy": 3.0, "bush": 1.3, "tuft": 3.4, "fern": 1.8, "blades": 2.4}[f])
		m.set_shader_parameter("tremble", {"conifer": 0.0011, "leafy": 0.0016, "bush": 0.0022}.get(f, 0.0))
		_wind[f] = m
	return _wind[f]

static func as_shadow(s: Sprite2D) -> void:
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
	l.position = at
	to.add_child(l)
	return l

static func flame(to: Node2D, wide: float, high: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://art/noise.png")
	s.scale = Vector2(wide, high) / s.texture.get_size()
	s.offset = Vector2(0, -s.texture.get_height() * 0.5)
	var m := ShaderMaterial.new()
	m.shader = load("res://art/flame.gdshader")
	s.material = m
	to.add_child(s)
	return s
