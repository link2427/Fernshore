class_name Actor extends Node2D
## A player or an animal. The host decides what they do; everybody else's screen follows smoothly.
## Both are live 3D figures (figure.gd, pose.gd, gait.gd), so they face any way and flow from one pose into the next. Clothes, hair, hats, packs
## and tools are models on the same bones; marks such as bandages are drawn on top.
##
## Traits that show (all optional): "clothes" {slot: item}, "wounds", "bandage", "splint", "scars" (a list of body parts, or {part: how bad}),
## "limp", "wet", "mud", "burnt", "pale", "cold", "faint" (0 to 1 or true), "crouch", "crawl", "swim", "climb", "sleep", "sit", "down", "aim", "dodge" (true),
## "carry" (an item), "look" (see LOOK), "beard" (0 to 3), "fly" (metres above the ground, animals)

static var FULL := {"player": 100.0, "fernback": 45.0, "duskrunner": 70.0}
static var PICTURE := {      # metres wide, how far down the ground point is, how much wider the shadow picture is; then, if not 13 and 8: frames, directions
	"player": [2.1, 0.68, 1.7, 56, 16], "fernback": [3.9, 0.62, 1.6], "duskrunner": [3.7, 0.66, 1.6],
}
const STRIDE := {"player": [1.10, 2.44], "fernback": [0.56, 1.09], "duskrunner": [1.10, 2.56]}      # metres covered by one full step cycle, walking and running; the others in gait.gd
const STEP_OF := {"sneak": 0.95, "crawl": 0.52, "haul": 0.95, "climb": 0.66}
const FREE := ["stand", "breathe", "walk", "run", "hit"]      # these are worked out in pose.gd; the others flow through the frames of person.json
const SLOWLY := {"dead": 0.55, "sleep": 0.9, "sit": 0.6, "faint": 0.6, "dodge": 0.10, "stagger": 0.12, "draw": 0.14, "swim": 0.35}      # seconds to get into a pose
const WALK := 52.0             # how fast people walk and run, units a second
const RUN := 112.0
const GRIP := 230.0            # how quickly they gather speed and stop, units a second each second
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
	"shield": "shield", "basket": "basket", "sickle": "sickle", "saw": "saw", "sling": "sling", "bola": "bola", "blowgun": "blowgun", "atlatl": "atlatl",
	"spear": "spear", "lance": "spear", "harpoon": "spear", "arrow": "spear", "torch": "torch", "lantern": "torch", "lamp": "torch", "pickaxe": "pick", "pick": "pick", "axe": "axe", "hatchet": "axe",
	"knife": "knife", "dagger": "knife", "scraper": "knife", "machete": "knife", "blade": "knife", "bow": "bow", "club": "club", "mace": "club", "hammer": "hammer", "mallet": "hammer", "maul": "hammer",
	"shovel": "shovel", "spade": "shovel", "digging": "shovel", "hoe": "hoe", "rod": "rod", "fishing": "rod", "pole": "rod", "staff": "spear", "crutch": "rod", "pot": "pot", "bucket": "pot", "waterskin": "pot", "bowl": "pot",
}
static var MATERIAL := {       # colours of what things are made of, by a word in their name
	"fur": Color(0.52, 0.38, 0.26), "wool": Color(0.92, 0.88, 0.78), "hide": Color(0.66, 0.48, 0.32), "leather": Color(0.50, 0.32, 0.20), "bone": Color(0.74, 0.68, 0.55), "tooth": Color(1.0, 0.94, 0.80),
	"grass": Color(0.72, 0.68, 0.36), "straw": Color(0.94, 0.78, 0.44), "fibre": Color(0.66, 0.66, 0.42), "bark": Color(0.46, 0.34, 0.24), "linen": Color(0.94, 0.90, 0.80), "cloth": Color(0.80, 0.72, 0.58), "feather": Color(0.46, 0.60, 0.66),
	"scale": Color(0.42, 0.50, 0.36), "plate": Color(0.60, 0.58, 0.50), "bronze": Color(0.98, 0.66, 0.32), "copper": Color(0.98, 0.52, 0.32), "iron": Color(0.60, 0.62, 0.68), "steel": Color(0.80, 0.84, 0.92), "obsidian": Color(0.20, 0.18, 0.26), "flint": Color(0.50, 0.44, 0.40),
}

var main: Node2D
var traits := {}               # what everybody can see about it, set by the host: {"limp": 0.5, "bandage": ["left_arm"], ...}
var id := 0
var kind := "player"
var title := ""
var goal := Vector2.ZERO       # where the other computer says it is
var aim := PI / 2.0            # the way it wants to face: 0 right, a quarter turn is towards you
var turn: int:                 # the same in eighths: 0 right, 2 towards you, 4 left, 6 away
	get: return posmod(roundi(aim / (PI / 4.0)), 8)
	set(v): aim = wrapf(v * PI / 4.0, -PI, PI)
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
var way16: int:
	get: return posmod(roundi(view / (TAU / 16.0)), 16)
var speed := Vector2.ZERO      # units a second; people and animals need a moment to start and stop
var spin := 0.0                # how fast it is turning
var go := 0.0                  # 0 standing to 1 stepping out
var run := 0.0                 # 0 walking to 1 running
var fall := 0.0                # 0 upright to 1 lying on its side
var low := 0.0                 # lying down to rest
var threat := 0.0
var dip := 0.0                 # head down to feed or drink
var air := 0.0                 # 1 flying
var shown := {}                # the pose on the screen, and the one it came from
var before := {}
var mixed := 1.0
var last_pose := ""
var heading := PI / 2.0        # as it lies on the ground, which is seen at a slant
var unseen := 0.0
var was_goal := Vector2.INF
var from := Vector2.ZERO
var gap := 0.08                # seconds between two reports, and since the last
var goal_age := 0.0
var pose := "stand"
var doing := ""                # a short movement such as eating, and how long it still takes
var doing_for := 0.0
var doing_all := 1.0
var pace := 0.0                # units a second, smoothed
var since := 0.0
var hurt_at := -99.0
var gait_way := Vector2.DOWN    # local travel vector, relative to where the torso aims
var rises := Vector2.ZERO
var incline := 0.0
var draw_strength := 0.0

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
var figure: Figure             # only those who are seen get a body

# only used by the host
var bag := {}
var busy := 0.0
var back := 0.0
var meat := 0
var mind := {}

func person() -> bool: return kind == "player"

func _ready() -> void:
	since = absf(id) * 1.37 if id != 0 else randf() * 9.0
	view = aim
	fall = 1.0 if dead and not person() else 0.0
	look.shader = load("res://art/figure.gdshader")
	add_child(shadow)
	add_child(art)
	if person():
		marks = Node2D.new()
		marks.draw.connect(_draw_marks)
		add_child(marks)
		held.visible = false
		held_behind.visible = false
	over.draw.connect(_draw_over)
	over.z_index = 5
	add_child(over)

func face(way: Vector2) -> void:
	if way.length() > 0.05: aim = way.angle()

func ahead() -> Vector2:
	return Vector2.from_angle(aim)

## Speeds up, slows down or turns towards the speed it wants, never at once
func push(want: Vector2, grip: float, dt: float) -> Vector2:
	speed = speed.move_toward(want, grip * dt)
	return speed

func build() -> String:
	if traits.get("body_look", {}).get("hollow", 0.0) > 0.74: return "person_lean"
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

## Walking and running speed, units a second
func paces() -> Vector2:
	if person(): return Vector2(WALK, RUN)
	var s := Species.of(kind)
	return Vector2(s.walk, s.run)

func _process(dt: float) -> void:
	if not local: _follow(dt)
	var pause: float = get_meta("impact_pause", 0.0)
	if pause > 0.0:
		set_meta("impact_pause", maxf(0.0, pause - dt))
		dt = maxf(0.0, dt - pause)
		if dt <= 0.0:
			was = position
			if figure: look.set_shader_parameter("flash", flash)
			return
	var step := position - was if was != Vector2.INF else Vector2.ZERO
	var gone := step.length()
	was = position
	since += dt
	if gone > 60.0: gone = 0.0
	pace = lerpf(pace, gone / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	if pace < 0.5: pace = 0.0
	# how much of a step and how much of a run is told by what is seen, so it fits on every screen
	var usual := paces()
	go = move_toward(go, smoothstep(0.0, usual.x * 0.42, pace), dt * 6.0)
	run = move_toward(run, smoothstep(lerpf(usual.x, usual.y, 0.22), lerpf(usual.x, usual.y, 0.70), pace), dt * 4.0)
	swing = maxf(0.0, swing - dt / maxf(0.08, get_meta("swing_duration", 1.0 / 2.6)))
	if swing <= 0.0 and has_meta("swing_style"):
		for k: String in ["swing_style", "swing_duration", "swing_aim"]: remove_meta(k)
	if flash >= 1.0:
		hurt_at = since
		if person() and doing == "": play("stagger", 0.28)
	flash = maxf(0.0, flash - dt * 4.0)
	doing_for -= dt
	if doing_for <= 0.0: doing = ""
	if person(): pose = _pose()
	else: _animal(dt)
	if not dead:      # turning starts and ends gently
		var striking := person() and (swing > 0.0 or traits.has("drawing") or traits.has("brace"))
		var quick: float = (24.0 if striking else 12.0 if local else 8.5) if person() else clampf(6.5 / sqrt(Species.of(kind).mass * 0.5), 1.8, 7.0)
		spin = lerpf(spin, clampf(angle_difference(view, aim) * (19.0 if striking else 10.0 if person() else 6.0), -quick, quick), 1.0 - exp(-32.0 * dt))
		view = wrapf(view + spin * dt, -PI, PI)
	# the ground is seen at a slant, so a step up or down the screen looks shorter than one sideways
	var slant := 1.0 if spatial() else sin(Figure.ELEV)
	var way := Vector2.from_angle(view)
	heading = atan2(way.y / slant, way.x)
	if traits.has("carried") and main:
		var bearer: Actor = main.actors.get(traits.carried)
		if bearer: heading = bearer.heading + PI * 0.5
	var long: Array = STRIDE.get(kind, [])
	var unit := 1.0
	if long.is_empty():
		long = Gait.stride(kind)
		unit = PICTURE[kind][0] / Gait.SIZE[kind][0]
	var stride: float = STEP_OF[pose] if person() and STEP_OF.has(pose) else lerpf(long[0], long[1], run) * maxf(go, 0.4)
	walk = fposmod(walk + gone / Art.M / (stride * unit * Vector2(way.x, way.y * slant).length() * scale.x), 1.0)
	if person():
		var relative := step.normalized().rotated(PI * 0.5 - heading) if gone > 0.01 else Vector2.DOWN
		gait_way = gait_way.lerp(relative, 1.0 - exp(-18.0 * dt))
		_person(dt)
	if in_view(): _show(dt)
	elif figure:
		unseen += dt
		if unseen > 12.0: _hide()
	over.queue_redraw()

func in_view() -> bool:
	if spatial(): return main.wild.in_view(self)
	if not is_visible_in_tree(): return false
	var wide: float = PICTURE[kind][0] * Art.M * 0.6 + 60.0
	return get_viewport_rect().grow(wide * get_viewport().get_canvas_transform().get_scale().x).has_point(get_global_transform_with_canvas().origin)

func spatial() -> bool:
	return main != null and "wild" in main and main.wild != null and main.wild.visible

## Glides from one reported place to the next at an even speed
func _follow(dt: float) -> void:
	goal_age += dt
	if goal != was_goal:
		if was_goal != Vector2.INF: gap = clampf(lerpf(gap, goal_age, 0.3), 0.05, 0.4)
		was_goal = goal
		from = position
		goal_age = 0.0
	position = goal if from.distance_to(goal) > 260.0 else from.lerp(goal, minf(1.0, goal_age / (gap * 1.25)))

func _animal(dt: float) -> void:
	var p: int = traits.get("pose", 0) if not moving and swing <= 0.0 and not dead else 0      # 1 resting, 2 threatening, 3 feeding
	low = move_toward(low, 1.0 if p == 1 else 0.0, dt * (0.9 if p == 1 else 1.5))
	threat = move_toward(threat, 1.0 if p == 2 else 0.0, dt * 3.0)
	dip = move_toward(dip, 1.0 if p == 3 else 0.0, dt * 1.6)
	fall = move_toward(fall, 1.0 if dead else 0.0, dt * (1.8 if dead else 6.0))
	air = move_toward(air, 1.0 if get_meta("alt", 0.0) > 8.0 else 0.0, dt * 2.2)

func _person(dt: float) -> void:
	var steady := (traits.has("drawing") or traits.has("aim")) and held_kind() == "bow"
	draw_strength = move_toward(draw_strength, 1.0 if steady else 0.0, dt / ((0.76 if hold == "bow" else 0.52) if steady else 0.065))
	var sort := "free" if pose in FREE else pose
	if sort != last_pose:
		before = shown
		mixed = 1.0 if shown.is_empty() else 0.0
		last_pose = sort
	mixed = minf(1.0, mixed + dt / SLOWLY.get(pose, 0.22))
	var p: Dictionary
	var f: Array = POSES[pose]
	match pose:
		"stand", "breathe", "walk", "run", "hit": p = Pose.full(Pose.person(walk, go, run, (1.0 - swing) * Pose.SWING if swing > 0.0 else 0.0, since, get_meta("swing_style", "")))
		"stagger", "eat": p = Pose.framed(f[0], 2, 0.5 - 0.5 * cos(since * (9.0 if pose == "eat" else 14.0)), false)
		"dodge": p = Pose.framed(f[0], 2, clampf((1.0 - doing_for / doing_all) * 2.5, 0.0, 1.0) if doing != "" else 0.5 - 0.5 * cos(since * 9.0), false)
		"swim": p = Pose.framed(f[0], 4, since * (5.0 if running else 3.6 if moving else 1.8))
		"sneak", "crawl", "haul", "climb": p = Pose.framed(f[0], 4, walk * 4.0)
		_:
			p = Pose.framed(f[0], 1, 0.0)
			if not dead:      # nobody is ever quite still
				var air_in := Vector3(0, sin(since * 1.7) * 0.006, 0)
				for i in [1, 2, 3, 5]: p.j[i] += air_in
	_footing(p, dt)
	Pose.stance(p, self, gait_way, incline)
	if traits.has("ride") and not dead: Pose.saddle(p, since, go)
	elif traits.has("carried"):
		for i in 11: p.j[i].x += 0.32
	elif pose in FREE or pose in ["haul", "carry", "sneak", "crouch"]: Pose.plant(p, rises)
	var limp := much("limp")
	if limp > 0.0 and go > 0.0 and sort == "free":
		var beat := maxf(0.0, sin(walk * TAU)) * limp * go
		for i in 7: p.j[i] += Vector3(0.05 * beat, -0.055 * beat, 0)
	shown = Pose.between(before, p, smoothstep(0.0, 1.0, mixed)) if mixed < 1.0 else p
	shown.mirror = traits.get("body_look", {}).get("left", false)
	shown.shield = traits.get("offhand") == "shield"
	shown.guard = traits.has("brace") or get_meta("swing_style", "") == "bash"
	shown.off_tool = Vector3(0.14 if shown.mirror else -0.14, 1.0, 0.05).normalized() if traits.get("offhand") == "torch" else Vector3.UP
	if held_kind() == "bow":
		shown.limb = 0.91 if hold == "longbow" else 0.67
		shown.draw = draw_strength
		shown.arrow = steady and swing <= 0.0

func _footing(p: Dictionary, dt: float) -> void:
	var goal_rise := Vector2.ZERO
	var grade := 0.0
	if spatial() and main.wild.terrain and traits.get("storey", 0) == 0 and not (traits.has("boat") or traits.has("swim")) and position.x < 199000.0:
		var floor_y: float = main.wild.terrain.y_at(position)
		for i in 2:
			var foot: Vector3 = p.j[8 + i * 2]
			var spot := position + Vector2(foot.x, foot.z).rotated(heading - PI * 0.5) * Art.M
			goal_rise[i] = clampf(main.wild.terrain.y_at(spot) - floor_y, -0.21, 0.24)
		grade = clampf((main.wild.terrain.y_at(position + ahead() * 13.0) - floor_y) * 2.0, -0.42, 0.57)
	incline = lerpf(incline, grade, 1.0 - exp(-11.0 * dt))
	rises = rises.lerp(goal_rise, 1.0 - exp(-26.0 * dt))

func _show(dt: float) -> void:
	unseen = 0.0
	if figure == null:
		figure = Figure.new()
		add_child(figure)
		figure.setup(kind, look, art, shadow)
		layers.clear()
	if not spatial():
		var across := get_global_transform_with_canvas().get_scale().x * get_viewport().get_screen_transform().get_scale().x
		figure.resolution(across)
	look.set_shader_parameter("flash", flash)
	figure.soft.set_shader_parameter("dark", 0.62 * (1.0 - 0.75 * Thing.night))
	if person():
		_dress()
		figure.pose(shown, heading, clampf(-spin * pace * 0.0004, -0.16, 0.16), 0.0)
		marks.queue_redraw()
		return
	figure.skin(kind)
	var up: float = traits.get("fly", 0.0) * Art.M
	if up > 0.0: art.position.y = -up * TILT
	var hit := (1.0 - swing) * Pose.SWING if swing > 0.0 else 0.0
	var p := Pose.of(kind, walk, go * (1.0 - fall), run, hit, since, dip, low, threat) if kind != "skyrake" else Gait.flyer(fposmod(since * lerpf(1.0, 1.5, run), 1.0), air, hit, since, dip, low, threat)
	if dead: p = Pose.of(kind, walk, 0.0, 0.0, 0.0, 0.0) if kind != "skyrake" else Gait.flyer(0.0, 0.0, 0.0, 0.0, 0.0, 0.6 * fall, 0.0)
	figure.pose(p, heading, clampf(-spin * pace * 0.0004, -0.16, 0.16), 1.0 - pow(1.0 - fall, 2.0) if not dead else fall * fall)

func _hide() -> void:
	art.texture = null
	shadow.texture = null
	figure.queue_free()
	figure = null
	layers.clear()

func _pose() -> String:
	if dead: return "dead"
	if traits.has("carried"): return "sleep"
	if much("sleep") > 0.0: return "sleep"
	if much("faint") > 0.5: return "faint"
	if much("down") > 0.0: return "crawl" if moving else "faint"
	if doing != "" and swing <= 0.0 and POSES.has(doing) and (doing != "stagger" or not moving): return doing
	if much("dodge") > 0.0: return "dodge"
	if much("swim") > 0.0: return "swim"
	if much("climb") > 0.0: return "climb"
	var bow := held_kind() == "bow"
	if swing > 0.0: return "draw" if bow else "hit"
	if much("aim") > 0.0 or traits.has("drawing"): return "draw" if bow else "aim"
	if traits.has("boat"): return "sit"
	if much("carry") > 0.0: return "haul" if moving else "carry"
	if much("crawl") > 0.0: return "crawl"
	if much("crouch") > 0.0: return "sneak" if moving else "crouch"
	if moving: return "run" if running and local or not local and run > 0.5 else "walk"
	if much("sit") > 0.0: return "sit"
	return "breathe" if sin(since * 2.1) > 0.0 else "stand"

# ------------------------------------------------------------ where things are on the screen
static func seen(v: Vector3) -> Vector2: return Vector2(v.x, v.z * sin(TILT) - v.y * cos(TILT)) * Art.M
static func turned(v: Vector3, a: float) -> Vector3: return Vector3(cos(a) * v.x - sin(a) * v.z, v.y, sin(a) * v.x + cos(a) * v.z)

## Every joint as it is now, already turned: [places in metres, tool direction, how far the chest leans, how far the head does]
func joints() -> Array:
	if shown.is_empty():
		pose = _pose()
		_person(1.0)
	var way := Basis(Vector3.UP, PI / 2.0 - heading)
	var list := PackedVector3Array()
	for v: Vector3 in shown.j: list.append(way * v)
	return [list, way * (shown.tool as Vector3), shown.back, shown.nod]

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

func _dress() -> void:
	var shape := build()
	figure.skin(shape)
	var l := looks()
	var status: Dictionary = traits.get("body_look", {})
	var cloth: Color = LOOK.cloth[posmod(int(l.cloth), 8)] if l.has("cloth") else coat
	var tone: Color = LOOK.tone[posmod(int(l.get("tone", 0)), 6)]
	var skin: Color = LOOK.skin[posmod(int(l.get("skin", 0)), 6)]
	skin *= Color.WHITE.lerp(Color(0.80, 0.72, 0.62), clampf(status.get("tan", 0.0), 0.0, 1.0))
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
	var growth: int = status.get("hair", 0)
	if growth > 1 and style == "": style = "hair_curls"
	if growth >= 3 and style in ["hair_tail", "hair_curls"]: style = "hair_long"
	var grown: int = status.get("beard", traits.get("beard", 0))
	if style != "" and (not on.has("hat") or on.hat[0] in ["hat_band", "hat_straw"]): on.hair = [style, tone]
	if l.get("beard", false) and grown > 1: on.beard = ["beard_long" if grown > 2 else "beard_short", tone]
	for k: String in ["coat", "armour", "pack", "beard", "hair", "hat"]:
		if on.has(k):
			figure.wear(k, on[k][0], on[k][1])
			if k in ["coat", "armour"]: figure.on[k][2].set_shader_parameter("puff", Figure.PUFF.get(shape, 0.0))
			layers[k] = figure.on[k][0]
		else: figure.wear(k, "")
	var paint := figure.paint
	paint.set_shader_parameter("cloth", Vector3(cloth.r, cloth.g, cloth.b))
	paint.set_shader_parameter("flesh", Vector3(skin.r, skin.g, skin.b))
	paint.set_shader_parameter("hair", Vector3(tone.r, tone.g, tone.b))
	paint.set_shader_parameter("leather", Vector3(leather.r, leather.g, leather.b))
	paint.set_shader_parameter("legs", legs)
	paint.set_shader_parameter("no_hair", on.has("hair") or on.has("hat") and on.hat[0] != "hat_band")
	paint.set_shader_parameter("no_pelt", on.has("coat") or on.has("armour"))
	var dirt := maxf(much("mud"), maxf(status.get("mud", 0.0), status.get("grime", 0.0) * 0.68))
	for k: String in ["wet", "mud", "burnt", "pale", "cold"]: paint.set_shader_parameter(k, dirt if k == "mud" else much(k))
	for k: String in figure.on: for t: String in ["wet", "mud"]: figure.on[k][2].set_shader_parameter(t, dirt if t == "mud" else much(t))
	shadow.visible = pose != "swim"
	_take_in_hand()
	if spatial(): _injuries(status)

func _injuries(status: Dictionary) -> void:
	var wounds := parts_of(traits.get("wounds"))
	var scars := parts_of(status.get("scars", traits.get("scars")))
	var ties := parts_of(traits.get("bandage"))
	var splints := parts_of(traits.get("splint"))
	for part: String in ["head", "chest", "belly", "left_arm", "right_arm", "left_leg", "right_leg"]:
		var cover := "splint" if splints.has(part) else "bandage" if ties.has(part) else "wound" if wounds.has(part) else "scar" if scars.has(part) else ""
		var shape := "arm" if part.ends_with("arm") else "leg" if part.ends_with("leg") else part
		figure.wear("mark_" + part, "held_" + cover + "_" + shape if cover != "" else "")

func _hands_free() -> bool:
	return not dead and not pose in ["sleep", "carry", "haul", "climb", "swim", "eat", "crawl", "faint"] and not (traits.has("grip") or traits.has("drag") or traits.has("pull") or doing == "vault")

func torch_tip() -> Vector3:
	if not person() or not _hands_free() or traits.has("unlit") or shown.is_empty(): return Vector3.INF
	var off: bool = traits.get("offhand", "") == "torch"
	if not off and held_kind() != "torch": return Vector3.INF
	var joint := 4 if off != bool(shown.get("mirror", false)) else 6
	var d: Vector3 = shown.get("off_tool", Vector3.UP) if off else shown.tool
	var tip: Vector3 = shown.j[joint] + d * 0.45
	return Basis(Vector3.UP, PI / 2.0 - heading) * tip

func _take_in_hand() -> void:
	var there := hold != "" and _hands_free()
	held.visible = there
	var model := "longbow" if hold == "longbow" else held_kind()
	figure.wear("held", "held_" + model if there else "", material(traits.get("edge", hold), Color(0.62, 0.62, 0.62)) if there else Color.WHITE)
	var bow := there and held_kind() == "bow" and shown.has("limb")
	for k: String in ["upper", "lower"]: figure.wear(k, "held_bowline" if bow else "")
	figure.wear("arrow", "held_arrow" if bow and shown.get("arrow", false) else "")
	var left: String = traits.get("offhand", "")
	figure.wear("left", "held_" + left if _hands_free() and left != "" else "")
	var cargo: Variant = traits.get("carry")
	var parcel := ""
	if pose in ["carry", "haul"] and cargo is String and cargo != "":
		if cargo in ["stick", "wood", "hardwood", "driftwood", "bamboo"]: parcel = "wood"
		elif cargo in ["stone", "flint", "iron_ore", "copper_ore", "coal", "clay"]: parcel = "stone"
		elif cargo in ["shield", "basket", "torch", "axe", "spear", "bow", "club", "hammer", "knife", "saw"]: parcel = cargo
		else: parcel = "bundle"
	figure.wear("parcel", "held_" + parcel if parcel != "" else "", material(str(cargo), Color(0.64, 0.57, 0.42)))
	if spatial(): return
	var tip := torch_tip()
	var lit := tip != Vector3.INF
	if lit and light == null:
		light = Art.glow(self, 1.9, Color(1.0, 0.66, 0.34), Vector2.ZERO)
		flame = Art.flame(self, 13.0, 22.0)
	if light == null: return
	light.enabled = lit
	flame.visible = lit
	if not lit: return
	flame.position = seen(tip) + Vector2(0, 2)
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
	var a := heading - PI / 2.0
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
