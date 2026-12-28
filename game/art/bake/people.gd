extends Node
## Makes the pictures of people, their clothes and what they carry.
##   godot --path game res://art/bake/people.tscn -- all      (or: try, bodies, gear)
## People: a row for each of 16 directions (0 is right, then clockwise), a column for each frame of Actor.POSES.
## Stiff things (tools, hats, hair, packs): a column for each of 16 directions, a row for each of 7 tilts, 30 degrees apart.

const FRAMES := 56
const DIRS := 16
const CELL := 128
const WIDE := 2.1
const FOOT := 0.68
const BUILDS := {"lean": [0.0, -0.55], "fit": [0.0, 0.0], "strong": [0.1, 0.95], "heavy": [1.15, 0.15]}
## name: [thing in the shader, metres wide, pixels, first tilt]
const GEAR := {
	"held_axe": [1, 2.2, 128, 0], "held_spear": [2, 2.2, 128, 0], "held_torch": [3, 1.1, 72, 0], "held_knife": [4, 1.1, 72, 0], "held_club": [5, 1.3, 80, 0],
	"held_hammer": [6, 1.1, 72, 0], "held_pick": [7, 1.3, 80, 0], "held_bow": [8, 1.5, 96, 0], "held_shovel": [9, 2.0, 120, 0], "held_rod": [10, 2.3, 128, 0],
	"held_hoe": [11, 1.6, 96, 0], "held_pot": [12, 1.1, 72, 0],
	"pack_basket": [20, 1.3, 80, -90], "pack_leather": [21, 1.3, 80, -90], "pack_quiver": [22, 1.3, 80, -90],
	"hair_tail": [30, 0.9, 64, -90], "hair_long": [31, 0.9, 64, -90], "hair_knot": [32, 0.9, 64, -90], "hair_curls": [33, 0.9, 64, -90], "hair_braids": [34, 0.9, 64, -90],
	"beard_short": [36, 0.9, 64, -90], "beard_long": [37, 0.9, 64, -90],
	"hat_straw": [40, 0.9, 64, -90], "hat_fur": [41, 0.9, 64, -90], "hat_helmet": [42, 0.9, 64, -90], "hat_leather": [43, 0.9, 64, -90], "hat_band": [44, 0.9, 64, -90],
}
var view := SubViewport.new()
var shader: Shader = load("res://art/bake/person.gdshader")
var pool: Array[ColorRect] = []

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var a := OS.get_cmdline_user_args()
	await call(a[0] if not a.is_empty() else "try")
	get_tree().quit()

## Draws a line of pictures at once
func strip(size: int, list: Array) -> Image:
	view.size = Vector2i(size * list.size(), size)
	while pool.size() < list.size():
		var r := ColorRect.new()
		r.material = ShaderMaterial.new()
		r.material.shader = shader
		view.add_child(r)
		pool.append(r)
	for i in pool.size():
		pool[i].visible = i < list.size()
		if i >= list.size(): continue
		pool[i].position = Vector2(i * size, 0)
		pool[i].size = Vector2(size, size)
		for k: String in list[i]: pool[i].material.set_shader_parameter(k, list[i][k])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im := view.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im

func two(root: Vector3, end: Vector3, a: float, b: float, bend: Vector3) -> Vector3:
	var d := end - root
	var l := clampf(d.length(), 0.01, a + b - 0.001)
	var x := (a * a - b * b + l * l) / (2.0 * l)
	var h := sqrt(maxf(0.0, a * a - x * x))
	var n := d.normalized()
	return root + n * x + (bend - n * bend.dot(n)).normalized() * h

func lean(a: float) -> Array: return [Vector3(1, 0, 0), Vector3(0, cos(a), sin(a)), Vector3(0, -sin(a), cos(a))]

## A pose. back: how far the chest leans forward, head: how far the head does. Hands, feet and the tool are places and directions in metres
func rig(o: Dictionary) -> Dictionary:
	var t := lean(o.back)
	var h := lean(o.get("head", o.back * 0.35))
	var pel: Vector3 = o.pel
	var ch: Vector3 = pel + t[1] * 0.41 + o.get("sway", Vector3.ZERO)
	var hd: Vector3 = ch + t[1] * 0.10 + (t[1] + h[1]).normalized() * 0.18 + h[2] * 0.03
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	j[0] = pel; j[1] = ch; j[2] = hd
	var arm_l: Vector3 = o.get("elbow", Vector3(0.6, -0.4, -1)) * Vector3(-1, 1, 1)
	j[4] = reach(ch + t[0] * -0.19 + t[1] * 0.05, o.hl, 0.52)
	j[3] = two(ch + t[0] * -0.19 + t[1] * 0.05, j[4], 0.27, 0.25, arm_l)
	j[6] = reach(ch + t[0] * 0.19 + t[1] * 0.05, o.hr, 0.52)
	j[5] = two(ch + t[0] * 0.19 + t[1] * 0.05, j[6], 0.27, 0.25, o.get("elbow", Vector3(0.6, -0.4, -1)))
	var knee: Vector3 = o.get("knee", Vector3(0, 0, 1))
	j[8] = reach(pel + t[0] * -0.09, o.fl, 0.84)
	j[7] = two(pel + t[0] * -0.09, j[8], 0.42, 0.42, knee + Vector3(-0.15, 0, 0))
	j[10] = reach(pel + t[0] * 0.09, o.fr, 0.84)
	j[9] = two(pel + t[0] * 0.09, j[10], 0.42, 0.42, knee + Vector3(0.15, 0, 0))
	for s in 2:      # feet point across the shin
		var shin: Vector3 = (j[8 + s * 2] - j[7 + s * 2]).normalized()
		var to: Vector3 = o.get("toe", Vector3(0, 0, 1))
		j[11 + s] = (to - shin * to.dot(shin) * 0.75).normalized()
	var thighs: Vector3 = (pel - (j[7] + j[9]) * 0.5).normalized()
	var up: Vector3 = (t[1] * 0.75 + thighs * o.get("drape", 0.9)).normalized()
	var x := Vector3(1, 0, 0)
	return {"j": PackedVector3Array(j), "tx": t[0], "ty": t[1], "tz": t[2], "hx": h[0], "hy": h[1], "hz": h[2], "sx": x, "sy": up, "sz": x.cross(up).normalized(),
		"tool": (o.get("tool", Vector3(0.12, 0.75, 0.62)) as Vector3).normalized(), "back": o.back, "head": o.get("head", o.back * 0.35)}

func reach(from: Vector3, to: Vector3, most: float) -> Vector3:
	return from + (to - from).limit_length(most - 0.004)

func pose(f: int) -> Dictionary:
	var stand := {"pel": Vector3(0, 0.90, 0), "back": 0.06, "head": 0.05, "hl": Vector3(-0.29, 0.90, 0.10), "hr": Vector3(0.28, 0.98, 0.20), "fl": Vector3(-0.095, 0.07, 0), "fr": Vector3(0.095, 0.07, 0)}
	if f == 0: return rig(stand)
	if f <= 8: return stride((f - 1) / 8.0 * TAU, {"lift": 0.15, "step": 0.31, "back": 0.12, "high": 0.90, "swing": 0.22})
	if f <= 11:
		var h := f - 9
		stand.merge({"fl": Vector3(-0.11, 0.07, 0.2), "fr": Vector3(0.11, 0.07, -0.18), "back": [-0.06, 0.24, 0.36][h],
			"hr": [Vector3(0.30, 1.62, -0.04), Vector3(0.18, 1.36, 0.42), Vector3(0.05, 0.98, 0.44)][h], "hl": [Vector3(-0.24, 1.25, 0.30), Vector3(-0.28, 1.0, 0.12), Vector3(-0.30, 0.95, -0.05)][h],
			"tool": [Vector3(0.0, 0.85, -0.5), Vector3(-0.1, 0.25, 0.95), Vector3(-0.25, -0.42, 0.85)][h]}, true)
		return rig(stand)
	if f == 12:      # face down
		return rig({"pel": Vector3(0.02, 0.12, -0.06), "back": 1.53, "head": 1.45, "hl": Vector3(-0.44, 0.05, 0.62), "hr": Vector3(0.40, 0.05, 0.10), "fl": Vector3(-0.22, 0.06, -0.86), "fr": Vector3(0.14, 0.06, -0.84),
			"knee": Vector3(-0.8, -0.2, 0), "toe": Vector3(0, -0.3, -1), "elbow": Vector3(1, 0, 0.2), "tool": Vector3(0.9, 0.02, 0.3)})
	if f <= 20: return stride((f - 13) / 8.0 * TAU, {"lift": 0.36, "step": 0.47, "back": 0.36, "high": 0.86, "swing": 0.34, "run": true})
	if f == 21 or f <= 25:
		var w := (f - 22) / 4.0 * TAU
		var go := 0.0 if f == 21 else 1.0
		var feet := []
		for s: float in [0.0, PI]: feet.append(Vector3(-0.13 if s == 0.0 else 0.13, 0.07 + maxf(0.0, cos(w + s)) * 0.09 * go, (0.13 if s == 0.0 else -0.13) * (1.0 - go) + sin(w + s) * 0.24 * go))
		return rig({"pel": Vector3(0, 0.50 + 0.015 * cos(w * 2.0) * go, -0.10), "back": 0.82, "head": 0.18, "hl": Vector3(-0.24, 0.42, 0.34), "hr": Vector3(0.26, 0.50, 0.32), "fl": feet[0], "fr": feet[1], "tool": Vector3(0.05, 0.25, 0.95)})
	if f <= 29:
		var w := (f - 26) / 4.0 * TAU
		var g := func(s: float) -> float: return sin(w + s) * 0.13
		var u := func(s: float) -> float: return maxf(0.0, cos(w + s)) * 0.07
		return rig({"pel": Vector3(0, 0.41, -0.22), "back": 1.40, "head": 0.62, "hl": Vector3(-0.19, 0.05 + u.call(0.0), 0.22 + g.call(0.0)), "hr": Vector3(0.19, 0.05 + u.call(PI), 0.22 + g.call(PI)),
			"fl": Vector3(-0.12, 0.07, -0.60 + g.call(PI)), "fr": Vector3(0.12, 0.07, -0.60 + g.call(0.0)), "knee": Vector3(0, -1, 0.35), "toe": Vector3(0, -0.4, -1), "drape": 0.4, "tool": Vector3(0.25, 0.10, 0.95)})
	if f <= 33:
		var w := (f - 30) / 4.0 * TAU
		var hand := func(s: float) -> Vector3: return Vector3(0.0, 0.06 + cos(w + s) * 0.24, 0.42 + sin(w + s) * 0.42)
		return rig({"pel": Vector3(0, -0.04, -0.28), "back": 1.34, "head": 0.72, "hl": hand.call(0.0) + Vector3(-0.23, 0, 0), "hr": hand.call(PI) + Vector3(0.23, 0, 0),
			"fl": Vector3(-0.10, 0.0 + sin(w * 2.0) * 0.09, -1.05), "fr": Vector3(0.10, 0.0 - sin(w * 2.0) * 0.09, -1.05), "toe": Vector3(0, -0.2, -1), "drape": 0.3, "tool": Vector3(0.2, 0.1, 0.95)})
	if f <= 37:
		var w := (f - 34) / 4.0 * TAU
		var a := sin(w)
		return rig({"pel": Vector3(0.03 * a, 0.92, -0.02), "back": 0.10, "head": -0.35, "hl": Vector3(-0.21, 1.58 + 0.17 * a, 0.26), "hr": Vector3(0.21, 1.58 - 0.17 * a, 0.26),
			"fl": Vector3(-0.17, 0.26 - 0.15 * a, 0.14), "fr": Vector3(0.17, 0.26 + 0.15 * a, 0.14), "knee": Vector3(0, 0.3, 1), "elbow": Vector3(1, -0.5, -0.2), "tool": Vector3(0.3, -0.9, -0.2)})
	if f == 38:
		stand.merge({"back": -0.10, "head": 0.05, "hl": Vector3(-0.17, 1.02, 0.36), "hr": Vector3(0.17, 1.02, 0.36), "tool": Vector3(-1, 0.05, 0)}, true)
		return rig(stand)
	if f <= 42:
		var p := stride((f - 39) / 4.0 * TAU, {"lift": 0.12, "step": 0.24, "back": -0.08, "high": 0.89, "swing": 0.0, "hands": [Vector3(-0.17, 1.02, 0.36), Vector3(0.17, 1.02, 0.36)]})
		p.tool = Vector3(-1, 0.05, 0)
		return p
	if f == 43:      # on the back
		return rig({"pel": Vector3(0, 0.12, 0.02), "back": -1.50, "head": -1.30, "hl": Vector3(-0.09, 0.27, -0.18), "hr": Vector3(0.33, 0.06, 0.02), "fl": Vector3(-0.11, 0.09, 0.80), "fr": Vector3(0.10, 0.09, 0.84),
			"knee": Vector3(-0.3, 1, 0), "toe": Vector3(0.1, 1, 0.3), "elbow": Vector3(1, 0.2, 0), "drape": 0.3, "tool": Vector3(0.3, 0.02, 0.9)})
	if f <= 45:
		var s := 1.0 if f == 44 else -1.0
		stand.merge({"pel": Vector3(-0.05 * s, 0.86, 0), "back": 0.26, "head": 0.42, "sway": Vector3(0.10 * s, -0.01, 0), "hl": Vector3(-0.42, 1.02 + 0.10 * s, 0.10), "hr": Vector3(0.42, 1.02 - 0.10 * s, 0.14),
			"fl": Vector3(-0.17, 0.07, 0.13 * s), "fr": Vector3(0.17, 0.07, -0.13 * s), "tool": Vector3(0.5, 0.1, 0.8)}, true)
		return rig(stand)
	if f <= 47:
		stand.merge({"head": 0.05 if f == 46 else 0.20, "hr": Vector3(0.05, 1.50, 0.20) if f == 46 else Vector3(0.12, 1.28, 0.30), "hl": Vector3(-0.12, 1.16, 0.28), "tool": Vector3(0.6, 0.6, 0.3)}, true)
		return rig(stand)
	if f == 48:
		return rig({"pel": Vector3(0, 0.62, 0), "back": 0.95, "head": 0.55, "hl": Vector3(-0.22, 0.30, 0.55), "hr": Vector3(0.24, 0.34, 0.50), "fl": Vector3(-0.12, 0.07, 0.30), "fr": Vector3(0.12, 0.10, -0.50), "tool": Vector3(0.7, 0.2, 0.6)})
	if f == 49:
		return rig({"pel": Vector3(0, 0.44, -0.10), "back": 1.75, "head": 2.0, "hl": Vector3(-0.20, 0.20, 0.10), "hr": Vector3(0.20, 0.20, 0.10), "fl": Vector3(-0.11, 0.22, 0.02), "fr": Vector3(0.11, 0.22, -0.04), "knee": Vector3(0, 0.6, 1), "drape": 0.25, "tool": Vector3(1, 0.1, 0)})
	if f == 50:
		stand.merge({"pel": Vector3(0, 0.80, -0.06), "back": 0.26, "head": 0.05, "hl": Vector3(-0.04, 1.02, 0.46), "hr": Vector3(0.24, 0.98, 0.02), "fl": Vector3(-0.13, 0.07, 0.30), "fr": Vector3(0.14, 0.07, -0.28), "tool": Vector3(-0.30, 0.10, 0.95)}, true)
		return rig(stand)
	if f <= 52:      # the bow is in the hand that holds tools
		stand.merge({"back": 0.0, "head": 0.0, "fl": Vector3(-0.12, 0.07, -0.14), "fr": Vector3(0.12, 0.07, 0.16), "hr": Vector3(0.10, 1.36, 0.52), "hl": Vector3(0.02, 1.34, 0.30) if f == 51 else Vector3(-0.12, 1.38, 0.05), "elbow": Vector3(1, 0.1, -0.6), "tool": Vector3(0.10, 1, 0.02)}, true)
		return rig(stand)
	if f == 53:
		return rig({"pel": Vector3(0, 0.36, -0.10), "back": 0.62, "head": 1.05, "hl": Vector3(-0.27, 0.10, 0.22), "hr": Vector3(0.28, 0.08, 0.18), "fl": Vector3(-0.13, 0.07, -0.42), "fr": Vector3(0.13, 0.07, -0.42), "knee": Vector3(0, -0.4, 1), "toe": Vector3(0, -0.4, -1), "tool": Vector3(0.7, 0.02, 0.7)})
	if f == 54:
		return rig({"pel": Vector3(0, 0.13, -0.14), "back": 0.22, "head": 0.20, "hl": Vector3(-0.20, 0.42, 0.22), "hr": Vector3(0.21, 0.42, 0.22), "fl": Vector3(-0.16, 0.07, 0.42), "fr": Vector3(0.16, 0.07, 0.46), "knee": Vector3(0, 1, 0.2), "tool": Vector3(-0.6, 0.35, 0.5)})
	stand.merge({"pel": Vector3(0, 0.893, 0), "back": 0.03, "head": 0.02, "hl": Vector3(-0.30, 0.905, 0.09), "hr": Vector3(0.29, 0.985, 0.19)}, true)
	return rig(stand)

func stride(w: float, o: Dictionary) -> Dictionary:
	var run: bool = o.get("run", false)
	var feet := []
	for s: float in [0.0, PI]:
		var t := w + s
		var up := maxf(0.0, cos(t))
		feet.append(Vector3(-0.09 if s == 0.0 else 0.09, 0.07 + up * o.lift + (maxf(0.0, -sin(t)) * 0.20 if run else 0.0), sin(t) * o.step - (up * 0.16 if run else 0.0)))
	var bob := absf(cos(w)) * (0.05 if run else 0.022)
	var hands: Array = o.get("hands", [Vector3(-0.27, 1.06 + sin(w + PI) * 0.12, 0.16 + sin(w + PI) * o.swing), Vector3(0.27, 1.06 + sin(w) * 0.12, 0.18 + sin(w) * o.swing)] if run
		else [Vector3(-0.29, 0.94, 0.10 + sin(w + PI) * o.swing), Vector3(0.28, 0.97, 0.20 + sin(w) * 0.10)])
	return rig({"pel": Vector3(sin(w) * 0.012, o.high - 0.02 + (bob if run else -bob), 0), "back": o.back, "head": o.back * 0.35, "hl": hands[0], "hr": hands[1], "fl": feet[0], "fr": feet[1],
		"tool": Vector3(0.12, 0.62, 0.70) if run else Vector3(0.12, 0.75, 0.62)})

func shown(p: Dictionary) -> Dictionary:
	var d := p.duplicate()
	for k: String in ["tool", "back", "head"]: d.erase(k)
	return d

func sheet(file: String, more: Dictionary, size: int, wide := 1.0) -> void:
	var out := Image.create(size * FRAMES, size * DIRS, false, Image.FORMAT_RGBA8)
	for d in DIRS:
		var list := []
		for f in FRAMES:
			var p := shown(pose(f))
			p.merge({"thing": 0, "part": 0, "fat": 0.0, "muscle": 0.0, "cell": WIDE * wide, "foot": FOOT, "yaw": d * TAU / DIRS - PI / 2.0}, true)
			p.merge(more, true)
			list.append(p)
		out.blit_rect(await strip(size, list), Rect2i(0, 0, size * FRAMES, size), Vector2i(0, d * size))
	out.save_png("res://art/" + file + ".png")
	print(file)

func bodies() -> void:
	# where everything is in every frame, for what is drawn on top while playing
	var where := []
	for f in FRAMES:
		var p := pose(f)
		var row := []
		for v: Vector3 in p.j: row.append_array([snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)])
		where.append({"j": row, "tool": [snappedf(p.tool.x, 0.001), snappedf(p.tool.y, 0.001), snappedf(p.tool.z, 0.001)], "back": snappedf(p.back, 0.001), "head": snappedf(p.head, 0.001)})
	FileAccess.open("res://art/person.json", FileAccess.WRITE).store_string(JSON.stringify(where))
	for b: String in BUILDS:
		var m := {"fat": BUILDS[b][0], "muscle": BUILDS[b][1]}
		await sheet("person_" + b, m.merged({"layer": 0}), CELL)
		await sheet("person_" + b + "_n", m.merged({"layer": 1}), CELL / 2)
		await sheet("person_" + b + "_m", m.merged({"layer": 3}), CELL / 2)
	await sheet("person_shadow", {"layer": 2}, CELL / 2, 1.7)
	for p: Array in [["coat", 1], ["armour", 2]]:
		var m := {"fat": 0.08, "muscle": 0.12, "part": p[1]}
		await sheet("wear_" + p[0], m.merged({"layer": 0}), 96)
		await sheet("wear_" + p[0] + "_n", m.merged({"layer": 1}), 48)

func stiff(file: String) -> void:
	var g: Array = GEAR[file]
	for l in 2:
		var size: int = g[2] if l == 0 else g[2] / 2
		var out := Image.create(size * DIRS, size * 7, false, Image.FORMAT_RGBA8)
		for t in 7:
			var list := []
			for d in DIRS:
				var a := lean(deg_to_rad(g[3] + t * 30.0))
				list.append({"thing": g[0], "layer": l, "cell": g[1], "foot": 0.5, "yaw": d * TAU / DIRS - PI / 2.0, "tx": a[0], "ty": a[1], "tz": a[2]})
			out.blit_rect(await strip(size, list), Rect2i(0, 0, size * DIRS, size), Vector2i(0, t * size))
		out.save_png("res://art/" + file + ("_n" if l == 1 else "") + ".png")

func gear() -> void:
	for k: String in GEAR: await stiff(k)
	print("gear")

func all() -> void:
	await bodies()
	await gear()

## Every pose once, bigger
func try() -> void:
	var out := Image.create(200 * 14, 200 * 8, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.32, 0.38, 0.22))
	for y in 8:
		var list := []
		for x in 14:
			var p := shown(pose((y % 4) * 14 + x))
			p.merge({"thing": 0, "part": [0, 0, 0, 0, 1, 2, 0, 0][y], "layer": 0, "fat": 0.0, "muscle": 0.0, "cell": WIDE, "foot": FOOT, "yaw": 0.75 if y < 4 else 2.4}, true)
			list.append(p)
		out.blend_rect(await strip(200, list), Rect2i(0, 0, 2800, 200), Vector2i(0, y * 200))
	out.save_png("user://people.png")
	var g := Image.create(128 * 16, 128 * GEAR.size(), false, Image.FORMAT_RGBA8)
	g.fill(Color(0.32, 0.38, 0.22))
	var y := 0
	for k: String in GEAR:
		var list := []
		for i in 16:
			var a := lean(deg_to_rad(GEAR[k][3] + [30, 60, 90, 120][i / 4] ))
			list.append({"thing": GEAR[k][0], "layer": 0, "cell": GEAR[k][1], "foot": 0.5, "yaw": i % 4 * PI / 2.0 + 0.4, "tx": a[0], "ty": a[1], "tz": a[2]})
		g.blend_rect(await strip(128, list), Rect2i(0, 0, 2048, 128), Vector2i(0, y * 128))
		y += 1
	g.save_png("user://gear.png")
	print("done")
