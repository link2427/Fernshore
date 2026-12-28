extends "res://art/bake/bake.gd"
## Makes the pictures of the animals.  godot --path game res://art/bake/beasts.tscn -- look [name]   (one picture to judge them by, in user://)
##                                     godot --path game res://art/bake/beasts.tscn -- bake [name]
## NAME.png has the usual 13 frames; NAME_more.png has three poses: resting, threatening, head down to feed or drink.

const REST := 13
const THREAT := 14
const FEED := 15
## kind in beasts.gdshader (0: the two in sculpt.gdshader), pixels for a frame, width of the picture in sculpture units, ground point
const ALL := {
	"thornwall": [1, 256, 4.5, 0.62], "longshade": [2, 448, 5.6, 0.68], "tidejaw": [3, 256, 4.5, 0.58], "palecrest": [4, 208, 3.7, 0.66],
	"gloomfang": [5, 200, 3.3, 0.64], "skyrake": [6, 224, 4.0, 0.62], "nestrobber": [7, 128, 3.0, 0.68], "mirehorn": [8, 256, 4.2, 0.62],
	"bellower": [9, 256, 4.3, 0.64], "rotback": [10, 208, 3.4, 0.64], "ashstrider": [11, 224, 3.7, 0.72], "old_king": [12, 384, 4.0, 0.66],
	"nest": [13], "fernback": [0, 208, 3.9, 0.62], "duskrunner": [0, 208, 3.7, 0.66],
}
const WIDER := 1.6
var kind_now := -1

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	rect.material = mat
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(rect)
	add_child(view)
	var a := OS.get_cmdline_user_args()
	var names: Array = ALL.keys() if a.size() < 2 else [a[1]] if ALL[a[1]].size() > 1 and a[1] != "nest" else []
	for n: String in names:
		if n == "nest": continue
		await use(n)
		if a[0] == "bake": await bake(n)
		else: await look(n)
	if a[0] == "bake" and (a.size() == 1 or a[1] == "nest"): await nests()
	get_tree().quit()

func nests() -> void:
	await use("nest")
	for k: Array in [["nest0", 0.0], ["nest1", 1.0], ["nest2", 2.0], ["nest3", 3.0], ["nest_egg", 10.0], ["nest_bundle", 11.0]]:
		for l in 3:
			var p := {"open": 0.0, "show": k[1], "lie": 0.0, "yaw": 0.4, "layer": l, "cell": 2.1 * (WIDER if l == 2 else 1.0), "foot": 0.62}
			var im := await take(Vector2i.ONE * [128, 64, 72][l], p)
			im.save_png("res://art/%s%s.png" % [k[0], ["", "_n", "_shadow"][l]])
	print("nests")

func use(n: String) -> void:
	var k: int = ALL[n][0]
	if k == kind_now: return
	kind_now = k
	if k == 0: mat.shader = load("res://art/bake/sculpt.gdshader")
	else:
		var s := Shader.new()
		s.code = (load("res://art/bake/beasts.gdshader") as Shader).code.replace("#define KIND 1\n", "#define KIND %d\n" % k)
		mat.shader = s
	await take(Vector2i(8, 8), {})

func pose_of(n: String, f: int) -> Dictionary:
	var p: Dictionary = plain() if ALL[n][0] == 0 else {"open": 0.0, "show": 0.0, "lie": 0.0, "mid": 0.55}
	p.merge(call(n, f), true)
	p.cell = ALL[n][2]
	p.foot = ALL[n][3]
	return p

func frames(file: String, n: String, list: Array, size: int, layer: int, wide := 1.0) -> void:
	var out := Image.create(size * list.size(), size * DIRS, false, Image.FORMAT_RGBA8)
	for d in DIRS:
		for i in list.size():
			var p := pose_of(n, list[i])
			p.yaw = d * PI / 4.0 - PI / 2.0
			p.layer = layer
			p.cell *= wide
			var im := await take(Vector2i(size, size), p)
			im.convert(Image.FORMAT_RGBA8)
			out.blit_rect(im, Rect2i(0, 0, size, size), Vector2i(i * size, d * size))
	out.save_png("res://art/" + file + ".png")

func bake(n: String) -> void:
	var size: int = ALL[n][1]
	for part: Array in [["", range(13)], ["_more", [REST, THREAT, FEED]]]:
		if part[0] == "" and ALL[n][0] == 0: continue      # bake.gd made those
		await frames(n + part[0], n, part[1], size, 0)
		await frames(n + part[0] + "_n", n, part[1], size / 2, 1)
		await frames(n + part[0] + "_shadow", n, part[1], maxi(72, size * 3 / 8), 2, WIDER)
	print(n)

func look(n: String) -> void:
	var s := 380
	var list := [[0, PI / 2], [3, 0.7], [10, PI / 2], [THREAT, 0.6], [0, 0.0], [6, 2.5], [REST, 0.9], [12, 0.7], [FEED, PI / 2], [2, PI]]
	var out := Image.create(s * 5, s * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.32, 0.38, 0.22))
	for i in list.size():
		var p := pose_of(n, list[i][0])
		p.yaw = list[i][1]
		for l: int in [2, 0]:
			p.layer = l
			var im := await take(Vector2i(s, s), p)
			im.convert(Image.FORMAT_RGBA8)
			if l == 2:
				for y in s:
					for x in s: im.set_pixel(x, y, Color(0, 0, 0, im.get_pixel(x, y).a * 0.5))
			out.blend_rect(im, Rect2i(0, 0, s, s), Vector2i(i % 5 * s, i / 5 * s))
	out.save_png("user://beast_%s.png" % n)

# ------------------------------------------------------------ how they stand and move
## Four feet. o: body height, feet in front and behind [x, z], step length and lift, head and head while walking [y, z], tail middle and tip,
## how the attack goes ("jab", "bite", "tail", "gore"), half its width for lying down
func four(f: int, o: Dictionary) -> Dictionary:
	var go := 1.0 if f >= 1 and f <= 8 else 0.0
	var w := (f - 1) / 8.0 * TAU if go > 0.0 else 0.0
	var hit := f - 9 if f >= 9 and f <= 11 else -1
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	var low: float = o.get("rest", 0.62) if f == REST else 1.0
	var b := Vector3(sin(w) * 0.02, o.high * low + absf(sin(w)) * 0.02 * go, 0)
	var h: Array = o.walk if go > 0.0 else o.head
	var hd := Vector3(sin(w) * 0.03, h[0], h[1])
	var tm: Vector3 = o.mid + Vector3(-sin(w) * 0.07 * go, 0, 0)
	var tt: Vector3 = o.tip + Vector3(sin(w + 0.8) * 0.16 * go + 0.05, 0, 0)
	var open := 0.05
	var show := 0.0
	if hit >= 0:
		var k: float = [-0.35, 1.0, 0.45][hit]
		match o.hit:
			"jab", "bite":
				hd += Vector3(0, -0.10 * k, 0.20 * k)
				b.z += 0.06 * k
				if o.hit == "bite": open = [1.0, 0.75, 0.15][hit]
			"gore": hd += Vector3(0, [-0.20, 0.02, 0.14][hit], 0.16 * k)
			"tail":
				var side: float = [0.75, -0.95, -0.55][hit]
				tm.x += side * 0.36
				tt += Vector3(side * 0.95, 0.10, absf(side) * 0.38)
				b.x -= side * 0.05
			"rear": hd += Vector3(0, 0.12 * k, 0.05)
	if f == REST:
		hd = Vector3(0.10, o.get("rest_head", 0.13), h[1] * 0.97)
		tm.y *= 0.55
		tt = Vector3(0.45, 0.07, o.tip.z * 0.86)
		tm.x = 0.12
	elif f == THREAT:
		var t: Array = o.get("threat", o.head)
		hd = Vector3(0, t[0], t[1])
		open = 0.85
		show = 1.0
		tt += Vector3(0.22, 0.14, 0.05)
	elif f == FEED:
		hd = Vector3(0.05, o.get("feed_high", 0.15), o.get("feed_far", h[1]))
	j[0] = b
	j[1] = hd
	j[2] = tt
	j[7] = tm
	var n: Array = o.get("neck", [])
	if not n.is_empty(): j[8] = Vector3(sin(w) * 0.02, n[0], n[1]) if f not in [REST, FEED] else Vector3(0.05, lerpf(o.high * low, hd.y, 0.45), lerpf(0.4, hd.z, 0.55))
	if hit >= 0 and not n.is_empty(): j[8] = (j[8] as Vector3).lerp(hd, 0.12)
	if f == THREAT and o.has("threat_neck"): j[8] = Vector3(0, o.threat_neck[0], o.threat_neck[1])
	var i := 3
	for q: Array in [[-1.0, o.front, 0.0], [1.0, o.front, PI], [-1.0, o.back, PI * 1.1], [1.0, o.back, PI * 0.1]]:
		var t: float = w + q[2]
		var x: float = q[0] * q[1][0]
		var z: float = q[1][1]
		if f == REST:
			x *= 1.12
			z += 0.10 if i < 5 else 0.12
		j[i] = Vector3(x, 0.05 + maxf(0.0, cos(t)) * o.lift * go, z + sin(t) * o.step * go)
		i += 1
	return {"j": PackedVector3Array(j), "lie": o.wide if f == 12 else 0.0, "mid": o.high, "open": open, "show": show}

## Two feet. o: body height, half hip width, neck and head [y, z] from the body, tail, thigh and shin lengths
func two_feet(f: int, o: Dictionary) -> Dictionary:
	var go := 1.0 if f >= 1 and f <= 8 else 0.0
	var w := (f - 1) / 8.0 * TAU if go > 0.0 else 0.0
	var bite: float = [-0.35, 1.0, 0.4][f - 9] if f >= 9 and f <= 11 else 0.0
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	var b := Vector3(0, o.high - absf(cos(w)) * 0.04 * go, 0)
	if f == REST: b.y = o.rest
	var n := Vector3(sin(w) * 0.02, o.neck[0] - bite * 0.10 - go * 0.02, o.neck[1] + bite * 0.12 + go * 0.05)
	var h := Vector3(sin(w) * 0.03, o.head[0] - bite * o.get("dip", 0.28) - go * 0.06, o.head[1] + bite * 0.22 + go * 0.07)
	var tm: Vector3 = o.mid + Vector3(-sin(w) * 0.06 * go, 0, 0)
	var tt: Vector3 = o.tip + Vector3(-sin(w - 0.7) * 0.16 * go, 0, 0)
	var open := 0.06
	var show := 0.0
	if f >= 9 and f <= 11: open = [0.9, 0.7, 0.1][f - 9]
	if f == REST:
		n = Vector3(0.05, o.neck[0] * 0.45, o.neck[1] * 1.05)
		h = Vector3(0.12, 0.12 - b.y + o.get("rest_head", 0.0), o.head[1] * 1.12)
		tm.y = 0.12 - b.y
		tt = Vector3(0.38, 0.05 - b.y, o.tip.z * 0.86)
	elif f == THREAT:
		n += Vector3(0, 0.05, -0.05)
		h += Vector3(0, 0.03, 0.02)
		open = 1.0
		show = 1.0
		tt.y += 0.14
	elif f == FEED:
		n = Vector3(0.02, -o.high * 0.14, o.neck[1] + 0.10)
		h = Vector3(0.04, 0.14 - o.high, o.head[1] + o.get("feed", 0.16))
		b.y -= 0.05
		open = 0.3
	j[0] = b
	j[1] = b + n
	j[2] = b + h
	j[3] = b + tm
	j[4] = b + tt
	for s in 2:
		var t := w + s * PI
		var sx: float = o.wide * (-1.0 if s == 0 else 1.0)
		var ft := Vector3(sx * 1.1, 0.035 + maxf(0.0, cos(t)) * o.lift * go, 0.04 + sin(t) * o.step * go + (0.12 if s == 0 and go == 0.0 else 0.0))
		var an: Vector3 = ft + Vector3(0, o.ankle, -0.13 - maxf(0.0, cos(t)) * 0.08 * go)
		if f == REST:
			ft = Vector3(sx * 1.5, 0.035, 0.16)
			an = Vector3(sx * 1.5, 0.07, -0.12)
		j[5 + s * 3] = two(b + Vector3(sx * 0.87, -0.02, o.get("hip", -0.10)), an, o.leg, o.leg, Vector3(0, 0, 1))
		j[6 + s * 3] = an
		j[7 + s * 3] = ft
	return {"j": PackedVector3Array(j), "lie": o.fat if f == 12 else 0.0, "mid": o.high, "open": open, "show": show}

func thornwall(f: int) -> Dictionary:
	return four(f, {"high": 0.50, "front": [0.38, 0.50], "back": [0.38, -0.48], "step": 0.13, "lift": 0.08, "head": [0.36, 1.10], "walk": [0.40, 1.12],
		"mid": Vector3(0, 0.44, -1.10), "tip": Vector3(0, 0.40, -1.72), "hit": "tail", "wide": 0.42, "rest": 0.68, "threat": [0.30, 1.05], "rest_head": 0.17})
func longshade(f: int) -> Dictionary:
	return four(f, {"high": 0.80, "front": [0.17, 0.30], "back": [0.17, -0.26], "step": 0.17, "lift": 0.10, "head": [1.72, 1.72], "walk": [1.52, 1.86], "neck": [1.50, 1.22],
		"mid": Vector3(0, 0.76, -1.05), "tip": Vector3(0, 0.40, -2.25), "hit": "rear", "wide": 0.30, "rest": 0.40, "rest_head": 0.14, "feed_high": 0.14, "feed_far": 1.62, "threat": [2.15, 1.15], "threat_neck": [1.75, 0.92]})
func tidejaw(f: int) -> Dictionary:
	return four(f, {"high": 0.30, "front": [0.38, 0.38], "back": [0.38, -0.36], "step": 0.15, "lift": 0.07, "head": [0.30, 0.80], "walk": [0.31, 0.82],
		"mid": Vector3(0, 0.27, -1.00), "tip": Vector3(0.10, 0.20, -1.85), "hit": "bite", "wide": 0.27, "rest": 0.66, "threat": [0.38, 0.74]})
func gloomfang(f: int) -> Dictionary:
	return four(f, {"high": 0.52, "front": [0.34, 0.58], "back": [0.19, -0.46], "step": 0.20, "lift": 0.12, "head": [0.62, 0.86], "walk": [0.52, 0.92],
		"mid": Vector3(0, 0.40, -0.86), "tip": Vector3(0, 0.24, -1.28), "hit": "bite", "wide": 0.27, "rest": 0.50, "rest_head": 0.24, "feed_high": 0.24, "threat": [0.84, 0.74]})
func mirehorn(f: int) -> Dictionary:
	return four(f, {"high": 0.62, "front": [0.30, 0.44], "back": [0.30, -0.46], "step": 0.16, "lift": 0.09, "head": [0.62, 1.02], "walk": [0.58, 1.05],
		"mid": Vector3(0, 0.46, -0.98), "tip": Vector3(0, 0.26, -1.42), "hit": "gore", "wide": 0.38, "rest": 0.66, "rest_head": 0.30, "feed_high": 0.34, "threat": [0.46, 0.98]})
func bellower(f: int) -> Dictionary:
	return four(f, {"high": 0.72, "front": [0.20, 0.42], "back": [0.24, -0.30], "step": 0.19, "lift": 0.11, "head": [1.12, 0.98], "walk": [0.95, 1.08], "neck": [0.98, 0.74],
		"mid": Vector3(0, 0.68, -1.02), "tip": Vector3(0, 0.50, -1.72), "hit": "jab", "wide": 0.32, "rest": 0.52, "rest_head": 0.32, "feed_far": 1.02, "threat": [1.24, 0.80], "threat_neck": [1.05, 0.66]})
func rotback(f: int) -> Dictionary:
	return four(f, {"high": 0.55, "front": [0.22, 0.38], "back": [0.19, -0.44], "step": 0.18, "lift": 0.10, "head": [0.52, 0.80], "walk": [0.47, 0.83], "neck": [0.62, 0.60],
		"mid": Vector3(0, 0.40, -0.84), "tip": Vector3(0, 0.22, -1.18), "hit": "bite", "wide": 0.26, "rest": 0.50, "rest_head": 0.19, "feed_high": 0.20, "threat": [0.60, 0.80]})
func palecrest(f: int) -> Dictionary:
	return two_feet(f, {"high": 0.80, "wide": 0.15, "neck": [0.32, 0.46], "head": [0.52, 0.58], "mid": Vector3(0, 0.03, -0.68), "tip": Vector3(0, 0.02, -1.02), "leg": 0.33, "ankle": 0.23,
		"step": 0.35, "lift": 0.20, "fat": 0.26, "rest": 0.30, "rest_head": 0.06})
func nestrobber(f: int) -> Dictionary:
	return two_feet(f, {"high": 0.72, "wide": 0.14, "neck": [0.36, 0.38], "head": [0.58, 0.48], "mid": Vector3(0, 0.10, -0.50), "tip": Vector3(0, 0.18, -0.78), "leg": 0.29, "ankle": 0.21,
		"step": 0.33, "lift": 0.19, "fat": 0.26, "rest": 0.29, "rest_head": 0.10, "dip": 0.36, "hip": -0.05})
func ashstrider(f: int) -> Dictionary:
	return two_feet(f, {"high": 1.08, "wide": 0.13, "neck": [0.50, 0.44], "head": [0.80, 0.52], "mid": Vector3(0, 0.05, -0.6), "tip": Vector3(0, 0.05, -0.8), "leg": 0.44, "ankle": 0.36,
		"step": 0.42, "lift": 0.24, "fat": 0.24, "rest": 0.27, "rest_head": 0.35, "dip": 0.40, "hip": 0.0, "feed": 0.10})
func old_king(f: int) -> Dictionary:
	return two_feet(f, {"high": 0.88, "wide": 0.19, "neck": [0.26, 0.58], "head": [0.36, 0.78], "mid": Vector3(0, 0.05, -0.86), "tip": Vector3(0, 0.10, -1.66), "leg": 0.38, "ankle": 0.24,
		"step": 0.34, "lift": 0.16, "fat": 0.32, "rest": 0.32, "rest_head": 0.12, "dip": 0.24})

func skyrake(f: int) -> Dictionary:
	var fly := f >= 1 and f <= 8
	var w := (f - 1) / 8.0 * TAU
	var strike := f >= 9 and f <= 11
	var high := 0.42 if f != REST else 0.22
	var beat := sin(w) if fly else 0.0
	var b := Vector3(0, 0.62 - beat * 0.05 if fly else 0.60 if strike else high, 0)
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	j[0] = b
	j[8] = b + Vector3(0, 0.12, 0.36)
	j[1] = b + Vector3(0, 0.13, 0.56)
	j[2] = b + Vector3(0, 0.0, -0.42)
	for s in 2:
		var g := -1.0 if s == 0 else 1.0
		if fly:
			j[5 + s] = b + Vector3(g * 0.62, 0.12 + beat * 0.20, 0.30)
			j[3 + s] = b + Vector3(g * 1.60, 0.10 + sin(w - 0.7) * 0.55, -0.12)
			j[9 + s] = b + Vector3(g * 0.10, -0.10, -0.52)
		elif strike:
			var k: float = [0.55, 0.15, 0.35][f - 9]
			j[5 + s] = b + Vector3(g * 0.52, 0.15 + k * 0.4, 0.18)
			j[3 + s] = b + Vector3(g * (1.0 + k * 0.4), 0.3 + k * 0.9, -0.35)
			j[9 + s] = b + Vector3(g * 0.10, -0.42, 0.10 + (0.12 if f == 10 else 0.0))
		elif f == THREAT:
			j[5 + s] = b + Vector3(g * 0.55, 0.22, 0.20)
			j[3 + s] = b + Vector3(g * 1.35, 0.62, -0.15)
			j[9 + s] = Vector3(g * 0.13, 0.04, -0.14)
		else:      # wings folded, walking on the wrists
			j[5 + s] = Vector3(g * 0.32, 0.06, 0.34)
			j[3 + s] = Vector3(g * 0.30, 0.52 if f != 12 else 0.40, -0.62)
			j[9 + s] = Vector3(g * 0.12, 0.04, -0.24)
	if f == FEED:
		j[8] = b + Vector3(0, -0.02, 0.38)
		j[1] = Vector3(0, 0.22, 0.60)
	elif f == REST:
		j[8] = b + Vector3(0.05, 0.03, 0.34)
		j[1] = Vector3(0.14, 0.16, 0.50)
	elif strike: j[1] = b + [Vector3(0, 0.22, 0.50), Vector3(0, -0.14, 0.62), Vector3(0, 0.02, 0.58)][f - 9]
	return {"j": PackedVector3Array(j), "lie": 0.16 if f == 12 else 0.0, "mid": high, "open": 0.9 if f in [9, THREAT] else 0.5 if f == 10 else 0.05, "show": 0.0}

## The two that bake.gd already has, in the three extra poses
func fernback(f: int) -> Dictionary:
	var d := super(f if f < 13 else 0)
	var j: PackedVector3Array = d.j
	if f == REST:
		j[0].y = 0.38
		j[1] = Vector3(0.10, 0.16, 0.98)
		j[7] = Vector3(0.10, 0.24, -1.0)
		j[2] = Vector3(0.45, 0.08, -1.36)
	elif f == THREAT:
		j[1] = Vector3(0, 0.80, 0.92)
		j[2] = Vector3(0.45, 0.62, -1.40)
	elif f == FEED: j[1] = Vector3(0.05, 0.15, 1.0)
	d.j = j
	return d
func duskrunner(f: int) -> Dictionary:
	if f < 13: return super(f)
	var d := super(0)
	var j: PackedVector3Array = d.j
	var b := j[0]
	if f == REST:
		b = Vector3(0, 0.28, 0)
		j[0] = b
		j[1] = Vector3(0.06, 0.32, 0.52)
		j[2] = Vector3(0.14, 0.15, 0.72)
		j[3] = Vector3(0.10, 0.16, -0.80)
		j[4] = Vector3(0.45, 0.06, -1.36)
		for s in 2:
			var x := -0.22 if s == 0 else 0.22
			j[5 + s * 3] = Vector3(x, 0.26, 0.20)
			j[6 + s * 3] = Vector3(x, 0.07, -0.10)
			j[7 + s * 3] = Vector3(x, 0.035, 0.14)
	elif f == THREAT:
		j[1] = b + Vector3(0, 0.12, 0.56)
		j[2] = b + Vector3(0, 0.14, 0.80)
		j[4] = b + Vector3(0.2, 0.32, -1.46)
		j[11] = Vector3(0.75, 0, 0)
	else:
		j[1] = b + Vector3(0, -0.12, 0.58)
		j[2] = Vector3(0.03, 0.18, 0.80)
		j[11] = Vector3(0.3, 0, 0)
	d.j = j
	return d
