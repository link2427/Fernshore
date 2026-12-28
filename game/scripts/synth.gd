class_name Synth extends RefCounted
## Recipes for every sound, as plain numbers. Runs on a spare processor core; touches nothing of the game.

const RATE := 22050
const VARIANTS := {"step_grass": 4, "step_leaves": 4, "step_sand": 4, "step_stone": 4, "step_water": 4, "step_snow": 4, "chop": 3, "stone": 3, "hit": 3, "eat": 2, "leaves": 3, "hurt": 3, "splash": 2, "hammer": 2, "swing": 2, "thunder": 2, "dig": 2}
const ONCE := ["click", "hover", "open", "step_grass", "step_leaves", "step_sand", "step_stone", "step_water", "step_snow", "swing", "leaves", "chop", "stone", "hit", "bite", "eat", "drink", "craft", "hurt", "splash", "hammer", "bow", "door", "ignite", "fall", "crack", "thump",
	"heart", "dig", "thunder", "drip", "bird0", "bird1", "bird2", "bird3", "owl", "frog", "gull", "pluck", "pad", "drum", "bell", "howl", "bubble", "fail"]
const LOOPS := ["fire", "wind", "rain", "river", "waves", "crickets", "insects", "cave", "leaves_loop"]
const LEVEL := {"call": -8.0, "roar": -3.0, "growl": -9.0, "die": -7.0, "howl": -5.0, "click": -9.0, "hover": -20.0, "open": -11.0, "step": -13.0, "swing": -12.0, "heart": -5.0, "hurt": -5.0, "bird0": -8.0, "bird1": -8.0, "bird2": -8.0, "bird3": -8.0, "leaves": -7.0, "craft": -5.0, "chop": -3.0}

static func wav(a: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(a.size() * 2)
	for i in a.size(): b.encode_s16(i * 2, int(clampf(a[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = a.size()
	return w

static func silence(s: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(s * RATE))
	return a

## As loud as it may be
static func even(a: PackedFloat32Array, most := 0.85) -> PackedFloat32Array:
	var top := 0.0001
	for v in a: top = maxf(top, absf(v))
	var k := most / top
	for i in a.size(): a[i] *= k
	return a

## Rustling: noise between two pitches that starts at `at` and dies away. attack and decay in seconds
static func rustle(a: PackedFloat32Array, r: RandomNumberGenerator, at: float, attack: float, decay: float, low: float, high: float, loud: float) -> void:
	var l1 := 0.0
	var l2 := 0.0
	var kh := 1.0 - exp(-TAU * high / RATE)
	var kl := 1.0 - exp(-TAU * low / RATE)
	var from := int(at * RATE)
	var n := mini(a.size() - from, int((attack + decay * 5.0) * RATE))
	for i in n:
		var t := float(i) / RATE
		var e := t / attack if t < attack else exp(-(t - attack) / decay)
		l1 += (r.randf_range(-1.0, 1.0) - l1) * kh
		l2 += (l1 - l2) * kl
		a[from + i] += (l1 - l2) * e * loud * 2.0

## A struck thing: a few tones that die away, each [pitch, loudness, seconds]
static func ring(a: PackedFloat32Array, at: float, tones: Array, bend := 0.0) -> void:
	var from := int(at * RATE)
	for t: Array in tones:
		var p := 0.0
		for i in mini(a.size() - from, int(t[2] * 6.0 * RATE)):
			var s := float(i) / RATE
			p += TAU * t[0] * (1.0 + bend * exp(-s * 40.0)) / RATE
			a[from + i] += sin(p) * t[1] * exp(-s / t[2]) * minf(1.0, s * 900.0)

## A whistle: pitch and loudness go through the points [seconds, pitch, loudness]
static func whistle(a: PackedFloat32Array, points: Array, wave := 0.0, wave_speed := 30.0, rich := 0.15) -> void:
	var p := 0.0
	for k in points.size() - 1:
		var x: Array = points[k]
		var y: Array = points[k + 1]
		var from := int(x[0] * RATE)
		var n := int((y[0] - x[0]) * RATE)
		for i in n:
			if from + i >= a.size(): return
			var t := float(i) / n
			var s := float(from + i) / RATE
			p += TAU * lerpf(x[1], y[1], t) * (1.0 + wave * sin(s * TAU * wave_speed)) / RATE
			a[from + i] += (sin(p) + rich * sin(p * 2.0)) * lerpf(x[2], y[2], t)

static func once(name: String, variant: int) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(name) + variant * 77
	var a := silence(0.4)
	match name:
		"click":
			a = silence(0.09)
			ring(a, 0.0, [[620.0, 0.5, 0.012], [1240.0, 0.25, 0.008]])
			rustle(a, r, 0.0, 0.001, 0.004, 900.0, 5000.0, 0.4)
		"hover":
			a = silence(0.05)
			ring(a, 0.0, [[900.0, 0.4, 0.007]])
		"open":
			a = silence(0.3)
			rustle(a, r, 0.0, 0.05, 0.05, 500.0, 3200.0, 0.8)
			ring(a, 0.02, [[330.0, 0.16, 0.05], [495.0, 0.10, 0.05]])
		"fail":
			a = silence(0.3)
			ring(a, 0.0, [[190.0, 0.5, 0.05]])
			ring(a, 0.10, [[150.0, 0.5, 0.06]])
		"step_grass":
			rustle(a, r, 0.0, 0.012, 0.035, 500.0, 3600.0, 0.6)
			rustle(a, r, 0.05, 0.02, 0.03, 900.0, 5200.0, 0.35)
			ring(a, 0.0, [[78.0 + variant * 6.0, 0.35, 0.03]], 0.6)
		"step_leaves":
			for i in 5: rustle(a, r, r.randf_range(0.0, 0.11), 0.002, r.randf_range(0.006, 0.02), 1400.0, 7000.0, r.randf_range(0.4, 0.9))
			ring(a, 0.0, [[72.0, 0.35, 0.03]], 0.5)
		"step_sand":
			rustle(a, r, 0.0, 0.03, 0.05, 700.0, 4200.0, 0.7)
			ring(a, 0.0, [[62.0, 0.20, 0.03]], 0.4)
		"step_stone":
			ring(a, 0.0, [[210.0 + variant * 25.0, 0.4, 0.014], [480.0, 0.25, 0.010]], 0.4)
			rustle(a, r, 0.0, 0.001, 0.012, 800.0, 5000.0, 0.7)
			rustle(a, r, 0.06, 0.004, 0.012, 1500.0, 6000.0, 0.25)
		"step_water":
			rustle(a, r, 0.0, 0.015, 0.07, 350.0, 2400.0, 0.8)
			for i in 4: whistle(a, [[0.05 + i * 0.05, 420.0 + r.randf() * 500.0, 0.0], [0.06 + i * 0.05, 700.0 + r.randf() * 500.0, 0.16], [0.09 + i * 0.05, 1200.0, 0.0]])
		"step_snow":
			for i in 9: rustle(a, r, i * 0.013 + r.randf() * 0.01, 0.003, 0.010, 600.0, 2600.0, r.randf_range(0.4, 0.9))
		"swing": rustle(a, r, 0.0, 0.09, 0.05, 350.0 + variant * 120.0, 1500.0, 0.9)
		"leaves": for i in 9: rustle(a, r, r.randf_range(0.0, 0.2), 0.006, r.randf_range(0.01, 0.035), 1100.0, 6500.0, r.randf_range(0.3, 0.8))
		"chop":
			a = silence(0.5)
			ring(a, 0.0, [[165.0 + variant * 14.0, 0.7, 0.045], [410.0, 0.5, 0.022], [870.0, 0.25, 0.012]], 0.35)
			rustle(a, r, 0.0, 0.001, 0.018, 500.0, 5000.0, 1.2)
			for i in 3: rustle(a, r, 0.08 + i * 0.05, 0.002, 0.008, 1500.0, 6000.0, 0.25)
		"stone":
			a = silence(0.5)
			ring(a, 0.0, [[1180.0 + variant * 140.0, 0.4, 0.03], [2230.0, 0.3, 0.02], [3410.0, 0.2, 0.014], [260.0, 0.5, 0.02]])
			rustle(a, r, 0.0, 0.001, 0.012, 1000.0, 8000.0, 1.2)
			for i in 5: ring(a, 0.09 + r.randf() * 0.2, [[r.randf_range(700, 1700), 0.10, 0.01]])
		"hit":
			ring(a, 0.0, [[95.0 + variant * 9.0, 1.0, 0.05]], 1.2)
			rustle(a, r, 0.0, 0.001, 0.025, 200.0, 1800.0, 1.2)
			rustle(a, r, 0.02, 0.01, 0.03, 700.0, 3000.0, 0.3)
		"bite":
			ring(a, 0.0, [[130.0, 0.7, 0.03]], 0.8)
			for i in 4: rustle(a, r, i * 0.022, 0.001, 0.010, 900.0, 5000.0, 1.0 - i * 0.18)
			rustle(a, r, 0.10, 0.03, 0.05, 250.0, 1300.0, 0.6)
		"eat":
			a = silence(0.75)
			for k in 3: for i in 6: rustle(a, r, k * 0.22 + r.randf() * 0.09, 0.002, 0.012, 600.0, 3800.0, r.randf_range(0.3, 0.8))
		"drink":
			a = silence(0.9)
			for i in 3: whistle(a, [[i * 0.27, 240.0, 0.0], [i * 0.27 + 0.05, 420.0, 0.5], [i * 0.27 + 0.13, 190.0, 0.0]], 0.05, 22.0)
			rustle(a, r, 0.0, 0.1, 0.12, 600.0, 2800.0, 0.3)
		"craft":
			a = silence(0.8)
			for i in 3: ring(a, i * 0.17, [[320.0 + i * 40.0, 0.5, 0.03], [760.0, 0.25, 0.015]], 0.3)
			for i in 3: rustle(a, r, i * 0.17, 0.001, 0.02, 700.0, 5000.0, 0.7)
			rustle(a, r, 0.5, 0.05, 0.04, 900.0, 4000.0, 0.4)
		"hurt":
			a = silence(0.35)
			_throat(a, r, 0.0, 0.26, [[0.0, 185.0 + variant * 22.0], [0.3, 205.0 + variant * 18.0], [1.0, 125.0]], 620.0, 1150.0, 0.25, 0.0)
		"splash":
			a = silence(0.8)
			rustle(a, r, 0.0, 0.02, 0.12, 300.0, 3800.0, 1.0)
			for i in 8: whistle(a, [[0.1 + r.randf() * 0.5, 500.0, 0.0], [0.62, 900.0 + r.randf() * 600.0, 0.10], [0.66, 1500.0, 0.0]])
		"hammer":
			a = silence(0.5)
			ring(a, 0.0, [[230.0 + variant * 30.0, 0.7, 0.03], [640.0, 0.5, 0.03], [1520.0, 0.25, 0.02]], 0.3)
			rustle(a, r, 0.0, 0.001, 0.01, 1000.0, 7000.0, 1.0)
		"bow":
			a = silence(0.5)
			ring(a, 0.0, [[118.0, 0.8, 0.07], [236.0, 0.4, 0.05], [355.0, 0.25, 0.035]], 0.5)
			rustle(a, r, 0.01, 0.03, 0.09, 900.0, 4500.0, 0.6)
		"door":
			a = silence(0.9)
			for i in 26: ring(a, i * 0.02 + r.randf() * 0.008, [[r.randf_range(260, 420), 0.18, 0.008], [r.randf_range(700, 900), 0.10, 0.006]])
			ring(a, 0.62, [[110.0, 0.9, 0.05], [240.0, 0.4, 0.03]], 0.5)
		"ignite":
			a = silence(1.1)
			rustle(a, r, 0.0, 0.18, 0.22, 150.0, 1600.0, 1.0)
			for i in 9: rustle(a, r, 0.1 + r.randf() * 0.8, 0.001, 0.004, 1500.0, 7000.0, 0.8)
		"fall":
			a = silence(2.2)
			for i in 30: ring(a, pow(r.randf(), 0.7) * 0.9, [[r.randf_range(180, 520), 0.25, 0.012]])
			rustle(a, r, 0.4, 0.5, 0.25, 500.0, 4200.0, 0.8)
			ring(a, 1.05, [[52.0, 1.3, 0.16], [88.0, 0.8, 0.09]], 0.8)
			rustle(a, r, 1.05, 0.005, 0.12, 100.0, 1500.0, 1.1)
		"crack":
			ring(a, 0.0, [[540.0, 0.7, 0.012], [1330.0, 0.5, 0.008]], 0.5)
			for i in 4: rustle(a, r, i * 0.018, 0.001, 0.006, 900.0, 7000.0, 1.0 - i * 0.2)
		"thump":
			a = silence(0.7)
			ring(a, 0.0, [[44.0, 1.0, 0.11], [71.0, 0.5, 0.06]], 0.9)
			rustle(a, r, 0.0, 0.004, 0.05, 60.0, 500.0, 0.8)
		"heart":
			a = silence(0.5)
			ring(a, 0.0, [[54.0, 1.0, 0.05]], 0.8)
			ring(a, 0.21, [[47.0, 0.7, 0.05]], 0.8)
		"dig":
			a = silence(0.6)
			rustle(a, r, 0.0, 0.02, 0.06, 400.0, 3500.0, 1.0)
			rustle(a, r, 0.24, 0.08, 0.06, 300.0, 2400.0, 0.7)
			ring(a, 0.0, [[90.0, 0.4, 0.03]], 0.5)
		"thunder":
			a = silence(4.5)
			for i in 11: rustle(a, r, pow(r.randf(), 1.6) * 2.2, 0.01 + r.randf() * 0.1, r.randf_range(0.15, 0.5), 25.0, r.randf_range(120, 420), r.randf_range(0.6, 1.6))
			if variant == 0: rustle(a, r, 0.0, 0.002, 0.06, 300.0, 5000.0, 0.9)
		"drip":
			a = silence(0.5)
			whistle(a, [[0.0, 1250.0, 0.0], [0.004, 1300.0, 0.6], [0.05, 2100.0, 0.0]])
			whistle(a, [[0.16, 1180.0, 0.0], [0.165, 1300.0, 0.18], [0.21, 1900.0, 0.0]])
		"bird0": for i in 4 + r.randi() % 3: whistle(a if i > 0 else _long(a, 1.2), [[i * 0.15, 3300.0, 0.0], [i * 0.15 + 0.02, 4100.0, 0.5], [i * 0.15 + 0.08, 2900.0, 0.0]])
		"bird1":
			a = silence(1.5)
			whistle(a, [[0.0, 2400.0, 0.0], [0.05, 2450.0, 0.5], [0.4, 2350.0, 0.4], [0.45, 2300.0, 0.0]])
			whistle(a, [[0.55, 3000.0, 0.0], [0.6, 3050.0, 0.5], [1.1, 2550.0, 0.3], [1.3, 2500.0, 0.0]], 0.03, 24.0)
		"bird2":
			a = silence(1.4)
			whistle(a, [[0.0, 2700.0, 0.0], [0.05, 2800.0, 0.4], [1.0, 3500.0, 0.5], [1.2, 3300.0, 0.0]], 0.12, 19.0)
		"bird3":
			a = silence(1.1)
			for i in 2: whistle(a, [[i * 0.42, 1750.0, 0.0], [i * 0.42 + 0.03, 1900.0, 0.6], [i * 0.42 + 0.16, 1900.0, 0.5], [i * 0.42 + 0.20, 1450.0, 0.5], [i * 0.42 + 0.34, 1400.0, 0.0]], 0.0, 30.0, 0.3)
		"owl":
			a = silence(2.4)
			for k: Array in [[0.0, 0.22], [0.45, 0.14], [0.70, 0.70]]: whistle(a, [[k[0], 340.0, 0.0], [k[0] + 0.05, 370.0, 0.6], [k[0] + k[1], 350.0, 0.5], [k[0] + k[1] + 0.12, 320.0, 0.0]], 0.015, 7.0, 0.1)
		"frog":
			a = silence(0.9)
			for k in 2: for i in 9: ring(a, k * 0.4 + i * 0.026, [[190.0 + i * 6.0, 0.6, 0.012], [980.0, 0.35, 0.007]])
		"gull":
			a = silence(1.5)
			for i in 3: whistle(a, [[i * 0.42, 1100.0, 0.0], [i * 0.42 + 0.06, 1750.0, 0.5], [i * 0.42 + 0.28, 1250.0, 0.35], [i * 0.42 + 0.36, 1000.0, 0.0]], 0.05, 52.0, 0.7)
		"howl":
			a = silence(3.0)
			whistle(a, [[0.0, 260.0, 0.0], [0.4, 420.0, 0.5], [1.8, 450.0, 0.5], [2.8, 300.0, 0.0]], 0.012, 5.0, 0.5)
		"bubble":
			a = silence(0.7)
			for i in 7: whistle(a, [[i * 0.08, 260.0, 0.0], [i * 0.08 + 0.02, 380.0, 0.4], [i * 0.08 + 0.06, 700.0, 0.0]])
		"pluck": a = _string(r, 220.0, 3.2)
		"pad":
			a = silence(6.0)
			for v: Array in [[220.0, 0.5], [220.9, 0.4], [330.0, 0.3], [329.2, 0.2], [440.5, 0.16]]:
				var p := r.randf() * TAU
				for i in a.size():
					var s := float(i) / RATE
					p += TAU * v[0] / RATE
					a[i] += (sin(p) + 0.18 * sin(p * 2.0) + 0.06 * sin(p * 3.0)) * v[1] * smoothstep(0.0, 1.8, s) * (1.0 - smoothstep(3.4, 6.0, s))
		"drum":
			a = silence(0.9)
			ring(a, 0.0, [[110.0, 1.0, 0.12], [176.0, 0.4, 0.05]], 0.8)
			rustle(a, r, 0.0, 0.001, 0.02, 200.0, 1500.0, 0.6)
		"bell":
			a = silence(2.0)
			ring(a, 0.0, [[660.0, 0.5, 0.4], [1326.0, 0.25, 0.3], [1990.0, 0.12, 0.2]])
	return even(a)

static func _long(a: PackedFloat32Array, s: float) -> PackedFloat32Array:
	a.resize(int(s * RATE))
	return a

## A plucked string
static func _string(r: RandomNumberGenerator, pitch: float, s: float) -> PackedFloat32Array:
	var a := silence(s)
	var n := int(RATE / pitch)
	var line := PackedFloat32Array()
	line.resize(n)
	var soft := 0.0
	for i in n:
		soft = lerpf(soft, r.randf_range(-1.0, 1.0), 0.45)
		line[i] = soft
	for i in a.size():
		var k := i % n
		var v := line[k]
		line[k] = (v + line[(k + 1) % n]) * 0.4985
		a[i] = v * minf(1.0, i / 60.0)
	for i in 4000: a[a.size() - 1 - i] *= i / 4000.0
	return a

## A voice: pulses from a throat through two hollows (f1, f2). line: [part of the time, pitch], rough: how much it rasps, purr: beats a second
static func _throat(a: PackedFloat32Array, r: RandomNumberGenerator, at: float, long: float, line: Array, f1: float, f2: float, rough: float, purr: float, loud := 1.0) -> void:
	var n := int(long * RATE)
	var from := int(at * RATE)
	var phase := 0.0
	var y1 := [0.0, 0.0]
	var y2 := [0.0, 0.0]
	var r1 := 0.985
	var r2 := 0.978
	var a1 := 2.0 * r1 * cos(TAU * f1 / RATE)
	var a2 := 2.0 * r2 * cos(TAU * f2 / RATE)
	var jitter := 0.0
	var seg := 0
	for i in n:
		if from + i >= a.size(): return
		var t := float(i) / n
		while seg < line.size() - 2 and t > line[seg + 1][0]: seg += 1
		var pitch := lerpf(line[seg][1], line[seg + 1][1], clampf((t - line[seg][0]) / maxf(0.001, line[seg + 1][0] - line[seg][0]), 0.0, 1.0))
		jitter = lerpf(jitter, r.randf_range(-1.0, 1.0), 0.02)
		phase = fmod(phase + pitch * (1.0 + jitter * rough * 1.6) / RATE, 1.0)
		var src := (1.0 - 2.0 * phase) * (1.0 - phase) + r.randf_range(-1.0, 1.0) * (0.06 + rough * 0.55)
		if purr > 0.0: src *= 0.35 + 0.65 * absf(sin(PI * purr * i / RATE))
		var o1: float = src + a1 * y1[0] - r1 * r1 * y1[1]
		y1[1] = y1[0]
		y1[0] = o1
		var o2: float = src + a2 * y2[0] - r2 * r2 * y2[1]
		y2[1] = y2[0]
		y2[0] = o2
		var e := minf(1.0, t * 9.0) * minf(1.0, (1.0 - t) * 3.5)
		a[from + i] += (o1 * 0.05 + o2 * 0.035 + src * 0.12) * e * loud

## The voice of any species. Its size gives the pitch, its name everything else, so each has one of its own and always the same
static func creature(who: String, what: String, wide: float, variant: int) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(who)
	var size := wide if wide > 0.0 else 3.0 + r.randf() * 3.0
	if "king" in who or "giant" in who or "old" in who: size *= 1.35
	var small := size < 2.2
	var base := clampf(520.0 / pow(size, 1.25), 52.0, 900.0) * r.randf_range(0.8, 1.25)
	var f1 := clampf(1500.0 / sqrt(size) * r.randf_range(0.6, 1.1), 180.0, 2400.0)
	var f2 := f1 * r.randf_range(1.7, 2.9)
	var rough := r.randf_range(0.05, 0.35)
	var purr := r.randf_range(14.0, 34.0) if r.randf() < 0.5 else 0.0
	var shape := r.randi() % 5
	var times := 1 + r.randi() % (4 if small else 3)
	var long := clampf(0.22 + size * 0.11, 0.15, 1.6) * r.randf_range(0.7, 1.3)
	r.seed = hash(who + what) + variant * 13
	var k := r.randf_range(0.93, 1.07)
	base *= k
	var a: PackedFloat32Array
	match what:
		"call":
			a = silence(times * (long + 0.12) + 0.3)
			for i in times:
				var line: Array = [[[0.0, 0.8], [0.3, 1.25], [1.0, 0.95]], [[0.0, 1.3], [1.0, 0.7]], [[0.0, 0.8], [0.7, 0.9], [1.0, 1.7]], [[0.0, 1.0], [0.25, 1.5], [0.5, 1.0], [0.75, 1.4], [1.0, 0.9]], [[0.0, 1.0], [0.5, 1.03], [1.0, 1.0]]][shape]
				_throat(a, r, i * (long + 0.12), long * (1.0 if i < times - 1 else 1.3), line.map(func(p: Array) -> Array: return [p[0], p[1] * base]), f1, f2, rough, purr if shape != 4 else 0.0)
		"roar":
			var l := clampf(long * 2.2, 0.8, 3.4)
			a = silence(l + 0.4)
			_throat(a, r, 0.0, l, [[0.0, base * 0.7], [0.18, base * 1.35], [0.6, base * 1.1], [1.0, base * 0.5]], f1 * 0.8, f2 * 0.8, rough + 0.40, 0.0)
			_throat(a, r, 0.02, l, [[0.0, base * 0.35], [0.2, base * 0.62], [1.0, base * 0.26]], f1 * 0.4, f1, rough + 0.5, 21.0, 0.9)
			rustle(a, r, 0.05, l * 0.2, l * 0.25, 80.0, 900.0, 0.4)
		"growl":
			a = silence(1.5)
			_throat(a, r, 0.0, 1.4, [[0.0, base * 0.42], [0.4, base * 0.50], [1.0, base * 0.36]], f1 * 0.45, f1 * 0.95, rough + 0.35, 26.0)
		"die":
			a = silence(long * 2.4 + 0.3)
			_throat(a, r, 0.0, long * 2.3, [[0.0, base * 1.5], [0.2, base * 1.2], [1.0, base * 0.35]], f1 * 0.8, f2 * 0.7, rough + 0.25, 0.0)
		_:
			a = silence(long * 0.8 + 0.2)
			_throat(a, r, 0.0, long * 0.7, [[0.0, base * 1.5], [0.25, base * 1.9], [1.0, base * 0.9]], f1, f2, rough + 0.25, 0.0)
	even(a, 1.3)
	var slow := 0.0
	for i in a.size():      # what lies too deep for a loudspeaker is taken out
		slow += (a[i] - slow) * 0.018
		a[i] = tanh(a[i] - slow)
	return even(a, 0.9)

## Sounds without an end. The last second is laid over the first, so nothing is heard where they meet
static func around(name: String) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(name)
	var long := {"wind": 9.0, "waves": 10.0, "fire": 5.0, "cave": 8.0}.get(name, 5.0) as float
	var a := silence(long + 1.0)
	match name:
		"wind": _air(a, r, 90.0, 520.0, func(s: float) -> float: return 0.55 + 0.30 * sin(s * TAU / 9.0 * 2.0) + 0.15 * sin(s * TAU / 9.0 * 5.0 + 1.0))
		"leaves_loop": _air(a, r, 1600.0, 6000.0, func(s: float) -> float: return 0.5 + 0.35 * sin(s * TAU / 5.0 * 2.0) + 0.15 * sin(s * TAU / 5.0 * 7.0))
		"rain":
			_air(a, r, 900.0, 7000.0, func(_s: float) -> float: return 0.5)
			for i in 420: rustle(a, r, r.randf() * (long + 0.9), 0.001, 0.004, 1200.0, 6000.0, r.randf_range(0.2, 0.7))
		"river":
			_air(a, r, 250.0, 1500.0, func(_s: float) -> float: return 0.6)
			for i in 90:
				var t := r.randf() * (long + 0.8)
				var f := r.randf_range(350, 900)
				whistle(a, [[t, f, 0.0], [t + 0.02, f * 1.3, 0.09], [t + 0.07, f * 1.9, 0.0]])
		"waves": _air(a, r, 120.0, 2200.0, func(s: float) -> float: return 0.12 + 0.88 * pow(maxf(0.0, sin(s * TAU / 10.0 * 2.0)), 3.0) * (0.8 + 0.2 * sin(s * TAU / 10.0)))
		"fire":
			_air(a, r, 60.0, 420.0, func(s: float) -> float: return 0.40 + 0.12 * sin(s * TAU / 5.0 * 3.0))
			for i in 46: rustle(a, r, pow(r.randf(), 1.0) * (long + 0.9), 0.0006, r.randf_range(0.001, 0.006), 1200.0, 8000.0, r.randf_range(0.5, 2.2))
		"crickets":
			for v in 4:
				var f := 3900.0 + v * 330.0
				var gap := [0.5, 0.625, 0.4167, 1.0][v] as float
				var t := v * 0.09
				while t < long + 0.8:
					for i in 3: whistle(a, [[t + i * 0.034, f, 0.0], [t + i * 0.034 + 0.008, f, 0.25 - v * 0.04], [t + i * 0.034 + 0.024, f, 0.0]], 0.0, 1.0, 0.0)
					t += gap
		"insects":
			for v in 3:
				var p := 0.0
				var f := 4700.0 + v * 610.0
				for i in a.size():
					var s := float(i) / RATE
					p += TAU * f / RATE
					a[i] += sin(p) * (0.5 + 0.5 * sin(s * TAU * (44.0 + v * 7.0))) * (0.5 + 0.5 * sin(s * TAU / 5.0 * (1 + v) + v * 2.0)) * 0.3
		"cave":
			_air(a, r, 40.0, 190.0, func(s: float) -> float: return 0.7 + 0.3 * sin(s * TAU / 8.0))
			var p := 0.0
			for i in a.size():
				p += TAU * 55.0 / RATE
				a[i] += sin(p) * 0.05
	var n := int(long * RATE)
	for i in RATE:
		var t := float(i) / RATE
		a[i] = a[i] * sqrt(t) + a[n + i] * sqrt(1.0 - t)
	a.resize(n)
	return even(a, 0.7)

static func _air(a: PackedFloat32Array, r: RandomNumberGenerator, low: float, high: float, loud: Callable) -> void:
	var l1 := 0.0
	var l2 := 0.0
	var l3 := 0.0
	var kh := 1.0 - exp(-TAU * high / RATE)
	var kl := 1.0 - exp(-TAU * low / RATE)
	var e := 0.0
	for i in a.size():
		if i % 64 == 0: e = loud.call(float(i) / RATE)
		l1 += (r.randf_range(-1.0, 1.0) - l1) * kh
		l2 += (l1 - l2) * kh
		l3 += (l2 - l3) * kl
		a[i] += (l2 - l3) * e * 2.5
