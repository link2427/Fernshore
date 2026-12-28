class_name IslandAmbience extends RefCounted
## The centre of a stretch of coast, trees or running water as heard from the player's feet.
## A broad source on both sides stays in stereo. A bank on one side pulls towards that ear.

const CANOPY := ["forest", "redwood", "bamboo", "mangrove", "swamp"]
const OPEN_HZ := 18000.0
var buses: Array[String] = []
var outside := AudioEffectLowPassFilter.new()
var panners := {}
var coast: Array[Vector2] = []
var ponds: Array[Vector2] = []
var trees: Array[Vector2] = []
var bearing := {"waves": 0.0, "river": 0.0, "leaves_loop": 0.0, "wind": 0.0}
var rng := RandomNumberGenerator.new()

func _bus(label: String, send: String, effect: AudioEffect) -> String:
	var name := "Island " + label
	var i := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, send)
	AudioServer.add_bus_effect(i, effect)
	buses.append(name)
	return name

func setup(loops: Dictionary) -> void:
	outside.cutoff_hz = OPEN_HZ
	outside.resonance = 0.15
	var air := _bus("Outdoors", "Ambience", outside)
	for n: String in loops:
		if n == "cave": continue
		var player: AudioStreamPlayer = loops[n]
		player.bus = air
		if bearing.has(n):
			var pan := AudioEffectPanner.new()
			panners[n] = pan
			player.bus = _bus(n.capitalize(), air, pan)

func reset() -> void:
	outside.cutoff_hz = OPEN_HZ
	for n: String in panners:
		bearing[n] = 0.0
		panners[n].pan = 0.0

func listen(main: Node2D, near: Dictionary) -> void:
	var p: Vector2 = main.me.position
	var island: Island = main.island
	var archipelago := island as World3
	var under: bool = main.mod.caves.below(p)
	var sky: Weather = main.mod.sky
	near.warm = smoothstep(5.0, 18.0, sky.temperature(p))
	near.water = 0.0
	near.sea = 0.0
	near.wood = 0.0
	coast.clear()
	ponds.clear()
	trees.clear()
	var side := Vector3.ZERO
	# Offset the outer spokes by half a sector. Fixed bearings avoid jitter while standing still.
	for i in 16:
		var dir := Vector2.from_angle((i % 8 + (0.5 if i >= 8 else 0.0)) * TAU / 8.0)
		var at := p + dir * (95.0 if i < 8 else 365.0)
		var weight := 0.21 if i < 8 else 0.075
		var ground := island.ground(at)
		var tide := ground in [Island.DEEP, Island.SHALLOW]
		if ground in [Island.RIVER, Island.POND] or (tide and archipelago and archipelago.inland(at) >= 7000.0):
			ponds.append(at)
			if ground != Island.RIVER: weight *= 0.55
			near.water += weight
			side.x += dir.x * weight
		elif tide:
			coast.append(at)
			near.sea += weight
			side.y += dir.x * weight
		elif not under and (ground == Island.FOREST or (archipelago and island.biome(at) in CANOPY)):
			trees.append(at)
			near.wood += weight
			side.z += dir.x * weight
	bearing.river = 0.58 * side.x / maxf(0.2, near.water)
	bearing.waves = 0.48 * side.y / maxf(0.2, near.sea)
	bearing.leaves_loop = 0.44 * side.z / maxf(0.2, near.wood)
	near.water = minf(1.0, near.water)
	near.sea = minf(1.0, near.sea)
	near.wood = minf(1.0, near.wood * 0.65)

func step(main: Node2D, loops: Dictionary, near: Dictionary, dt: float) -> void:
	var sky: Weather = main.mod.sky
	var under: bool = main.mod.caves.below(main.me.position)
	var cover := clampf(near.roof * (0.33 + 0.67 * near.walls), 0.0, 1.0)
	var exposure := 0.0 if under else 1.0 - 0.56 * cover
	var dark: float = main.dark()
	var insects: float = exposure * near.warm * (1.0 - near.danger) * (1.0 - sky.rain)
	var wind := sky.wind.length()
	var levels := {
		"wind": exposure * (0.10 + wind * 0.75 + sky.storm * 0.25),
		"waves": exposure * near.sea * (0.72 + 0.24 * wind),
		"river": (0.40 if under else exposure * 0.7) * near.water,
		"leaves_loop": exposure * near.wood * wind * 0.8,
		"rain": 0.0 if under else sky.rain * (0.9 - 0.33 * near.roof),
		"crickets": insects * dark * 0.45, "insects": insects * (1.0 - dark) * 0.23,
		"cave": 0.6 if under else 0.0,
	}
	var follow := 1.0 - exp(-3.4 * dt)
	# The wind is heard coming from upwind. Walls absorb the treble faster than the rumble.
	bearing.wind = -sky.wind.x * 0.32
	for n: String in panners:
		var pan: AudioEffectPanner = panners[n]
		pan.pan = lerpf(pan.pan, bearing[n], follow)
	outside.cutoff_hz = lerpf(outside.cutoff_hz, OPEN_HZ * pow(0.09, cover), follow)
	var fade := 1.0 - exp(-1.5 * dt)
	for n: String in levels:
		var l: AudioStreamPlayer = loops[n]
		l.volume_linear = lerpf(l.volume_linear, levels[n], fade)
		if l.volume_linear < 0.004:
			if l.playing: l.stop()
			continue
		if n in ["wind", "leaves_loop"]:
			l.pitch_scale = lerpf(l.pitch_scale, 0.92 + 0.21 * wind, follow)
		if not l.playing: l.play(rng.randf() * l.stream.get_length())
