class_name Actor extends Node2D
## A player or an animal. The host decides what they do; everybody else's screen follows smoothly.

const FULL := {"player": 100.0, "fernback": 45.0, "duskrunner": 70.0}
const STEP := {      # metres covered by one full step cycle, walking and running, as the pictures show it
	"player": [1.10, 2.44], "fernback": [0.56, 1.09], "duskrunner": [1.10, 2.56],
}
const RUNS := {"player": 70.0, "fernback": 38.0, "duskrunner": 52.0}      # faster than this looks like running
const TURNS := {"player": 9.0, "fernback": 3.2, "duskrunner": 6.0}        # how quickly they turn, radians a second
const BLEND := 0.08            # seconds in which one pose fades into the next
static var torch_tips := []

var id := 0
var kind := "player"
var title := ""
var goal := Vector2.ZERO       # where the other computer says it is
var turn := 4                  # the way it wants to face, in sixteenths: 0 right, 4 towards you, 8 left, 12 away
var facing := PI / 2.0         # the way it faces on this screen, which follows smoothly
var speed := Vector2.ZERO      # units a second; people and animals need a moment to start and stop
var pace := 0.0                # how fast it is seen to move
var gait := 0                  # 0 standing, 1 walking, 2 running
var was_goal := Vector2.INF
var from := Vector2.ZERO
var since := 0.0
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
var ghost := Sprite2D.new()     # the pose before this one, while it fades
var old_look := ShaderMaterial.new()
var pose := ""
var fade := 1.0

# only used by the host
var bag := {}
var busy := 0.0
var back := 0.0
var meat := 0
var mind := {}

func _ready() -> void:
	for m: ShaderMaterial in [look, old_look]:
		m.shader = load("res://art/figure.gdshader")
		m.set_shader_parameter("cloth", Vector3(coat.r, coat.g, coat.b))
	for s: Sprite2D in [shadow, ghost, art, held]: add_child(s)
	art.material = look
	ghost.material = old_look
	ghost.visible = false
	held.visible = false
	Art.as_shadow(shadow)
	facing = turn * TAU / 16.0
	over.draw.connect(_draw_over)
	over.z_index = 5
	add_child(over)

func face(way: Vector2) -> void:
	if way.length() > 0.05: turn = posmod(roundi(way.angle() / (TAU / 16.0)), 16)

func ahead() -> Vector2:
	return Vector2.from_angle(turn * TAU / 16.0)

## Speeds up, slows down or turns towards the speed it wants, never at once
func push(want: Vector2, grip: float, dt: float) -> Vector2:
	speed = speed.move_toward(want, grip * dt)
	return speed

func build() -> String:
	if body.fat > 17.0: return "person_heavy"
	if body.muscle > 34.0: return "person_strong"
	return "person_lean" if body.muscle < 23.5 else "person_fit"

func _process(dt: float) -> void:
	if not local: _follow(dt)
	var gone := position.distance_to(was) if was != Vector2.INF else 0.0
	was = position
	if gone > 60.0: gone = 0.0
	pace = lerpf(pace, gone / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	# walking or running is told by what is seen, so it fits on every screen; the limits differ so it cannot flicker
	if gait == 0: gait = 1 if pace > 7.0 else 0
	elif gait == 1: gait = 0 if pace < 4.0 else 2 if pace > RUNS[kind] else 1
	else: gait = 1 if pace < RUNS[kind] * 0.82 else 2
	if gait > 0: walk = fposmod(walk + gone / Art.M / STEP[kind][gait - 1], 1.0)
	swing = maxf(0.0, swing - dt * 2.1)
	flash = maxf(0.0, flash - dt * 4.0)
	facing += clampf(angle_difference(facing, turn * TAU / 16.0), -TURNS[kind] * dt, TURNS[kind] * dt)
	var dir := posmod(roundi(facing / (TAU / 16.0)), 16)
	var f := Sheet.STAND
	var now := "stand"
	if dead:
		f = Sheet.DEAD
		now = "dead"
	elif swing > 0.0:
		f = Sheet.HIT + clampi(int((1.0 - swing) * Sheet.HITS), 0, Sheet.HITS - 1)
		now = "hit"
	elif gait > 0:
		f = (Sheet.WALK if gait == 1 else Sheet.RUN) + int(walk * Sheet.GAIT) % Sheet.GAIT
		now = "walk" if gait == 1 else "run"
	now += str(dir)
	if now != pose:      # the last picture stays under the new one until that has faded in
		if pose != "" and art.texture:
			for k: String in ["texture", "centered", "region_enabled", "region_rect", "offset", "scale"]: ghost.set(k, art.get(k))
			fade = 0.0
		pose = now
	fade = minf(1.0, fade + dt / BLEND)
	ghost.visible = fade < 1.0
	look.set_shader_parameter("fade", smoothstep(0.0, 1.0, fade))
	Sheet.show(art, build() if kind == "player" else kind, dir, f)
	Sheet.show(shadow, "person_shadow" if kind == "player" else kind + "_shadow", dir, f)
	shadow.self_modulate.a = 0.62 * (1.0 - 0.75 * Thing.night)
	old_look.set_shader_parameter("flash", flash)
	look.set_shader_parameter("flash", flash)
	if kind == "player": _dress(dir, f)
	over.queue_redraw()

## Glides from one reported place to the next at an even speed
func _follow(dt: float) -> void:
	if goal != was_goal:
		was_goal = goal
		from = position
		since = 0.0
	since += dt
	position = goal if from.distance_to(goal) > 260.0 else from.lerp(goal, minf(1.0, since / 0.10))

func _dress(dir: int, f: int) -> void:
	held.visible = hold != "" and not dead
	if held.visible: Sheet.show(held, "tool_" + hold, dir, f)
	var lit := hold == "torch" and not dead
	if lit and light == null:
		if torch_tips.is_empty(): torch_tips = JSON.parse_string(FileAccess.get_file_as_string("res://art/torch_tips.json"))
		light = Art.glow(self, 1.9, Color(1.0, 0.66, 0.34), Vector2.ZERO)
		flame = Art.flame(self, 13.0, 22.0)
	if light == null: return
	light.enabled = lit
	flame.visible = lit
	if not lit: return
	var p: Array = torch_tips[dir][f]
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
