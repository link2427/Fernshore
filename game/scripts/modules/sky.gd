class_name Weather extends Module
## Seasons, weather, tides, great events, fires, and what the land remembers.
## The weather is worked out from the island's number and the time, so every computer sees the same without a word.
## Ask at a place with weather_at(p); rain, snow, fog and the rest below are what it is like where this player stands.
## Events: the host decides. main.tell_all("sky_event", [name, info]) reaches every module when one starts, and with "" when it ends.
##   names: "fire", "flood", "eruption", "meteors", "eclipse", "plague", "migration".  info: {"at", "until" (in days, see now()), "where"}

enum { SPRING, SUMMER, AUTUMN, WINTER }
var season := SPRING
var year_part := 0.0           # 0 to 1 through the year
var rain := 0.0                # 0 to 1
var snow := 0.0
var fog := 0.0
var storm := 0.0
var dust := 0.0
var heat := 0.0
var ash := 0.0
var wind := Vector2(0.3, 0.1)  # length 0 to 1
var year := 24.0               # days
var event := ""                # what is going on now, "" for nothing
var info := {}
var looked := Vector2.INF       # where this player was at the last look
var forced := {}               # {"rain": 1.0, ...}: what somebody wants the weather to be, for tests and rules. See force()
var memory := Memory.new()
var reserve := 0.85            # water in the ground, pools and rivers: 0 dried up to 1 full. Rain fills it, sun and warmth empty it
var told_reserve := 0.85
var basin_wait := 0.0

const BEGAN := 0.10            # the first morning is in the middle of spring
const LENGTH := {"fire": 0.8, "flood": 0.5, "eruption": 0.45, "meteors": 0.3, "eclipse": 0.07, "plague": 2.0, "migration": 0.6}
const CHANCE := {"fire": [0.02, 0.06, 0.03, 0.0], "flood": [0.09, 0.02, 0.05, 0.0], "eruption": [0.015, 0.015, 0.015, 0.015], "meteors": [0.02, 0.04, 0.03, 0.03],
	"eclipse": [0.015, 0.015, 0.015, 0.015], "plague": [0.0, 0.02, 0.02, 0.01], "migration": [0.07, 0.0, 0.10, 0.0]}      # every quarter of a day
const BURNS := {"forest": 0.34, "redwood": 0.16, "plains": 0.26, "badlands": 0.05, "bamboo": 0.26, "alpine": 0.10, "tar": 0.40, "swamp": 0.03, "snow": 0.06}
const CELL := 72.0             # size of a burning place
const MOST_FIRES := 150

var fronts := FastNoiseLite.new()
var gusts := FastNoiseLite.new()
var look := 0.0
var here := {}
var seen_chill := 0.0
var seen_bare := false
var last_quarter := -1
var last_day := 0
var rng := RandomNumberGenerator.new()
var layer := CanvasLayer.new()
var air := ColorRect.new()
var shimmer := ColorRect.new()
var flash := 0.0
var fire_since := 0.0          # when the oldest fire that still burns began (host)
var bolts := []                # [where, seconds left, shape]
var bolt_wait := 6.0
var meteor_wait := 4.0
var burning := {}              # place -> seconds left
var flames := {}               # place -> node
var steps := {}                # host: where feet have been since the last message
var step_wait := 0.0
var trod := {}
var over := Node2D.new()       # bolts and falling stars

func _init() -> void: World3Kinds.add_all()

func _ready() -> void:
	rng.randomize()
	layer.layer = 1
	layer.visible = false
	add_child(layer)
	for r: ColorRect in [shimmer, air]:
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.material = ShaderMaterial.new()
		layer.add_child(r)
	air.material.shader = load("res://art/air.gdshader")
	air.material.set_shader_parameter("noise", load("res://art/noise.png"))
	shimmer.material.shader = load("res://art/heat.gdshader")
	shimmer.material.set_shader_parameter("noise", load("res://art/noise.png"))
	over.z_index = 40
	over.draw.connect(_draw_over)
	over.material = CanvasItemMaterial.new()
	over.material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	main.add_child.call_deferred(over)
	Objects.KINDS["meteorite"] = {"node": _meteorite, "solid": 15.0, "say": func(_a: Actor, _o: Dictionary) -> String: return "Break off iron", "use": _mine}

func begin() -> void:
	fronts.seed = main.world_seed + 5001
	fronts.frequency = 1.0 / 90000.0
	fronts.fractal_octaves = 3
	gusts.seed = main.world_seed + 5002
	gusts.frequency = 0.9
	Thing.burnt = func(p: Vector2) -> float: return memory.at(p, Memory.BURN)
	main.hud.layer = maxi(main.hud.layer, 3)
	layer.visible = true
	last_day = main.days
	look = 0.0
	_season()
	seen_chill = Thing.chill
	seen_bare = Thing.bare
	_look_around(1.0)
	main.scenery.restyle()
	memory.show_fresh(main.scenery)

func clear() -> void:
	layer.visible = false
	for n: Node in flames.values(): n.queue_free()
	flames.clear()
	burning.clear()
	bolts.clear()
	forced.clear()
	steps.clear()
	trod.clear()
	event = ""
	info = {}
	last_quarter = -1
	reserve = 0.85
	told_reserve = 0.85
	memory = Memory.new()
	Thing.burnt = Callable()

# ------------------------------------------------------------ the year
## Days since the island began, with parts of days
func now() -> float: return main.days - 1.0 + main.clock

func warmth() -> float: return sin((year_part - 0.125) * TAU)      # -1 in the middle of winter, 1 in the middle of summer

func _season() -> void:
	year_part = fposmod(now() / year + BEGAN, 1.0)
	season = int(year_part * 4.0)
	var w := warmth()
	Thing.chill = maxf(0.0, -w) * 0.34 - maxf(0.0, w) * 0.07
	Thing.bare = season == WINTER or year_part > 0.71 or year_part < 0.03
	var i: Island = main.island
	if i is World3:
		i.chill = Thing.chill
		i.tide = 0.011 * sin(now() * TAU * 2.0)
		i.flood = _power("flood")
		i.low = sinks() * 1.2
		i.lava_rise = 0.42 * _power("eruption")

func _hill(at: float, wide: float) -> float:      # how much of one season it is
	var d := absf(fposmod(year_part - at + 0.5, 1.0) - 0.5)
	return smoothstep(wide, wide * 0.35, d)

## 0 to 1: how strong the event is right now; it grows and fades
func _power(name: String) -> float:
	if event != name: return 0.0
	var t := now()
	var long: float = maxf(0.001, info.until - info.at)
	return clampf(minf((t - info.at) / (long * 0.18), (info.until - t) / (long * 0.25)), 0.0, 1.0)

## How far pools and rivers have sunk: 0 as usual to 1 empty
func sinks() -> float: return clampf((0.60 - reserve) / 0.60, 0.0, 1.0) * (1.0 - _power("flood"))
## How yellow the land looks
func parched() -> float: return smoothstep(0.62, 0.12, reserve)

## The rain that falls for miles around keeps the rivers running. `t` in seconds
func _basin(t: float) -> void:
	var rain_in := 0.0
	var lost := 0.0
	var n := 0
	for a: Actor in main.players():
		if World3.in_cave(a.position): continue
		for k in 5:
			var p := a.position + (Vector2.from_angle(k * TAU / 4.0) * 9000.0 if k < 4 else Vector2.ZERO)
			var w := weather_at(p)
			rain_in += w.rain + 0.35 * w.snow
			lost += 0.06 + 0.24 * clampf((temperature_in(p, w) - 6.0) / 24.0, 0.0, 1.3) * (1.0 - 0.7 * w.cloud) * (1.0 - 0.6 * main.dark())
			n += 1
	if n == 0: return
	reserve = clampf(reserve + (rain_in * 1.15 - lost) / n * t / main.DAY, 0.0, 1.0)
	if event == "flood": reserve = maxf(reserve, _power("flood"))
	if absf(reserve - told_reserve) > 0.008:
		told_reserve = reserve
		main.tell_all("sky_reserve", reserve)

# ------------------------------------------------------------ the weather
## {"rain", "snow", "fog", "storm", "dust", "heat", "ash", "cloud": 0 to 1, "wind": Vector2}
func weather_at(p: Vector2) -> Dictionary:
	var out := {"rain": 0.0, "snow": 0.0, "fog": 0.0, "storm": 0.0, "dust": 0.0, "heat": 0.0, "ash": 0.0, "cloud": 0.0, "wind": Vector2.ZERO}
	if World3.in_cave(p): return out
	var t := now()
	var rough: float = main.mod.rules.set_to.get("weather", 1.0)
	var c: float = main.island.climate(p)
	var f: float = fronts.get_noise_3d(p.x - t * 62000.0, p.y + t * 9000.0, t * 26000.0) + [0.06, -0.07, 0.05, 0.03][season]
	var damp: float = main.island.damp(p) if main.island is World3 else 0.0
	f += damp * 0.12 + minf(0.0, c + 0.25) * 0.5
	if event == "flood": f += _power("flood") * 0.5
	out.cloud = smoothstep(-0.08, 0.20, f)
	var fall := smoothstep(0.12, 0.34, f)
	out.storm = smoothstep(0.27, 0.46, f) * rough
	var cold := smoothstep(2.5, -1.0, _air(p, fall))
	out.rain = fall * (1.0 - cold)
	out.snow = fall * cold
	var turn := gusts.get_noise_2d(t * 1.7, 9.0) * 4.0
	out.wind = Vector2.from_angle(turn) * clampf(0.22 + 0.4 * absf(gusts.get_noise_2d(t * 5.0, 30.0)) + out.storm * 0.55, 0.0, 1.0)
	var morning := smoothstep(0.10, 0.02, absf(main.clock - 0.27))
	out.fog = clampf((smoothstep(0.02, 0.30, gusts.get_noise_2d(floorf(t) * 3.3, 60.0) + damp * 0.6) * morning * 0.9 + smoothstep(0.12, 0.4, damp) * 0.25) * (1.0 - fall), 0.0, 1.0)
	if c < -0.18: out.dust = smoothstep(0.42, 0.62, out.wind.length() + gusts.get_noise_2d(t * 2.0, 80.0) * 0.6) * (1.0 - fall) * smoothstep(-0.18, -0.30, c) * rough
	out.heat = smoothstep(31.0, 38.0, _air(p, fall)) * (1.0 - fall)
	out.ash = _power("eruption") * (1.0 if p.distance_to(info.get("where", p)) < 60000.0 else 0.35)
	for k: String in forced: out[k] = forced[k]
	return out

## Host: makes the weather what is asked for, for everybody, until force({}) is called
func force(what: Dictionary) -> void: main.tell_all("sky_force", what)

func _air(p: Vector2, wet: float) -> float:
	var i: Island = main.island
	if World3.in_cave(p): return Island.cave.temperature(p) if Island.cave.has_method("temperature") else 12.0 - Island.cave.climate(p) * 14.0
	var t: float = 19.0 - i.climate(p) * 27.0 + warmth() * 9.0 - main.dark() * 7.0 - wet * 3.0
	if i is World3: t -= i.level(p) * i.lapse()
	return t

## Air temperature in degrees Celsius
func temperature(p: Vector2) -> float:
	return temperature_in(p, here if p.distance_squared_to(looked) < 160.0 * 160.0 else weather_at(p))

## Use the same front for air, precipitation and wind on a remote survivor.
func temperature_in(p: Vector2, conditions: Dictionary) -> float:
	var t := _air(p, conditions.get("rain", 0.0) + conditions.get("snow", 0.0))
	match main.island.biome(p):
		"volcano": t += 12.0
		"lava": t += 40.0
		"hot_springs": t += 9.0
	for c: Vector2i in burning:
		if ((Vector2(c) + Vector2(0.5, 0.5)) * CELL).distance_squared_to(p) < 40000.0: return t + 25.0
	return t + conditions.get("heat", 0.0) * 4.0 - _power("eclipse") * 6.0

func _look_around(dt: float) -> void:
	here = weather_at(main.me.position)
	var k := 1.0 - exp(-0.7 * dt) if dt < 0.9 else 1.0
	if main.me.position.distance_to(looked) > 3000.0: k = 1.0      # somewhere else at once, a cave perhaps: no rain comes along
	looked = main.me.position
	for w: String in ["rain", "snow", "fog", "storm", "dust", "heat", "ash"]: set(w, lerpf(get(w), here[w], k))
	wind = wind.lerp(here.wind, k)

func speed(a: Actor) -> float:
	var p := a.position
	var n := 1.0
	if main.island is World3 and main.island.biome(p) == "tar" and main.island.bog(p) > 0.0: n *= 0.35
	var path := memory.at(p, Memory.TROD)
	if path > 0.35: n *= 1.06
	elif Thing.cover(main.island.climate(p)) == 3: n *= 0.82      # deep snow, where nobody has walked
	var local_storm: float = storm if a == main.me and p == looked else weather_at(p).storm
	return n * (1.0 - 0.15 * local_storm)

# ------------------------------------------------------------ every frame
func step(dt: float) -> void:
	_season()
	_look_around(dt)
	if main.days != last_day:
		for i in clampi(main.days - last_day, 0, 40): memory.fade()
		last_day = main.days
	if absf(Thing.chill - seen_chill) > 0.02 or Thing.bare != seen_bare:
		seen_chill = Thing.chill
		seen_bare = Thing.bare
		main.scenery.restyle()
	look -= dt
	if look <= 0.0:
		look = 0.35
		memory.show_fresh(main.scenery)
		_show_flames()
	var gloom := maxf(maxf(here.cloud * 0.16, storm * 0.42), maxf(ash * 0.5, _power("eclipse") * 0.86))
	if burning.size() > 20: gloom = maxf(gloom, 0.12)
	var light: Color = main.tint.color * Color.WHITE.lerp(Color(0.62, 0.66, 0.74) if ash < 0.2 else Color(0.62, 0.50, 0.44), gloom)
	if event == "eclipse": light *= Color.WHITE.lerp(Color(0.30, 0.26, 0.40), _power("eclipse"))
	flash = maxf(0.0, flash - dt * 3.2)
	light = light.lerp(Color(0.95, 0.97, 1.0), clampf(flash, 0.0, 1.0) * 0.75)
	light.a = 1.0
	main.tint.color = light
	_shaders(light, dt)
	for b: Array in bolts: b[1] -= dt
	bolts = bolts.filter(func(b: Array) -> bool: return b[1] > 0.0)
	over.queue_redraw()
	if storm > 0.45:
		bolt_wait -= dt
		if bolt_wait <= 0.0:      # lightning somewhere behind the clouds
			bolt_wait = rng.randf_range(4.0, 14.0)
			flash = rng.randf_range(0.4, 0.8)
			var bearing := (-wind).angle() + rng.randf_range(-1.5, 1.5)
			var distance := remap(flash, 0.4, 0.8, 2400.0, 950.0)
			var cloud: Vector2 = main.me.position + Vector2.from_angle(bearing) * distance
			main.mod.sound.play("thunder", cloud, 0.6 + flash * 0.5)

func _shaders(light: Color, dt: float) -> void:
	var g: ShaderMaterial = main.scenery.fine
	var low := sin(PI * clampf((main.clock - 0.20) / 0.60, 0.0, 1.0))
	var all := {"night": main.dark(), "chill": Thing.chill, "spring": _hill(0.13, 0.20), "summer": _hill(0.375, 0.20), "autumn": _hill(0.63, 0.19), "rain": rain, "wind": wind,
		"lamp": Vector3(light.r, light.g, light.b), "slant": lerpf(2.6, 1.0, smoothstep(0.0, 0.75, low))}
	if main.island is World3: all.merge({"tide": main.island.tide, "flood": main.island.flood, "lava_rise": main.island.lava_rise})
	fallen = move_toward(fallen, maxf(snow, ash), dt * (0.02 if maxf(snow, ash) > fallen else 0.012))
	all["dusting"] = fallen
	all["fallen"] = Vector3(0.80, 0.86, 0.94) if ash < 0.05 else Vector3(0.30, 0.29, 0.29)
	for k: String in all: g.set_shader_parameter(k, all[k])
	for k: String in ["chill", "rain"]: main.scenery.look.set_shader_parameter(k, all[k])
	for m: ShaderMaterial in Thing.looks.values():
		m.set_shader_parameter("wind", wind)
		m.set_shader_parameter("rainfall", rain)
		m.set_shader_parameter("autumn", all.autumn)
		m.set_shader_parameter("spring", all.spring)
		m.set_shader_parameter("viewer", main.me.position)
	var a: ShaderMaterial = air.material
	var size: Vector2 = main.get_viewport_rect().size / minf(main.camera.zoom.x, 3.0)
	for k: String in ["rain", "snow", "fog", "dust", "ash", "wind", "storm"]: a.set_shader_parameter(k, get(k))
	a.set_shader_parameter("cloud", here.cloud * (1.0 - main.dark()))
	a.set_shader_parameter("smoke", clampf(burning.size() / 60.0, 0.0, 1.0) if event == "fire" and main.me.position.distance_to(info.where) < 3000.0 else 0.0)
	a.set_shader_parameter("flash", flash)
	a.set_shader_parameter("lamp", Vector3(light.r, light.g, light.b))
	# Weather slides past as you walk, whichever way you look, and stays put while the view turns
	var here_now: Vector2 = main.camera.get_screen_center_position()
	if main.view.plain() or here_now.distance_squared_to(seen_from) > 4e6: middle_of_view = here_now
	else: middle_of_view += main.view.to_screen(here_now - seen_from)
	seen_from = here_now
	a.set_shader_parameter("corner", middle_of_view - size * 0.5)
	a.set_shader_parameter("size", size)
	a.set_shader_parameter("frost", clampf(-temperature(main.me.position) / 22.0, 0.0, 1.0) * maxf(snow, 0.35) if look > 0.3 else a.get_shader_parameter("frost"))
	air.visible = rain + snow + fog + dust + ash + flash + here.cloud > 0.01
	shimmer.visible = heat > 0.03
	shimmer.material.set_shader_parameter("much", heat)
var fallen := 0.0
var seen_from := Vector2.ZERO
var middle_of_view := Vector2.ZERO

# ------------------------------------------------------------ host: events
func start_event(name: String, where := Vector2.INF) -> void:
	if where == Vector2.INF: where = _far_spot(name)
	if where == Vector2.INF: return
	main.tell_all("sky_event", [name, {"at": now(), "until": now() + LENGTH[name], "where": where}])
	if name == "fire":
		if season != SUMMER or rng.randf() < 0.75: _dry_storm(where)
		else: ignite(where)      # rotting leaves can smoulder until they catch in the heat

## Thunder without rain: the drops dry up on the way down, the lightning does not
func _dry_storm(where: Vector2) -> void:
	_bolt(where, 1.0)
	for i in rng.randi_range(1, 3):
		var p := where + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(250.0, 900.0)
		get_tree().create_timer(rng.randf_range(2.0, 12.0)).timeout.connect(_bolt.bind(p, 0.25))

func _bolt(p: Vector2, catches: float) -> void:
	if not main.playing or not main.hosting: return
	for id: int in main.island.near(p, 160.0):      # it looks for the tallest thing around
		if main.island.things[id].kind == "tree":
			p = main.island.things[id].pos
			break
	main.tell_all("sky_bolt", p)
	for b: Actor in main.players():
		if not b.dead and b.position.distance_to(p) < 50.0: main.harm(b, 45.0, true, {"kind": "burn"})
	if rng.randf() < catches: ignite(p)

## How readily things burn: 0 in wet land to 1 at the end of a drought
func tinder() -> float: return parched() * (1.0 - clampf(rain * 1.4 + snow, 0.0, 1.0))

func end_event() -> void: main.tell_all("sky_event", ["", {}])

func _far_spot(name: String) -> Vector2:
	var a: Actor = main.players().pick_random()
	if name == "eruption" and main.island is World3:
		var best := Vector2.INF
		for m: Dictionary in main.island.volcanoes(a.position):
			if m.kind == "volcano" and (best == Vector2.INF or m.pos.distance_to(a.position) < best.distance_to(a.position)): best = m.pos
		return best
	for i in 60:
		var p: Vector2 = a.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(500.0, 1500.0)
		if name != "fire" or BURNS.get(main.island.biome(p), 0.0) > 0.2: return p
	return Vector2.INF

func host_tick() -> void:
	if event != "" and (now() > info.until or event == "fire" and burning.is_empty() and now() > info.at + 0.02): end_event()
	var quarter := int(now() * 4.0)
	if last_quarter < 0: last_quarter = quarter
	if quarter != last_quarter:
		last_quarter = quarter
		if event == "" and main.days > 2: _roll()
	_spread()
	for a: Actor in main.players():
		if a.dead: continue
		_feet(a)
		if main.island.burns(a.position): _scald(a, 14.0)
		elif near_fire(a.position, 52.0): _scald(a, 5.0)
	if storm > 0.4 or here.get("storm", 0.0) > 0.4:
		if rng.randf() < 0.035 * storm: _strike()
	if event == "eruption" and rng.randf() < 0.004 * tinder(): ignite(info.where + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(600.0, 2500.0))      # glowing stones
	if event == "meteors" and main.dark() > 0.3:
		meteor_wait -= 0.5
		if meteor_wait <= 0.0:
			meteor_wait = rng.randf_range(9.0, 22.0)
			var a: Actor = main.players().pick_random()
			var p: Vector2 = main.island.land_near(rng, a.position, 260.0, 900.0)
			if p != Vector2.INF and main.island.walkable(p):
				main.tell_all("sky_meteor", p)
				get_tree().create_timer(1.3).timeout.connect(_landed.bind(p))

func _roll() -> void:
	for k: String in CHANCE:
		if rng.randf() > CHANCE[k][season] * main.mod.rules.set_to.get("weather", 1.0): continue
		if k == "meteors" and main.dark() < 0.2 or k == "eclipse" and main.dark() > 0.0: continue
		if k == "fire" and (here.get("rain", 0.0) > 0.1 or rng.randf() > tinder() * 1.2 - 0.2): continue      # only parched land catches
		start_event(k)
		return

func _scald(a: Actor, n: float) -> void:
	if rng.randf() < 0.25: main.mod.medical.wound(a, "burn", ["left_leg", "right_leg"].pick_random(), 0.4, 0.0)
	main.harm(a, n * 0.5, true, {"kind": "burn"})

func _strike() -> void:
	var a: Actor = main.players().pick_random()
	var p: Vector2 = a.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(120.0, 900.0)
	_bolt(p, 0.35 * lerpf(0.05, 1.0, tinder()) if rain < 0.7 else 0.0)

func _landed(p: Vector2) -> void:
	if not main.playing: return
	main.mod.objects.add("meteorite", p, {"left": 3})
	for a: Actor in main.players():
		if not a.dead and a.position.distance_to(p) < 70.0: main.harm(a, 35.0, true, {"kind": "burn"})
	if rng.randf() < 0.3 * lerpf(0.3, 1.0, tinder()): ignite(p)

func _meteorite(o: Dictionary) -> Node2D:
	var n := Node2D.new()
	for dark: bool in [true, false]:
		var s := Sprite2D.new()
		n.add_child(s)
		Art.dress(s, "obsidian0", dark)
		s.scale *= 0.7 + 0.25 * o.data.left
	Art.glow(n, 0.7, Color(1.0, 0.45, 0.20), Vector2.ZERO)
	return n

func _mine(a: Actor, o: Dictionary) -> void:
	var gives := "flint"
	for k: String in ["iron_ore", "iron"]: if Items.NAMES.has(k): gives = k
	main.gained(a, gives)
	main.mod.sound.everywhere("stone", o.pos)
	main.mod.fx.everywhere("burst", "stones", o.pos)
	o.data.left -= 1
	if o.data.left <= 0: main.mod.objects.remove(o.id)
	else: main.mod.objects.changed(o.id)

# ------------------------------------------------------------ fires that spread (host decides, everybody sees)
func cell(p: Vector2) -> Vector2i: return Vector2i((p / CELL).floor())
func middle(c: Vector2i) -> Vector2: return (Vector2(c) + Vector2(0.5, 0.5)) * CELL

func near_fire(p: Vector2, far: float) -> bool:
	if burning.is_empty(): return false
	var a := cell(p - Vector2(far, far))
	var b := cell(p + Vector2(far, far))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			if burning.has(Vector2i(x, y)) and middle(Vector2i(x, y)).distance_to(p) < far: return true
	return false

func ignite(p: Vector2) -> void:
	if can_burn(p) <= 0.0: return
	if burning.is_empty(): fire_since = now()
	_light([cell(p)])

func can_burn(p: Vector2) -> float:
	if memory.at(p, Memory.BURN) > 0.25: return 0.0
	if main.island.ground(p) not in [Island.GRASS, Island.FOREST] or main.island.frozen(p): return 0.0
	return BURNS.get(main.island.biome(p), 0.0) * [0.7, 1.5, 1.1, 0.2][season] * (1.0 - Thing.cover(main.island.climate(p)) / 3.0)

func _light(list: Array) -> void:
	var ids := []
	for c: Vector2i in list:
		for id: int in main.mod.nature.burned(middle(c), CELL * 0.7): if id not in ids: ids.append(id)
	main.tell_all("sky_fire", [list, ids])
	for id: int in ids:
		if main.island.changed.has(id): main.island.changed[id][1] = Items.THINGS[main.island.things[id].kind].back * rng.randf_range(2.0, 4.0)

func _spread() -> void:
	if burning.is_empty(): return
	var new := {}
	# Green, moist land hardly carries a fire. Even a big one tires after a third of a day, and sooner at night
	var wet: float = (1.0 - clampf(rain * 1.4 + snow, 0.0, 1.0)) * lerpf(0.04, 0.85, parched()) * (1.0 - 0.4 * main.dark()) * clampf(1.6 - (now() - fire_since) * 5.0, 0.0, 1.0)
	for a: Actor in main.actors.values():
		if a.kind != "player" and not a.dead and near_fire(a.position, 44.0): main.animals.singe(a)
	for c: Vector2i in burning:
		if burning.size() + new.size() > MOST_FIRES: break
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if burning.has(n) or new.has(n): continue
			var with_wind := clampf(0.6 + Vector2(d).dot(wind) * 1.5, 0.08, 2.2)
			if rng.randf() < 0.9 * wet * with_wind * can_burn(middle(n)): new[n] = true
	if not new.is_empty(): _light(new.keys())

func _show_flames() -> void:
	for c: Vector2i in flames.keys():
		if not burning.has(c) or middle(c).distance_to(main.viewed()) > 1500.0:
			flames[c].queue_free()
			flames.erase(c)
	for c: Vector2i in burning:
		if flames.has(c) or middle(c).distance_to(main.viewed()) > 1300.0: continue
		var n := Node2D.new()
		n.position = middle(c)
		for i in 4:
			var f := Art.flame(n, rng.randf_range(50.0, 92.0), rng.randf_range(60.0, 125.0))
			f.position = Vector2(rng.randf_range(-38, 38), rng.randf_range(-30, 34))
			f.material.set_shader_parameter("strength", rng.randf_range(0.6, 1.0))
			f.material.set_shader_parameter("night", 0.6)
		if (c.x + c.y * 2) % 5 == 0: Art.glow(n, 3.0, Color(1.0, 0.50, 0.20), Vector2.ZERO).energy = lerpf(0.3, 1.1, Thing.night)
		n.add_child(_smoke())
		main.entities.add_child(n)
		flames[c] = n

static var _puff: GradientTexture2D
static func soft() -> Texture2D:      # a round soft spot
	if _puff == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		_puff = GradientTexture2D.new()
		_puff.gradient = g
		_puff.width = 48
		_puff.height = 48
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
	return _puff

static func _smoke() -> CPUParticles2D:
	var s := CPUParticles2D.new()
	s.texture = soft()
	s.amount = 7
	s.lifetime = 2.6
	s.preprocess = 1.0
	s.direction = Vector2(0.4, -1)
	s.spread = 20.0
	s.gravity = Vector2(16, -26)
	s.initial_velocity_min = 24.0
	s.initial_velocity_max = 60.0
	s.scale_amount_min = 1.2
	s.scale_amount_max = 3.0
	s.color = Color(0.16, 0.15, 0.15, 0.32)
	s.position = Vector2(0, -50)
	s.z_index = 20
	return s

func host_step(dt: float) -> void:
	basin_wait += dt
	if basin_wait >= 3.0:
		_basin(basin_wait)
		basin_wait = 0.0
	step_wait -= dt
	if step_wait <= 0.0:
		step_wait = 2.0
		if not steps.is_empty():
			main.tell_all("sky_steps", steps.duplicate())
			steps.clear()
	var out := []
	for c: Vector2i in burning:
		burning[c] -= dt
		if burning[c] <= 0.0: out.append(c)
	if not out.is_empty(): main.tell_all("sky_out", out)

## Where the same ground is walked again and again a path appears
func _feet(a: Actor) -> void:
	if not a.moving or World3.in_cave(a.position) or a.traits.has("boat"): return
	var g: int = main.island.ground(a.position)
	if g not in [Island.GRASS, Island.FOREST, Island.SAND]: return
	for o: Vector2 in [Vector2.ZERO, a.ahead() * 26.0, a.ahead() * 52.0]:
		var p := ((a.position + o) / Memory.STEP).floor() * Memory.STEP + Vector2.ONE * Memory.STEP * 0.5
		var n := clampf(memory.at(p, Memory.TROD) + 0.09, 0.0, 1.0)
		if n > steps.get(p, 0.0): steps[p] = n
		for s: Vector2 in [Vector2(16, 0), Vector2(-16, 0), Vector2(0, 16)]:
			var q := p + s
			steps[q] = maxf(steps.get(q, 0.0), clampf(memory.at(q, Memory.TROD) + 0.03, 0.0, 0.8))

# ------------------------------------------------------------ messages and saves
func told(what: String, d: Variant) -> bool:
	match what:
		"sky_event":
			event = d[0]
			info = d[1]
			return false      # other modules want to know as well
		"sky_force": forced = d
		"sky_reserve": reserve = d
		"sky_fire":
			for c: Vector2i in d[0]:
				burning[c] = 11.0 + absi(hash(c)) % 9
				memory.burn(middle(c), CELL * 0.85)
			for id: int in d[1]: main._set_left(id, 0)
			look = 0.0
		"sky_out":
			for c: Vector2i in d: burning.erase(c)
		"sky_steps":
			for p: Vector2 in d: memory.put(p, Memory.TROD, d[p])
		"sky_bolt":
			var shape := PackedVector2Array([Vector2.ZERO])
			for i in 12: shape.append(shape[-1] + Vector2(randf_range(-26, 26), -46))
			bolts.append([d, 0.28, shape])
			flash = 1.0
			main.mod.sound.play("thunder", d, 1.0, 1.0)
			main.mod.fx.burst("spark", d)
		"sky_meteor":
			bolts.append([d, 1.3, null])
			get_tree().create_timer(1.3).timeout.connect(func() -> void:
				if not main.playing: return
				flash = maxf(flash, 0.5)
				memory.burn(d, 60.0)
				main.mod.fx.shake(1.0)
				main.mod.fx.burst("dust", d, Vector2.UP, 2.0)
				main.mod.sound.play("thunder", d, 1.4, 0.9))
		_: return false
	return true

func _draw_over() -> void:
	for b: Array in bolts:
		var strike: Vector2 = main.get_canvas_transform().affine_inverse() * main.screen_point(b[0])
		if b[2] == null:
			var t: float = b[1] / 1.3
			var at: Vector2 = strike + Vector2(420, -760) * t
			for i in 10: over.draw_circle(at + Vector2(9, -16) * i * 1.6, 7.0 - i * 0.6, Color(1.0, 0.75 - i * 0.05, 0.35, 0.9 - i * 0.085))
			continue
		var pts := PackedVector2Array()
		for p: Vector2 in b[2]: pts.append(strike + p)
		over.draw_polyline(pts, Color(0.6, 0.75, 1.0, 0.45 * b[1] / 0.28), 11.0)
		over.draw_polyline(pts, Color(1, 1, 1, b[1] / 0.28), 3.0)

func save_world() -> Variant: return {"year": year, "event": event, "info": info, "burning": burning, "memory": memory.pack(), "forced": forced, "fallen": fallen, "reserve": reserve}
func load_world(d: Variant) -> void:
	year = d.get("year", 24.0)
	event = d.get("event", "")
	info = d.get("info", {})
	burning = d.get("burning", {}).duplicate()
	forced = d.get("forced", {})
	fallen = d.get("fallen", 0.0)
	reserve = d.get("reserve", 0.85)
	told_reserve = reserve
	memory.unpack(d.get("memory", {}))
func world_for(_a: Actor) -> Variant: return save_world()
func world_got(d: Variant) -> void: load_world(d)
