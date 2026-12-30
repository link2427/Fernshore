class_name IslandAcoustics extends RefCounted
## World audio is listener-relative. What is right on the screen sounds right, even when the camera zooms or shakes.
## Each ear gets a direct path. A third, independently attenuated path feeds the room.

const SPEED := 343.0 * Art.M
const EAR_TIME := 0.00063
const ROOMS := {
	# left/right reflection times (ms), first reflections, late field, size, damping, low-pass (Hz)
	"Open": [19.0, 47.0, 0.55, 0.34, 0.25, 0.78, 5400.0],
	"Trees": [24.0, 39.0, 0.44, 0.66, 0.49, 0.72, 4400.0],
	"Shelter": [5.5, 12.0, 0.57, 0.68, 0.35, 0.58, 7500.0],
	"Passage": [10.0, 23.0, 0.42, 0.82, 0.62, 0.47, 6500.0],
	"Hall": [32.0, 59.0, 0.36, 0.90, 0.82, 0.36, 8200.0],
}

var paths := SoundPaths.new()
var buses: Array[String] = []
var rooms := {}
var room := "Open"
var reflect := 0.1
var balance := 0.0
var fire_tail := AudioEffectReverb.new()
var fire_bus: StringName

func _bus(label: String, output: String, effects: Array) -> StringName:
	var i := AudioServer.bus_count
	var name := "Island " + label
	AudioServer.add_bus()
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, output)
	for fx: AudioEffect in effects: AudioServer.add_bus_effect(i, fx)
	buses.append(name)
	return name

func setup() -> void:
	# Bus sends run from high to low indices. Install the two ears before their inputs.
	for category: String in ["Sound", "Ambience"]:
		for side: int in [-1, 1]:
			var pan := AudioEffectPanner.new()
			pan.pan = side
			_bus(category + (" L" if side < 0 else " R"), category, [pan])
	for label: String in ROOMS:
		var params: Array = ROOMS[label]
		var cut := AudioEffectLowPassFilter.new()
		cut.cutoff_hz = params[6]
		var reflections := AudioEffectDelay.new()
		reflections.dry = 0.0
		reflections.tap1_delay_ms = params[0]
		reflections.tap2_delay_ms = params[1]
		reflections.tap1_pan = -0.72
		reflections.tap2_pan = 0.68
		reflections.tap1_level_db = -2.8
		reflections.tap2_level_db = -4.2
		reflections.feedback_active = false
		var tail := AudioEffectReverb.new()
		tail.dry = params[2]
		tail.wet = params[3]
		tail.room_size = params[4]
		tail.damping = params[5]
		tail.hipass = 0.12
		tail.predelay_msec = maxf(20.0, params[0])
		tail.predelay_feedback = 0.12
		tail.spread = 0.96
		var pan := AudioEffectPanner.new()
		var bus := _bus(label, "Sound", [cut, reflections, tail, pan])
		rooms[label] = {"bus": bus, "tail": tail, "pan": pan}
	# Continuous crackle uses the same space but must follow the Ambience slider.
	fire_tail.dry = 0.0
	fire_tail.hipass = 0.12
	fire_tail.predelay_feedback = 0.1
	fire_tail.predelay_msec = 32.0
	fire_tail.wet = 0.65
	fire_bus = _bus("Fire reflections", "Ambience", [fire_tail])

func listen(main: Node2D, ear: Vector2, near: Dictionary) -> void:
	var space := paths.enclosure(main, ear)
	var scatter: float = space.scatter
	var span: float = space.span
	var absorb := 0.0
	if World3.in_cave(ear):
		room = "Hall" if span > 205.0 else "Passage"
		match Island.cave.biome(ear):
			Cave.FUNGUS, Cave.BONES: absorb = 0.24
			Cave.ICE, Cave.CRYSTAL: absorb = -0.14
		reflect = clampf(0.63 + scatter * 0.21 - absorb * 0.65, 0.40, 0.94)
	elif near.roof > 0.25 or near.walls > 0.5:
		room = "Shelter"
		reflect = 0.21 + 0.13 * near.roof + 0.19 * near.walls
	elif near.wood > 0.21 or scatter > 0.22:
		room = "Trees"
		reflect = 0.13 + 0.12 * near.wood + 0.20 * scatter
	else:
		room = "Open"
		reflect = 0.07 + 0.19 * scatter + 0.05 * near.sea
	var profile: Dictionary = rooms[room]
	var tail: AudioEffectReverb = profile.tail
	tail.room_size = clampf(ROOMS[room][4] + (span / SoundPaths.HORIZON - 0.5) * 0.10, 0.2, 0.88)
	tail.damping = clampf(ROOMS[room][5] + absorb + 0.08 * main.mod.sky.rain, 0.2, 0.92)
	fire_tail.room_size = tail.room_size
	fire_tail.damping = tail.damping
	balance = lerpf(balance, space.balance, 0.55)
	profile.pan.pan = 0.42 * balance

func silence(mute: bool) -> void:
	for r: Dictionary in rooms.values(): AudioServer.set_bus_mute(AudioServer.get_bus_index(r.bus), mute)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(fire_bus), mute)
	balance = 0.0

class Voice:
	var left: AudioStreamPlayer
	var right: AudioStreamPlayer
	var bounce: AudioStreamPlayer
	var left_filter := AudioEffectLowPassFilter.new()
	var right_filter := AudioEffectLowPassFilter.new()
	var at := Vector2.ZERO
	var actor := 0
	var radius := 1200.0
	var reference := 160.0
	var gain := 1.0
	var speed := 1.0
	var region := -1
	var pan := 0.0
	var distance := 0.0
	var blocked := 0.0
	var target := 0.0
	var probe_in := 0.0
	var motion := 1.0
	var priority := 0.0
	var follow := false
	var ambient := false

	func stop() -> void:
		left.stop()
		right.stop()
		bounce.stop()

	func play(stream: AudioStream, start: float) -> void:
		left.stream = stream
		right.stream = stream
		bounce.stream = stream
		# A lateral onset reaches the nearer ear first. Use a fraction of a millisecond
		# of the mono clip's attack instead of a separate large delay line per voice.
		var lead := pan * EAR_TIME * speed
		AudioServer.lock()
		left.play(start + maxf(0.0, -lead))
		right.play(start + maxf(0.0, lead))
		bounce.play(start)
		AudioServer.unlock()

func _player(parent: Node, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	parent.add_child(p)
	return p

func voice(parent: Node, index: int, ambient := false) -> Voice:
	var v := Voice.new()
	var label := ("Fire " if ambient else "Voice ") + str(index)
	var output := "Island Ambience" if ambient else "Island Sound"
	v.ambient = ambient
	v.left = _player(parent, _bus(label + " L", output + " L", [v.left_filter]))
	v.right = _player(parent, _bus(label + " R", output + " R", [v.right_filter]))
	v.bounce = _player(parent, fire_bus if ambient else rooms.Open.bus)
	return v

## Zero dt sets the first sample's parameters. Recheck the expensive geometry at a
## lower cadence, while direction, distance and velocity track movement every frame.
func update(v: Voice, main: Node2D, ear: Vector2, dt: float) -> void:
	if v.follow:
		v.at = ear
	elif v.actor != 0:
		var a: Actor = main.actors.get(v.actor)
		if a != null: v.at = a.position
	var delta := v.at - ear
	if main.get("view"): delta = main.view.to_screen(delta)      # right is right on the screen
	var d := delta.length()
	if dt > 0.0 and d > v.radius:
		v.stop()
		return
	v.probe_in -= dt
	if dt == 0.0 or v.probe_in <= 0.0:
		v.target = paths.obstruction(main, ear, v.at)
		v.probe_in = 0.135
	var mix := 1.0 if dt == 0.0 else 1.0 - exp(-24.0 * dt)
	v.blocked = lerpf(v.blocked, v.target, mix)
	var bearing := delta.x / sqrt(d * d + 19.0 * 19.0)
	var previous := v.pan
	v.pan = lerpf(v.pan, bearing * (1.0 - 0.40 * v.blocked), mix)
	var approach := 0.0 if dt == 0.0 else clampf((v.distance - d) / dt, -360.0, 360.0)
	v.motion = lerpf(v.motion, SPEED / (SPEED - approach), mix)
	v.distance = d
	# Rounded near field, inverse distance beyond the reference radius, silent edge.
	var power := v.gain / sqrt(1.0 + pow(d / v.reference, 2.0))
	power *= 1.0 - smoothstep(0.70 * v.radius, v.radius, d)
	var direct := power * db_to_linear(-16.0 * v.blocked)
	var behind := maxf(0.0, delta.y / maxf(d, 22.0))
	var cutoff := 18000.0 / (1.0 + d / 970.0) * exp(-3.35 * v.blocked - 0.58 * behind)
	var pitch := v.speed * v.motion
	if v.region >= 0:
		var part := v.left.get_playback_position() / maxf(0.01, v.left.stream.get_length()) if dt > 0.0 and v.left.stream else 0.0
		pitch *= SoundBank.accent(v.region, part)
	# Let the relative arrival time follow movement without seeking either stream.
	var drift := 0.0 if dt == 0.0 else clampf((v.pan - previous) * EAR_TIME / dt, -0.012, 0.012)
	v.left.pitch_scale = pitch * (1.0 - drift * 0.5)
	v.right.pitch_scale = pitch * (1.0 + drift * 0.5)
	v.left_filter.cutoff_hz = maxf(380.0, cutoff / (1.0 + 1.65 * maxf(v.pan, 0.0)))
	v.right_filter.cutoff_hz = maxf(380.0, cutoff / (1.0 + 1.65 * maxf(-v.pan, 0.0)))
	# Hard panners sum the two identical channels of each mono player.
	v.left.volume_linear = 0.30 * direct * sqrt(1.0 - 0.82 * v.pan)
	v.right.volume_linear = 0.30 * direct * sqrt(1.0 + 0.82 * v.pan)
	var bus: StringName = fire_bus if v.ambient else rooms[room].bus
	if v.bounce.bus != bus: v.bounce.bus = bus
	v.bounce.pitch_scale = pitch
	var diffuse := 0.6 * power * reflect * (1.0 + minf(1.0, d / 500.0) * 0.55)
	v.bounce.volume_linear = diffuse * db_to_linear(-6.0 * v.blocked)
