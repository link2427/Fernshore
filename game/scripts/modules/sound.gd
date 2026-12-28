class_name Sound extends Module
## Combat loads short, edited WAVs before play. Background sounds and music
## are prepared separately on a worker thread.

const Foley := preload("res://scripts/foley.gd")
const HEAR := 1500.0
const CLOSE := 220.0
const VOICES := 22
const BUSES := {"Sound": 0.5, "Music": 0.25, "Ambience": 0.35}
const ALSO := {"step": "step_grass", "swing": "swish", "chop": "wood_hit", "stone": "stone_hit", "tree": "fall", "metal": "hammer", "clang": "hammer", "pick": "stone_hit", "build": "hammer", "water": "splash", "swim": "splash",
	"shoot": "bow", "arrow": "bow", "break": "crack", "chew": "eat", "open": "open", "close": "click", "pain": "hurt", "cough": "hurt", "shovel": "dig", "till": "dig", "sew": "leaves", "cloth": "leaves"}

var ready_made := {}           # name -> [AudioStreamWAV, ...]
var foley := Foley.new()
var lock := Mutex.new()
var task := -1
var players: Array[AudioStreamPlayer2D] = []
var flat: Array[AudioStreamPlayer] = []
var loops := {}                # name -> AudioStreamPlayer
var fire: AudioStreamPlayer2D
var last := {}
var on := false
var rng := RandomNumberGenerator.new()
var look := 0.0
var bird_wait := 3.0
var tune: Array = []           # [when, note, loudness, instrument]
var tune_wait := 12.0
var time := 0.0
var near := {"water": 0.0, "sea": 0.0, "wood": 0.0, "danger": 0.0}

func _ready() -> void:
	for b: String in BUSES:
		if AudioServer.get_bus_index(b) >= 0: continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	if AudioServer.get_bus_index("Far") < 0:      # what is far away sounds dull
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Far")
		AudioServer.set_bus_send(i, "Sound")
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = 900.0
		AudioServer.add_bus_effect(i, low)
		var room := AudioEffectReverb.new()
		room.room_size = 0.85
		room.wet = 0.28
		room.damping = 0.7
		AudioServer.add_bus_effect(i, room)
		var cave := AudioEffectReverb.new()
		cave.room_size = 0.75
		cave.wet = 0.35
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Sound"), cave)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Sound"), 0, false)
	if AudioServer.get_bus_effect_count(0) == 0:      # nothing may ever be louder than this
		var most := AudioEffectHardLimiter.new()
		most.ceiling_db = -6.0
		AudioServer.add_bus_effect(0, most)
	on = DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy"
	if not on: return
	(func() -> void: for b: String in BUSES: set_volume(b, Prefs.get_it(b), false)).call_deferred()
	_setup_players()
	UI.heard = func(n: String) -> void: play(n, Vector2.INF, 1.0, 0.5)
	task = WorkerThreadPool.add_task(_make_all, false, "sounds")

func _setup_players() -> void:
	foley.load_all()
	for i in VOICES:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = HEAR
		p.attenuation = 1.6
		add_child(p)
		players.append(p)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)

func _exit_tree() -> void:
	if task >= 0: WorkerThreadPool.wait_for_task_completion(task)
	if on: UI.heard = Callable()

func _make_all() -> void:
	for n: String in Synth.ONCE:
		if Foley.BANKS.has(ALSO.get(n, n)): continue
		var list := []
		for i in Synth.VARIANTS.get(n, 1): list.append(Synth.wav(Synth.once(n, i)))
		_store(n, list)
	for n: String in Synth.LOOPS: _store(n, [Synth.wav(Synth.around(n), true)])

func _store(n: String, list: Array) -> void:
	lock.lock()
	ready_made[n] = list
	lock.unlock()

func _get_made(n: String) -> Array:
	lock.lock()
	var l: Array = ready_made.get(n, [])
	lock.unlock()
	return l

func set_volume(bus: String, part: float, keep := true) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(part, 0.0001)))
	AudioServer.set_bus_mute(i, part <= 0.001)
	if keep: Prefs.store("player", bus, part)

func volume(bus: String) -> float: return Prefs.get_it(bus)

## name: "step", "chop", "stone", "hit", "roar", "call", "bite", "splash", "fire", "eat", "drink", "door", "bow", "thunder", "hammer", "click", "craft", "hurt", "growl"... An unknown name is silent, not an error.
## "call_", "roar_", "growl_", "charge_", "hurt_" or "die_" and any species gives that species' own voice.
func play(name: String, at := Vector2.INF, pitch := 1.0, loud := 1.0) -> void:
	if not on or loud <= 0.02 or pitch <= 0.0: return
	name = ALSO.get(name, name)
	var event := name.get_slice("_", 0)
	var far := HEAR * (2.4 if event in ["roar", "call", "thunder", "fall"] else 0.8)
	var d := 0.0
	if at != Vector2.INF:
		if main.me == null: return
		d = at.distance_to(main.me.position)
		if d > far: return
	if event in ["roar", "call", "growl", "charge", "die"] or name.begins_with("hurt_"):
		var voice := Foley.voice(event, name.trim_prefix(event + "_"), pitch)
		name = voice[0]
		pitch = voice[1]
	# A distant fight must never silence the player's own contact or warning.
	var key_name := name + ("_far" if d > CLOSE else "")
	if time - last.get(key_name, -1.0) < 0.035: return
	var s: AudioStream
	var db := linear_to_db(clampf(loud, 0.02, 1.3))
	if Foley.BANKS.has(name):
		s = foley.pick(name, rng)
		if s == null: return
		db += Foley.BANKS[name][1]
		pitch *= rng.randf_range(0.965, 1.035)
	else:
		var made := _get_made(name)
		if made.is_empty(): return
		s = made[rng.randi() % made.size()]
		db += Synth.LEVEL.get(event, 0.0)
		pitch *= rng.randf_range(0.94, 1.06)
	last[key_name] = time
	pitch = clampf(pitch, 0.2, 4.0)
	if at == Vector2.INF:
		for p in flat:
			if p.playing: continue
			p.stream = s
			p.bus = "Sound"
			p.pitch_scale = pitch if name != "click" and name != "hover" else 1.0
			p.volume_db = db
			p.play()
			return
		return
	# Prefer a free player. In a crowded fight, drop a distant voice first,
	# and never cut a close cue short to start a distant one.
	var best: AudioStreamPlayer2D
	var furthest := -1.0
	for p in players:
		if not p.playing:
			best = p
			break
		var distance := p.position.distance_to(main.me.position)
		if d > CLOSE and distance <= CLOSE: continue
		var score := distance + minf(1.0, p.get_playback_position()) * 80.0
		if score > furthest:
			furthest = score
			best = p
	if best == null: return
	best.stream = s
	best.position = at
	best.max_distance = far
	best.bus = "Far" if d > 620.0 else "Sound"
	best.pitch_scale = pitch
	best.volume_db = db
	best.play()

func everywhere(name: String, at: Vector2, pitch := 1.0, loud := 1.0) -> void: main.tell_all("sound", [name, at, pitch, loud])

func told(what: String, d: Variant) -> bool:
	match what:
		"sound":
			play(d[0], d[1], d[2], d[3])
			return true
		"swing": if main.actors.has(d) and main.actors[d].person(): play("swing", main.actors[d].position, 1.0, 0.5)
		"hurt":
			var a: Actor = main.actors.get(d[0])
			var cue: String = d[3] if d.size() > 3 else ""
			var weight := clampf(float(d[2]) / 30.0, 0.0, 1.0)
			if cue.is_empty(): cue = "hurt" if a and a.person() else "hit"
			play(cue, d[1], lerpf(1.07, 0.89, weight), lerpf(0.58, 1.16, weight))
			if a and not a.person():
				var death: bool = d.size() > 5 and d[5]
				play(("die_" if death else "hurt_") + a.kind, d[1], 1.0, 1.0 if death else 0.76)
		"left":
			var t: Dictionary = main.island.things.get(d[0], {})
			if not t.is_empty() and d[1] < t.left: play({"tree": "chop" if d[1] > 0 else "fall", "rock": "stone"}.get(t.kind, "leaves"), t.pos)
		"fire": if d[2] > 0.0 and (not main.fires.has(d[0]) or main.fires[d[0]].fuel < d[2] - 5.0): play("ignite", d[1])
		"fx_pose": if d[1] == "eat" and main.actors.has(d[0]): play("eat", main.actors[d[0]].position, 1.0, 0.7)
	return false

func made(a: Actor, _what: String) -> void: everywhere("craft", a.position)

# ------------------------------------------------------------ what is always there
func begin() -> void:
	tune_wait = 8.0
	tune.clear()

func clear() -> void:
	for l: AudioStreamPlayer in loops.values(): l.stop()
	for p in players: p.stop()
	for p in flat: p.stop()
	last.clear()
	if fire: fire.stop()
	tune.clear()

func step(dt: float) -> void:
	time += dt
	if not on or main.me == null: return
	look -= dt
	if look <= 0.0:
		look = 0.6
		_listen()
	_loops(dt)
	bird_wait -= dt
	if bird_wait <= 0.0: _creature_of_the_hour()
	_music(dt)

func _listen() -> void:
	var p: Vector2 = main.me.position
	var n := {"water": 0.0, "sea": 0.0, "wood": 0.0}
	for i in 12:
		var r := 130.0 if i < 6 else 420.0
		var g: int = main.island.ground(p + Vector2.from_angle(i * TAU / 6.0 + r) * r)
		var w := 0.3 if i < 6 else 0.14
		if g in [Island.RIVER, Island.POND]: n.water += w
		elif g in [Island.DEEP, Island.SHALLOW]: n.sea += w
		elif g == Island.FOREST: n.wood += w * 0.5
	for k: String in n: near[k] = minf(1.0, n[k])
	near.danger = main.mod.fx.danger(p)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Sound"), 0, p.x > 150000.0)

func _loops(dt: float) -> void:
	var sky: Object = main.mod.sky
	var under: bool = main.me.position.x > 150000.0
	var out := 0.0 if under else 1.0
	var roof: float = main.mod.build.shelter(main.me.position).get("roof", 0.0) if int(time * 2.0) != int((time - dt) * 2.0) or not near.has("roof") else near.roof
	near.roof = roof
	var dark: float = main.dark()
	var warm := clampf((sky.temperature(main.me.position) - 6.0) / 10.0, 0.0, 1.0)
	var want := {
		"wind": out * (0.10 + sky.wind.length() * 0.75 + sky.storm * 0.3) * (1.0 - roof * 0.5),
		"rain": out * sky.rain * (0.9 - roof * 0.35), "waves": out * near.sea * 0.8, "river": maxf(near.water * 0.6, 0.0),
		"crickets": out * dark * warm * 0.35 * (1.0 - near.danger) * (1.0 - sky.rain), "insects": out * (1.0 - dark) * warm * 0.12 * (1.0 - sky.rain) * (1.0 - near.danger),
		"cave": 0.6 if under else 0.0, "leaves_loop": out * near.wood * sky.wind.length() * 0.8}
	for k: String in want:
		if not loops.has(k):
			var made := _get_made(k)
			if made.is_empty(): continue
			var p := AudioStreamPlayer.new()
			p.stream = made[0]
			p.bus = "Ambience"
			p.volume_db = -60.0
			p.set_meta("now", 0.0)
			add_child(p)
			loops[k] = p
		var l: AudioStreamPlayer = loops[k]
		var v := lerpf(l.get_meta("now"), want[k], 1.0 - exp(-1.2 * dt))
		l.set_meta("now", v)
		if v < 0.004:
			if l.playing: l.stop()
			continue
		if not l.playing: l.play(rng.randf() * 4.0)
		l.volume_db = linear_to_db(v)
	var best: Vector2 = Vector2.INF
	for f: Thing in main.fires.values(): if f.fuel > 0.0 and f.position.distance_to(main.me.position) < 500.0 and (best == Vector2.INF or f.position.distance_to(main.me.position) < best.distance_to(main.me.position)): best = f.position
	if fire == null and not _get_made("fire").is_empty():
		fire = AudioStreamPlayer2D.new()
		fire.stream = _get_made("fire")[0]
		fire.bus = "Sound"
		fire.max_distance = 520.0
		fire.attenuation = 1.4
		add_child(fire)
	if fire == null: return
	if best == Vector2.INF: fire.stop()
	else:
		fire.position = best
		if not fire.playing: fire.play()

## Birds by day, owls and frogs at night, drips in caves. They fall silent when something hunts nearby
func _creature_of_the_hour() -> void:
	bird_wait = rng.randf_range(0.8, 4.5)
	var p: Vector2 = main.me.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260, 760)
	if main.me.position.x > 150000.0:
		play("drip", p, rng.randf_range(0.7, 1.5), 0.6)
		return
	if near.danger > 0.15:
		bird_wait = 6.0
		return
	var sky: Object = main.mod.sky
	var dark: float = main.dark()
	if sky.rain > 0.4 or sky.storm > 0.3: return
	var cold: float = main.island.climate(p)
	var g: int = main.island.ground(p)
	if dark > 0.6:
		bird_wait += 4.0
		if near.water > 0.2 and cold < 0.3: play("frog", p, rng.randf_range(0.8, 1.2), 0.4)
		elif g == Island.FOREST: play("owl", p, rng.randf_range(0.9, 1.1), 0.5)
	elif near.sea > 0.3 and rng.randf() < 0.6: play("gull", p, rng.randf_range(0.9, 1.15), 0.4)
	else:
		var dawn := 1.0 if main.clock > 0.2 and main.clock < 0.36 else 0.5
		if rng.randf() < dawn * (0.4 if cold > 0.36 else 1.0): play("bird%d" % (posmod(roundi(cold * 6.0), 2) * 2 + rng.randi() % 2), p, rng.randf_range(0.85, 1.2), rng.randf_range(0.2, 0.5))

# ------------------------------------------------------------ music: a few notes now and then, never the same
const DAY_NOTES := [0, 2, 4, 7, 9, 12, 14, 16, 19]
const NIGHT_NOTES := [0, 3, 5, 7, 10, 12, 15, 17, 19]

func _music(dt: float) -> void:
	tune_wait -= dt
	if tune_wait <= 0.0 and tune.is_empty():
		_compose()
		tune_wait = rng.randf_range(45.0, 110.0)
	while not tune.is_empty() and tune[0][0] <= time:
		var n: Array = tune.pop_front()
		var made := _get_made(n[3])
		if made.is_empty(): continue
		for p in flat:
			if p.playing: continue
			p.stream = made[0]
			p.bus = "Music"
			p.pitch_scale = pow(2.0, n[1] / 12.0)
			p.volume_db = linear_to_db(n[2])
			p.play()
			break

func _compose() -> void:
	var dark: bool = main.dark() > 0.5
	var notes: Array = NIGHT_NOTES if dark else DAY_NOTES
	var root := rng.randi_range(-5, 2) - (3 if dark else 0)
	if near.danger > 0.5:
		for i in 14: tune.append([time + i * 0.75 + (0.22 if i % 2 else 0.0), -12 + (1 if i % 4 == 3 else 0), 0.5, "drum"])
		return
	var t := time + 0.5
	var at := rng.randi_range(2, 5)
	var motif := []
	for i in rng.randi_range(3, 5): motif.append([rng.randi_range(-2, 2), [0.5, 0.75, 1.0, 1.5][rng.randi() % 4]])
	for round_of in rng.randi_range(3, 5):
		tune.append([t, root + notes[0] - 12 + [0, -3, 5, -5][round_of % 4], 0.30, "pad"])
		for m: Array in motif:
			at = clampi(at + m[0] + (rng.randi_range(-1, 1) if rng.randf() < 0.3 else 0), 0, notes.size() - 1)
			if rng.randf() < 0.88: tune.append([t, root + notes[at], rng.randf_range(0.28, 0.5), "pluck"])
			if rng.randf() < 0.18: tune.append([t + 0.06, root + notes[maxi(0, at - 2)], 0.22, "pluck"])
			t += m[1] * (1.25 if dark else 1.0)
		t += rng.randf_range(1.0, 2.6)
	tune.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
