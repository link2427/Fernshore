class_name Actor extends Node2D
## A player or an animal. The host decides what they do; everybody else's screen follows smoothly.

static var FULL := {"player": 100.0, "fernback": 45.0, "duskrunner": 70.0}
static var PICTURE := {      # metres wide, how far down the ground point is, how much wider the shadow picture is
	"player": [2.9, 0.76, 1.7], "fernback": [3.9, 0.62, 1.6], "duskrunner": [3.7, 0.66, 1.6],
}
static var STEPS := {"player": 0.125, "fernback": 0.15, "duskrunner": 0.115}      # frames for every unit walked
const FRAMES := 13             # 0 standing, 1-8 walking, 9-11 hitting, 12 lying dead
static var torch_tips := []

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

var art := Sprite2D.new()
var held := Sprite2D.new()
var shadow := Sprite2D.new()
var over := Node2D.new()
var light: PointLight2D
var flame: Sprite2D
var look := ShaderMaterial.new()

# only used by the host
var bag := {}
var busy := 0.0
var back := 0.0
var meat := 0
var mind := {}

func _ready() -> void:
	look.shader = load("res://art/figure.gdshader")
	look.set_shader_parameter("cloth", Vector3(coat.r, coat.g, coat.b))
	for s: Sprite2D in [shadow, art, held]:
		s.hframes = FRAMES
		s.vframes = 8
		add_child(s)
	art.material = look
	held.visible = false
	Art.as_shadow(shadow)
	wear(art, "person_fit" if kind == "player" else kind)
	wear(shadow, "person_shadow" if kind == "player" else kind + "_shadow", PICTURE[kind][2])
	over.draw.connect(_draw_over)
	over.z_index = 5
	add_child(over)

func wear(s: Sprite2D, name: String, wide := 1.0) -> void:
	var t := Art.picture(name)
	if s.texture == t: return
	s.texture = t
	var cell := t.get_width() / float(FRAMES)
	s.scale = Vector2.ONE * PICTURE[kind][0] * wide * Art.M / cell
	s.offset = Vector2(0, (0.5 - PICTURE[kind][1]) * cell)

func face(way: Vector2) -> void:
	if way.length() > 0.05: turn = posmod(roundi(way.angle() / (PI / 4.0)), 8)

func ahead() -> Vector2:
	return Vector2.from_angle(turn * PI / 4.0)

func build() -> String:
	if body.fat > 17.0: return "person_heavy"
	if body.muscle > 34.0: return "person_strong"
	return "person_lean" if body.muscle < 23.5 else "person_fit"

func _process(dt: float) -> void:
	if not local:
		position = goal if position.distance_to(goal) > 260.0 else position.lerp(goal, 1.0 - exp(-14.0 * dt))
	var gone := position.distance_to(was) if was != Vector2.INF else 0.0
	was = position
	if moving and not dead: walk += clampf(gone * STEPS[kind], dt * 3.0, dt * 26.0) if gone < 60.0 else 0.0
	swing = maxf(0.0, swing - dt * 3.2)
	flash = maxf(0.0, flash - dt * 4.0)
	var f := 0
	if dead: f = 12
	elif swing > 0.0: f = 9 + clampi(int((1.0 - swing) * 3.0), 0, 2)
	elif moving: f = 1 + int(walk) % 8
	art.frame = turn * FRAMES + f
	shadow.frame = art.frame
	shadow.self_modulate.a = 0.62 * (1.0 - 0.75 * Thing.night)
	look.set_shader_parameter("flash", flash)
	if kind == "player": _dress(f)
	over.queue_redraw()

func _dress(f: int) -> void:
	wear(art, build())
	held.visible = hold != "" and not dead
	if held.visible:
		wear(held, "tool_" + hold)
		held.frame = art.frame
	var lit := hold == "torch" and not dead and not traits.has("unlit")
	if lit and light == null:
		if torch_tips.is_empty(): torch_tips = JSON.parse_string(FileAccess.get_file_as_string("res://art/torch_tips.json"))
		light = Art.glow(self, 1.9, Color(1.0, 0.66, 0.34), Vector2.ZERO)
		flame = Art.flame(self, 13.0, 22.0)
	if light == null: return
	light.enabled = lit
	flame.visible = lit
	if not lit: return
	var p: Array = torch_tips[turn][f]
	flame.position = Vector2(p[0], p[1]) * Art.M + Vector2(0, 2)
	light.position = flame.position * Vector2(1, 0.4)
	light.energy = lerpf(0.06, 1.0, Thing.night) * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.017))
	flame.material.set_shader_parameter("night", Thing.night)

func _draw_over() -> void:
	if kind == "player" and title != "" and not local:
		over.draw_string_outline(ThemeDB.fallback_font, Vector2(-60, -44), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, 4, Color(0, 0, 0, 0.55))
		over.draw_string(ThemeDB.fallback_font, Vector2(-60, -44), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(1, 1, 1, 0.92))
	if kind != "player" and not dead and hp < FULL[kind]:
		over.draw_rect(Rect2(-15, -44, 30, 3), Color(0, 0, 0, 0.5))
		over.draw_rect(Rect2(-15, -44, 30.0 * hp / FULL[kind], 3), Color(0.80, 0.25, 0.20))
