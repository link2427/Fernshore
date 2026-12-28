class_name Actor extends Node2D
## A player or an animal. The host decides what they do; everybody else's screen follows smoothly.

const FULL := {"player": 100.0, "fernback": 45.0, "duskrunner": 70.0}
const STEP := {      # metres covered by one full step cycle, walking and running
	"player": [1.10, 2.44], "fernback": [0.56, 1.09], "duskrunner": [1.10, 2.56],
}
const RUNS := {"player": [56.0, 92.0], "fernback": [26.0, 58.0], "duskrunner": [38.0, 74.0]}      # between these speeds a walk grows into a run
const SETS_OFF := {"player": 20.0, "fernback": 9.0, "duskrunner": 14.0}      # from this speed it takes full steps
const TURNS := {"player": 9.0, "fernback": 3.2, "duskrunner": 6.0}        # how quickly they turn, radians a second

var id := 0
var kind := "player"
var title := ""
var goal := Vector2.ZERO       # where the other computer says it is
var turn := PI / 2.0           # the way it wants to face: 0 right, a quarter turn is towards you
var facing := PI / 2.0         # the way it faces on this screen, which follows smoothly
var spin := 0.0                # how fast it is turning
var speed := Vector2.ZERO      # units a second; people and animals need a moment to start and stop
var pace := 0.0                # how fast it is seen to move
var go := 0.0                  # 0 standing to 1 stepping out
var run := 0.0                 # 0 walking to 1 running
var fall := 0.0                # 0 upright to 1 lying down
var age := 0.0
var size := 1.0                # young ones are smaller
var doing := 0                 # 0 nothing special, 1 eating or drinking, 2 sleeping
var dip := 0.0
var low := 0.0
var needs := PackedByteArray([0, 0, 0, 0])      # food, water, rest and stamina of an animal, for the screen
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
var coat := Color(0.50, 0.40, 0.30)
var body: Body                 # players only
var wind := 100.0              # breath left for running; each player keeps their own
var winded := false
var camp := Vector2.INF       # where they wake up after dying
var was := Vector2.INF

var figure: Figure             # only those who are seen get a body
var over := Node2D.new()
var light: PointLight2D
var flame: Sprite2D

# only used by the host
var bag := {}
var busy := 0.0
var back := 0.0
var meat := 0
var mind := {}

func _ready() -> void:
	facing = turn
	age = absf(id) * 1.37
	fall = 1.0 if dead else 0.0
	over.draw.connect(_draw_over)
	over.z_index = 5
	add_child(over)

func face(way: Vector2) -> void:
	if way.length() > 0.05: turn = way.angle()

func ahead() -> Vector2:
	return Vector2.from_angle(turn)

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
	if pace < 0.5: pace = 0.0
	age += dt
	# how much of a step and how much of a run is told by what is seen, so it fits on every screen
	go = move_toward(go, smoothstep(0.0, SETS_OFF[kind], pace), dt * 6.0)
	run = move_toward(run, smoothstep(RUNS[kind][0], RUNS[kind][1], pace), dt * 4.0)
	swing = maxf(0.0, swing - dt * 2.4)
	flash = maxf(0.0, flash - dt * 4.0)
	dip = move_toward(dip, 1.0 if doing == 1 and not dead else 0.0, dt * 1.6)
	low = move_toward(low, 1.0 if doing == 2 and not dead else 0.0, dt * 0.9)
	fall = move_toward(fall, 1.0 if dead else 0.0, dt * (1.8 if dead else 6.0))
	if not dead:      # turning starts and ends gently
		spin = lerpf(spin, clampf(angle_difference(facing, turn) * 6.0, -TURNS[kind], TURNS[kind]), 1.0 - exp(-24.0 * dt))
		facing = wrapf(facing + spin * dt, -PI, PI)
	# the ground is seen at a slant, so a step up or down the screen looks shorter than one sideways
	var slant := sin(Figure.ELEV)
	var way := Vector2.from_angle(facing)
	var step: float = lerpf(STEP[kind][0], STEP[kind][1], run) * maxf(go, 0.4) * Vector2(way.x, way.y * slant).length() * size
	walk = fposmod(walk + gone / Art.M / step, 1.0)
	if in_view(): _show(atan2(way.y / slant, way.x))
	over.queue_redraw()

func in_view() -> bool:
	var at := get_global_transform_with_canvas().origin
	return get_viewport_rect().grow(170.0 * get_viewport().get_canvas_transform().get_scale().x).has_point(at)

func _show(heading: float) -> void:
	if figure == null:
		figure = Figure.new()
		add_child(figure)
		move_child(figure, 0)
		figure.setup(kind, coat)
	figure.scale = Vector2(size, size)
	figure.resolution(get_viewport().get_canvas_transform().get_scale().x * get_viewport().get_screen_transform().get_scale().x)
	var p := Pose.of(kind, walk, go * (1.0 - fall), run, (1.0 - swing) * Pose.SWING if swing > 0.0 else 0.0, 0.0 if dead else age, dip, low)
	var lean := clampf(-spin * pace * 0.0004, -0.16, 0.16)
	figure.pose(p, heading, lean, 1.0 - pow(1.0 - fall, 2.0) if not dead else fall * fall, build() if kind == "player" else "", "" if dead else hold)
	figure.look.set_shader_parameter("flash", flash)
	figure.soft.set_shader_parameter("dark", 0.62 * (1.0 - 0.75 * Thing.night))
	if kind == "player": _torch()

## Glides from one reported place to the next at an even speed
func _follow(dt: float) -> void:
	if goal != was_goal:
		was_goal = goal
		from = position
		since = 0.0
	since += dt
	position = goal if from.distance_to(goal) > 260.0 else from.lerp(goal, minf(1.0, since / 0.10))

func _torch() -> void:
	var lit := hold == "torch" and not dead
	if lit and light == null:
		light = Art.glow(self, 1.9, Color(1.0, 0.66, 0.34), Vector2.ZERO)
		flame = Art.flame(self, 13.0, 22.0)
	if light == null: return
	light.enabled = lit
	flame.visible = lit
	if not lit: return
	flame.position = figure.tip + Vector2(0, 2)
	light.position = flame.position * Vector2(1, 0.4)
	light.energy = lerpf(0.06, 1.0, Thing.night) * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.017))
	flame.material.set_shader_parameter("night", Thing.night)

func _draw_over() -> void:
	if kind == "player" and title != "" and not local:
		over.draw_string_outline(ThemeDB.fallback_font, Vector2(-60, -44), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, 4, Color(0, 0, 0, 0.55))
		over.draw_string(ThemeDB.fallback_font, Vector2(-60, -44), title, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(1, 1, 1, 0.92))
	if kind != "player" and not dead and hp < FULL[kind] * size - 0.5:
		over.draw_rect(Rect2(-15, -44, 30, 3), Color(0, 0, 0, 0.5))
		over.draw_rect(Rect2(-15, -44, 30.0 * hp / (FULL[kind] * size), 3), Color(0.80, 0.25, 0.20))
