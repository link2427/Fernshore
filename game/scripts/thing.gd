class_name Thing extends Node2D
## A tree, bush, tuft, rock or campfire on the ground.

static var night := 0.0        # lights only show when it is dark

var kind := ""
var left := 1
var look := 0
var climate := 0.0             # below 0 is warm and dry, above 0 is cold
var fuel := 0.0
var flick := 0.0
var sown := false              # came up later, so it is small until it is full-grown
var dry := 0.0                 # 1 is withering
var art := Sprite2D.new()
var shadow := Sprite2D.new()
var light: PointLight2D
var fire: Sprite2D

func setup(k: String, p: Vector2, n: int, id: int, c := 0.0) -> void:
	climate = c
	kind = k
	position = p
	left = n
	look = absi(id * 7919 + id / 7)
	add_child(shadow)
	add_child(art)
	if k == "campfire":
		fire = Art.flame(self, 34.0, 52.0)
		fire.position = Vector2(0, 5)
		light = Art.glow(self, 2.5, Color(1.0, 0.62, 0.30), Vector2(0, -6))
	change(n)

func _ready() -> void:
	set_process(kind == "campfire")

func change(n: int) -> void:
	left = n
	var name := kind
	match kind:
		"tree":
			var sort := "leafy" if look % 100 < clampf(48.0 - climate * 260.0, 0.0, 92.0) else "conifer"
			if climate > 0.36: sort = "conifer_snow"
			if left <= 0: sort = sort.trim_suffix("_snow")
			name = sort + (str(look % 3) if left > 0 else "_stem" if sort == "leafy" and look % 3 != 1 else "_bare")
		"bush": name = "bush%d_%d" % [look % 2, clampi(left, 0, 3)]
		"tuft": name = "tuft%d" % (look % 3) if left > 0 else "tuft_cut"
		"rock": name = "rock%d" % (look % 4)
	Art.dress(art, name)
	Art.dress(shadow, name, true)
	tint()
	var size := 1.0
	if kind == "tree": size = 0.82 + (look % 37) / 100.0
	elif kind == "rock": size = (0.62 + 0.095 * left) * (0.9 + (look % 23) / 100.0)
	elif kind != "campfire": size = 0.9 + (look % 29) / 100.0
	if sown: size *= 0.42 + 0.58 * left / Items.THINGS[kind].left
	art.scale *= size
	shadow.scale *= size

func tint() -> void:
	if kind == "campfire" or kind == "rock": return
	art.modulate = Color.WHITE.lerp(Color(1.30, 1.06, 0.72), smoothstep(-0.12, -0.42, climate)) * Color.WHITE.lerp(Color(1.25, 0.92, 0.55), dry * (0.4 if kind == "tree" else 0.85))

func _process(dt: float) -> void:
	flick += dt
	var big := clampf(fuel / 120.0, 0.0, 1.0)
	light.enabled = fuel > 0.0
	light.energy = lerpf(0.10, 1.35, night) * (0.6 + 0.4 * big) * (1.0 + 0.07 * sin(flick * 13.0) + 0.05 * sin(flick * 23.0))
	fire.visible = fuel > 0.0
	var m: ShaderMaterial = fire.material
	m.set_shader_parameter("strength", 0.35 + 0.65 * big)
	m.set_shader_parameter("night", night)
