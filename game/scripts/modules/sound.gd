class_name Sound extends Module
## The island, one-shots and score share the player's three volume controls.

const Foley := preload("res://scripts/foley.gd")
const CLOSE := 220.0
const FIRE_RANGE := 520.0
const VOICES := 22
const LEVEL := {
	"call": -6.0, "roar": -2.0, "growl": -7.0, "die": -5.0, "hurt": -5.0,
	"click": -4.0, "hover": -11.0, "open": -3.0, "close": -4.0, "step": -4.0, "swing": -6.0,
	"heart": -4.0, "leaves": -3.0, "craft": -4.0, "sizzle": -2.0, "thump": -6.0,
}

var bank := SoundBank.new()
var foley := Foley.new()
var field := IslandAcoustics.new()
var ambience := IslandAmbience.new()
var players: Array[IslandAcoustics.Voice] = []
var fires: Array[IslandAcoustics.Voice] = []
var burning: Array[Vector2] = []
var arrivals: Array[Arrival] = []
var listener := Vector2.INF
var focus := 0.0

class Arrival:
	var at: Vector2
	var actor: int
	var time: float
	var sample: AudioStream
	var region := -1
	var speed: float
	var gain: float
	var radius: float
	var reference: float
	var weight: float
	var strong: bool

var flat: Array[AudioStreamPlayer] = []
var practice := {}
var loops := {}
var score: AudioStreamPlayer
var score_level := 0.0
var danger: AudioStreamPlayer
var tune_wait := 0.0
var danger_wait := 0.0
var last_day := ""
var last := {}
var on := false
var rng := RandomNumberGenerator.new()
var look := 0.0
var bird_wait := 3.0
var near := {"water": 0.0, "sea": 0.0, "wood": 0.0, "danger": 0.0, "roof": 0.0, "walls": 0.0, "warm": 0.0}

func _ready() -> void:
	for b: String in Prefs.BUSES:
		if AudioServer.get_bus_index(b) >= 0: continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	if AudioServer.get_bus_effect_count(0) == 0:      # nothing may ever be louder than this
		var most := AudioEffectHardLimiter.new()
		most.ceiling_db = -6.0
		AudioServer.add_bus_effect(0, most)
	set_process(false)
	if DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy": _start_audio()

func _start_audio() -> void:
	if on: return
	bank.load_all()
	foley.load_all()
	on = true
	field.setup()
	for i in VOICES: players.append(field.voice(self, i))
	for i in 3: fires.append(field.voice(self, i, true))
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)
	UI.heard = func(n: String) -> void: play(n, Vector2.INF, 1.0, 0.5)
	for n: String in bank.loops:
		if n == "fire": continue
		var l := AudioStreamPlayer.new()
		l.stream = bank.loops[n]
		l.bus = "Ambience"
		l.volume_linear = 0.0
		add_child(l)
		loops[n] = l
	ambience.setup(loops)
	score = AudioStreamPlayer.new()
	danger = AudioStreamPlayer.new()
	for p: AudioStreamPlayer in [score, danger]:
		p.bus = "Music"
		add_child(p)
	danger.stream = bank.music.danger
	set_process(true)

func _exit_tree() -> void:
	shutdown()

	var names := field.buses + ambience.buses
	names.reverse()
	for label: String in names:
		var index := AudioServer.get_bus_index(label)
		if index > 0: AudioServer.remove_bus(index)

func shutdown() -> void:
	if not on: return
	clear()
	set_process(false)
	UI.heard = Callable()
	on = false

## Quiet surf behind the title. The same player fades to the local tide when play begins.
func _process(dt: float) -> void:
	_update_practice()
	var surf: AudioStreamPlayer = loops.waves
	surf.volume_linear = lerpf(surf.volume_linear, 0.33, 1.0 - exp(-1.2 * dt))
	if not surf.playing: surf.play()

func set_volume(bus: String, part: float, keep := true) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(part, 0.0001)))
	AudioServer.set_bus_mute(i, part <= 0.001)
	if keep: Prefs.store("player", bus, part)

func volume(bus: String) -> float: return Prefs.get_it(bus)

## UI and heartbeat are always dry and centred. The island stays in world coordinates.
func play(cue: String, at := Vector2.INF, pitch := 1.0, loud := 1.0, source_id := 0) -> void:
	if not on or loud <= 0.02 or pitch <= 0.0: return
	if not Foley.BANKS.has(cue): cue = SoundBank.ALIASES.get(cue, cue)
	var family := cue.get_slice("_", 0)
	var phrase := AnimalCalls.REACH.has(family)
	# Resolve combat before ambient aliases. A species call such as call_palecrest
	# may itself resolve to a bank named screech in the wildlife library.
	var n := "swish" if cue == "swing" else cue
	var named := family in ["charge", "growl", "roar", "hurt", "die"] and "_" in cue
	if named or cue in ["charge", "call", "growl", "roar", "die"]:
		var kind := cue.trim_prefix(family + "_") if named else ""
		if named and not Species.ALL.has(kind): return
		var voice := Foley.voice(family, kind, pitch)
		n = voice[0]
		pitch = voice[1]
	var combat := Foley.BANKS.has(n)
	if not combat:
		n = bank.resolve(cue)
		if n.is_empty(): return
	var region := clampi(int(cue.get_slice("@", 1)), 0, 3) if phrase else -1
	var radius := 1200.0
	var reference := 175.0
	match family:
		"step":
			radius = 650.0
			reference = 92.0
		"thunder":
			radius = 3600.0
			reference = 1120.0
		"roar":
			radius = 11000.0
			reference = 1550.0
		"call", "fall", "collapse", "rumble":
			radius = 3600.0
			reference = 520.0
		"growl", "die", "thump", "gull", "owl", "bird0", "bird1", "bird2", "bird3":
			reference = 360.0
	if phrase:
		radius = AnimalCalls.REACH[family]
		reference = 0.30 * radius
	elif cue == "hunting_horn":
		radius = 3600.0
		reference = 520.0
	elif cue == "bone_chime":
		radius = Acoustics.CHIME_REACH
		reference = 320.0
	var d := 0.0
	var channel := cue
	if at != Vector2.INF:
		if main.me == null: return
		var offset: Vector2 = at - main.me.position
		d = offset.length()
		if d >= radius: return
		# Simultaneous steps or calls on opposite sides should not cancel one another.
		channel += "_self" if d < 6.0 else "_west" if offset.x < 0.0 else "_east"
		if combat and d > CLOSE: channel += "_far"
	var now := Time.get_ticks_msec()
	var gap := 100 if cue == "hover" else 320 if phrase or family in ["call", "roar", "growl"] else 35
	if now - last.get(channel, -1000) < gap: return
	last[channel] = now
	var sample: AudioStream = foley.pick(n, rng) if combat else bank.take(n, rng)
	if sample == null: return
	var db: float = -5.0 if phrase else LEVEL.get(family, 0.0)
	if combat:
		db = Foley.BANKS[n][1]
		pitch = clampf(pitch * rng.randf_range(0.965, 1.035), 0.3, 3.0)
	elif not phrase and cue not in ["click", "hover", "open", "close", "heart", "hunting_horn", "bone_whistle", "reed_pipe"]:
		pitch = clampf(pitch * bank.pitch_for(cue) * rng.randf_range(0.955, 1.045), 0.3, 3.0)
	var gain := clampf(loud, 0.02, 1.3) * db_to_linear(db)
	if at == Vector2.INF:
		for p in flat:
			if p.playing: continue
			p.stream = sample
			p.bus = "Sound"
			practice.erase(p)
			if phrase: practice[p] = [region, pitch]
			p.pitch_scale = pitch * SoundBank.accent(region, 0.0)
			p.volume_linear = gain
			p.play()
			break
		return
	var a := Arrival.new()
	a.sample = sample
	a.at = at
	a.actor = source_id
	a.time = d / IslandAcoustics.SPEED
	a.speed = pitch
	a.region = region
	a.gain = gain
	a.radius = radius
	a.reference = reference
	a.strong = family in ["thunder", "roar", "growl", "collapse", "fall", "hit", "alarm", "hunting",
		"charge", "bite", "hurt", "club", "cut", "cleave", "impale", "shield", "parry"]
	a.weight = 2.0 if a.strong or d < 10.0 else 0.6 if family == "step" else 1.0
	if a.time < 0.014: _arrive(a)
	else: arrivals.append(a)

func _arrive(a: Arrival) -> void:
	var ear: Vector2 = main.me.position
	var d := ear.distance_to(a.at)
	if d >= a.radius: return
	var priority := a.weight * a.gain / sqrt(1.0 + pow(d / a.reference, 2.0))
	var best: IslandAcoustics.Voice
	var lowest := priority
	for v in players:
		if not v.left.playing and not v.right.playing:
			best = v
			break
		if d > CLOSE and v.distance <= CLOSE: continue
		if v.priority < lowest:
			best = v
			lowest = v.priority
	if not best: return
	best.stop()
	best.at = a.at
	best.actor = a.actor
	best.follow = d < 0.5 and a.actor == 0
	best.radius = a.radius
	best.reference = a.reference
	best.gain = a.gain
	best.speed = a.speed
	best.region = a.region
	best.priority = priority
	field.update(best, main, ear, 0.0)
	best.play(a.sample, 0.0)
	if a.strong: focus = maxf(focus, minf(1.0, priority * (1.0 - best.blocked)))

func everywhere(cue: String, at: Vector2, pitch := 1.0, loud := 1.0, source_id := 0) -> void:
	main.tell_all("sound", [cue, at, pitch, loud, source_id])

func told(what: String, d: Variant) -> bool:
	match what:
		"sound":
			play(d[0], d[1], d[2], d[3], d[4] if d.size() > 4 else 0)
			return true
		"swing": if main.actors.has(d) and main.actors[d].person(): play("swing", main.actors[d].position, 1.0, 0.5, d)
		"hurt":
			var a: Actor = main.actors.get(d[0])
			var cue: String = d[3] if d.size() > 3 and d[3] is String else ""
			var weight := clampf(float(d[2]) / 30.0, 0.0, 1.0)
			if cue.is_empty(): cue = "hurt" if a and a.person() else "hit"
			play(cue, d[1], lerpf(1.07, 0.89, weight), lerpf(0.58, 1.16, weight))
			# A finishing blow already emits the species' death cry in Animals._die.
			var death: bool = d.size() > 5 and d[5]
			if a and not a.person() and not death: play("hurt_" + a.kind, d[1], 1.0, 0.76, a.id)
		"left":
			var t: Dictionary = main.island.things.get(d[0], {})
			if not t.is_empty() and d[1] < t.left and d.size() >= 4:
				var cue := _harvest(t.kind, d[1])
				if t.kind == "tree" and d[3] == "reach": cue = "leaves"
				if cue == "fall" and d[3] == "chop": play("chop", t.pos, 0.96)
				play(cue, t.pos, 0.89 if cue == "fall" and t.get("solid", 0.0) > 20.0 else 1.0)
		"fire": if d[2] > 0.0 and (not main.fires.has(d[0]) or main.fires[d[0]].fuel < d[2] - 5.0): play("ignite", d[1])
	return false

func _harvest(kind: String, left: int) -> String:
	match kind:
		"tree": return "chop" if left > 0 else "fall"
		"clay": return "dig"
		"crystal", "icespike": return "crack"
		"cave_fish": return "splash"
		"rock", "stalagmite", "obsidian": return "stone"
	return "stone" if Caves.ORES.has(kind) else "leaves"

func made(a: Actor, what: String) -> void:
	if what == "campfire": return
	var cooked := what in ["odd_stew", "burnt_food"] or Food.DISHES.any(func(d: Array) -> bool: return d[2] == what)
	everywhere("sizzle" if cooked else "craft", a.position)

func ate(a: Actor, what: String) -> void:
	var drink := what in ["waterskin_full", "waterskin_clean", "milk", "bone_broth", "herb_tea"] or what.ends_with("_soup")
	everywhere("drink" if drink else "eat", a.position, 1.0, 0.8, a.id)

func begin() -> void:
	set_process(false)
	tune_wait = 6.0
	danger_wait = 0.0
	bird_wait = 3.0
	look = 0.0
	if on:
		field.silence(false)
		listener = main.me.position

func _reset_space() -> void:
	for v in players: v.stop()
	for v in fires: v.stop()
	arrivals.clear()
	burning.clear()
	last.clear()
	focus = 0.0
	look = 0.0

func clear() -> void:
	if not on: return
	_reset_space()
	listener = Vector2.INF
	practice.clear()
	for p in flat: p.stop()
	for l: AudioStreamPlayer in loops.values():
		l.stop()
		l.volume_linear = 0.0
	score.stop()
	danger.stop()
	ambience.reset()
	field.silence(true)
	set_process(true)

func _update_practice() -> void:
	if practice.is_empty(): return
	for p: AudioStreamPlayer in practice.keys():
		if not p.playing:
			practice.erase(p)
			continue
		var take: Array = practice[p]
		p.pitch_scale = take[1] * SoundBank.accent(take[0], p.get_playback_position() / maxf(0.01, p.stream.get_length()))

func step(dt: float) -> void:
	if not on or main.me == null: return
	_update_practice()
	var ear: Vector2 = main.me.position
	if listener.distance_to(ear) > 4000.0: _reset_space()
	listener = ear
	look -= dt
	if look <= 0.0:
		look = 0.34
		_listen()
	for v in players:
		if v.left.playing or v.right.playing: field.update(v, main, ear, dt)
	for i in range(arrivals.size() - 1, -1, -1):
		var a := arrivals[i]
		a.time -= dt
		if a.time <= 0.0:
			arrivals.remove_at(i)
			_arrive(a)
	_loops(dt)
	bird_wait -= dt
	if bird_wait <= 0.0: _creature_of_the_hour()
	focus = move_toward(focus, 0.0, dt * 0.90)
	_music(dt)

func _listen() -> void:
	var p: Vector2 = main.me.position
	var shelter: Dictionary = main.mod.build.shelter(p)
	near.roof = shelter.roof
	near.walls = shelter.walls
	near.danger = main.mod.fx.danger(p)
	ambience.listen(main, near)
	field.listen(main, p, near)
	burning.clear()
	for o: Dictionary in main.mod.objects.near(p, FIRE_RANGE):
		if main.mod.build.built(o) and main.mod.build.burning(o): burning.append(o.pos)
	var sky: Weather = main.mod.sky
	for cell: Vector2i in sky.burning:
		var center := sky.middle(cell)
		if center.distance_to(p) < FIRE_RANGE: burning.append(center)
	# Keep a large wildfire out of the per-frame sort.
	_nearest_fires(burning, p)

func _nearest_fires(sources: Array[Vector2], p: Vector2) -> void:
	if sources.size() <= fires.size(): return
	sources.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(p) < b.distance_squared_to(p))
	sources.resize(fires.size())

## Retain each flame's loop position as the player moves between hearths.
func _loops(dt: float) -> void:
	ambience.step(main, loops, near, dt)
	var p: Vector2 = main.me.position
	var sources: Array[Vector2] = burning.duplicate()
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and f.position.distance_to(p) < FIRE_RANGE: sources.append(f.position)
	_nearest_fires(sources, p)
	for v in fires:
		if not v.left.playing: continue
		if sources.has(v.at):
			sources.erase(v.at)
			v.gain = move_toward(v.gain, 1.0, dt * 3.5)
		else:
			v.gain = move_toward(v.gain, 0.0, dt * 4.0)
			if v.gain == 0.0: v.stop()
		if v.left.playing: field.update(v, main, p, dt)
	for v in fires:
		if sources.is_empty(): break
		if v.left.playing: continue
		v.at = sources.pop_front()
		v.radius = FIRE_RANGE
		v.reference = 130.0
		v.gain = minf(dt * 3.5, 1.0)
		v.speed = rng.randf_range(0.965, 1.04)
		field.update(v, main, p, 0.0)
		v.play(bank.loops.fire, rng.randf() * bank.loops.fire.get_length())

## Birds by day, owls and frogs at night, drips in caves. They fall silent when something hunts nearby
func _creature_of_the_hour() -> void:
	bird_wait = rng.randf_range(2.0, 6.0)
	var p: Vector2 = main.me.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260, 760)
	if World3.in_cave(main.me.position):
		play("drip", p, rng.randf_range(0.7, 1.5), 0.6)
		return
	if near.danger > 0.15:
		bird_wait = 6.0
		return
	var sky: Object = main.mod.sky
	var dark: float = main.dark()
	if sky.rain > 0.4 or sky.storm > 0.3: return
	var cold: float = main.island.climate(p)
	if dark > 0.6:
		bird_wait += 4.0
		if near.water > 0.2 and cold < 0.3:
			play("frog", ambience.ponds[rng.randi() % ambience.ponds.size()], rng.randf_range(0.8, 1.2), 0.32)
		elif not ambience.trees.is_empty():
			play("owl", ambience.trees[rng.randi() % ambience.trees.size()], rng.randf_range(0.9, 1.1), 0.41)
	elif near.sea > 0.3 and rng.randf() < 0.6:
		play("gull", ambience.coast[rng.randi() % ambience.coast.size()], rng.randf_range(0.9, 1.15), 0.32)
	else:
		if not ambience.trees.is_empty(): p = ambience.trees[rng.randi() % ambience.trees.size()]
		var dawn := 1.0 if main.clock > 0.2 and main.clock < 0.36 else 0.5
		if rng.randf() < dawn * (0.4 if cold > 0.36 else 1.0): play("bird%d" % (posmod(roundi(cold * 6.0), 2) * 2 + rng.randi() % 2), p, rng.randf_range(0.85, 1.2), rng.randf_range(0.2, 0.5))

## Give the island room between pieces. A nearby predator can interrupt an exploration cue.
func _music(dt: float) -> void:
	danger_wait -= dt
	if near.danger > 0.54 and danger_wait <= 0.0 and not danger.playing:
		danger.volume_linear = 0.8
		danger.play()
		danger_wait = 75.0
	if danger.playing:
		var level := 0.0 if near.danger < 0.25 else 0.8
		danger.volume_linear = move_toward(danger.volume_linear, level, dt * 0.22)
		if danger.volume_linear < 0.001: danger.stop()
	var underground: bool = World3.in_cave(main.me.position)
	if score.playing:
		var level := 0.0 if danger.playing or underground else score_level * (1.0 - 0.42 * focus)
		score.volume_linear = move_toward(score.volume_linear, level, dt * 0.65)
		if score.volume_linear < 0.001: score.stop()
		return
	if danger.playing or underground or near.danger > 0.35: return
	tune_wait -= dt
	if tune_wait > 0.0: return
	var piece := "night"
	if main.dark() < 0.5:
		piece = "grove" if near.wood > 0.45 else "day"
		if piece == last_day: piece = "grove" if piece == "day" else "day"
		last_day = piece
	score.stream = bank.music[piece]
	score_level = 1.0 if piece == "night" else 0.76
	score.volume_linear = score_level
	score.play()
	tune_wait = rng.randf_range(38.0, 86.0)
