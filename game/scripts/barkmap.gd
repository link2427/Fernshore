class_name BarkMap extends Control
## The drawing itself: tiles worked out on other threads, landmarks, marks and names on top. Drag to move, wheel to zoom, click to mark, right click to rub out.

const COAL := Color(0.13, 0.11, 0.10)
var main: Node2D
var atlas: Atlas
var sign := 0
var zoom := 0
var middle := Vector2.ZERO
var tiles := {}                # [zoom, x, y] -> texture
var busy := {}                 # the same -> task
var done := {}
var lock := Mutex.new()
var asked_for := -1            # how much was known when the tiles were made
var top := Control.new()
var dragged := 0.0
var signs := ["", "", ""]

func _ready() -> void:
	clip_contents = true
	middle = atlas.map_origin if atlas.map_origin.is_finite() else main.me.position
	atlas.map_origin = Vector2.INF
	if middle.x > Island.deep: middle = main.island.start
	material = ShaderMaterial.new()
	material.shader = load("res://art/bark.gdshader")
	material.set_shader_parameter("noise", load("res://art/noise.png"))
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.draw.connect(_draw_top)
	add_child(top)

func _exit_tree() -> void:
	for t: int in busy.values(): WorkerThreadPool.wait_for_task_completion(t)

func unit() -> float: return Atlas.ZOOMS[zoom]
func to_map(p: Vector2) -> Vector2: return (p - middle) / unit() + size * 0.5
func to_land(p: Vector2) -> Vector2: return (p - size * 0.5) * unit() + middle

func renew() -> void:
	if atlas.mine.seen.size() != asked_for and busy.is_empty():
		asked_for = atlas.mine.seen.size()
		for k: Array in tiles.keys(): stale[k] = true
	top.queue_redraw()
var stale := {}

func _process(_dt: float) -> void:
	var seen: Dictionary = {}
	var wide := unit() * Atlas.TILE
	var a := Vector2i((to_land(Vector2.ZERO) / wide).floor())
	var b := Vector2i((to_land(size) / wide).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var k := [zoom, x, y]
			if busy.has(k) or tiles.has(k) and not stale.has(k) or busy.size() >= 10: continue
			if seen.is_empty():
				seen = atlas.mine.seen.duplicate()
				if unit() > Atlas.CELL:      # one point of the map covers several squares: any of them will do
					var found := {}
					for c: Vector2i in seen: found[Vector2i(((Vector2(c) + Vector2(0.5, 0.5)) * Atlas.CELL / unit()).floor())] = true
					seen = found
			stale.erase(k)
			var from: Island = main.island
			busy[k] = WorkerThreadPool.add_task(func() -> void:
				var i := make(from, Vector2(x, y) * wide, wide / Atlas.TILE, seen)
				lock.lock()
				done[k] = i
				lock.unlock())
	for k: Array in busy.keys():
		if not WorkerThreadPool.is_task_completed(busy[k]): continue
		WorkerThreadPool.wait_for_task_completion(busy[k])
		busy.erase(k)
		lock.lock()
		tiles[k] = ImageTexture.create_from_image(done[k])
		done.erase(k)
		lock.unlock()
		queue_redraw()
	if tiles.size() > 400: tiles.clear()

static func make(from: Island, corner: Vector2, one: float, seen: Dictionary) -> Image:
	const N := Atlas.TILE + 2
	var data := PackedByteArray()
	data.resize(N * N * 4)
	var i := 0
	var big := from as World3
	for y in N:
		for x in N:
			var p := corner + Vector2(x - 0.5, y - 0.5) * one
			if seen.has(Vector2i((p / maxf(Atlas.CELL, one)).floor())):
				var h := from.height(p)
				var r := big.relief(p, h) if big else 0.5
				if h >= 0.0 and from is World and from.river(p) > 0.0: h = -0.1
				data[i] = clampi(int(h * 127.0 + 127.5), 0, 255)
				data[i + 1] = clampi(int(r * 25.5), 0, 255)
				data[i + 2] = big.biome_number(p, h, r) if big else 2 if from.wood(p) > 0.08 else 1
				data[i + 3] = 255
			else: data[i] = 200
			i += 4
	return Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)

func _draw() -> void:
	var wide := unit() * Atlas.TILE
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	for k: Array in tiles:
		if k[0] != zoom: continue
		var at := to_map(Vector2(k[1], k[2]) * wide)
		if Rect2(-Vector2.ONE * Atlas.TILE, size + Vector2.ONE * Atlas.TILE).has_point(at):
			draw_texture_rect_region(tiles[k], Rect2(at, Vector2.ONE * Atlas.TILE), Rect2(1, 1, Atlas.TILE, Atlas.TILE))

func _line(pts: Array, at: Vector2, w := 2.0) -> void:
	var l := PackedVector2Array()
	for p: Array in pts: l.append(at + Vector2(p[0], p[1]))
	top.draw_polyline(l, COAL, w, true)

## One sign for everything that can be marked, drawn with a few strokes
func draw_sign(n: int, at: Vector2) -> void:
	match n:
		0: for l: Array in [[[-7, 6], [0, -7], [7, 6], [-7, 6]], [[-2, 6], [0, 0], [2, 6]]]: _line(l, at)
		1: for l: Array in [[[-6, -6], [6, 6]], [[6, -6], [-6, 6]]]: _line(l, at, 2.6)
		2: for l: Array in [[[-6, 0], [-2, -4], [3, -3], [6, 0], [3, 3], [-2, 4], [-6, 0]], [[6, 0], [10, -4], [10, 4], [6, 0]]]: _line(l, at)
		3: for dy: int in [-4, 1, 6]: _line([[-7, dy], [-3, dy - 3], [1, dy], [5, dy - 3], [8, dy]], at)
		4: _line([[-7, 6], [-6, -2], [0, -7], [6, -2], [7, 6]], at, 3.0)
		5: for l: Array in [[[0, 6], [0, -2]], [[0, 0], [-5, -6]], [[0, 0], [0, -8]], [[0, 0], [5, -6]]]: _line(l, at)

func _draw_top() -> void:
	var font := UILook.display()
	_chart_details()
	if main.island is World3:
		for m: Dictionary in main.island.marks_by(middle, size.length() * 0.5 * unit()):
			if not atlas.seen(m.pos): continue
			var at := to_map(m.pos)
			match m.kind:
				"volcano": for l: Array in [[[-14, 9], [-4, -8], [4, -8], [14, 9]], [[-2, -11], [-4, -16], [1, -20]], [[3, -11], [5, -16], [3, -22]]]: _line(l, at)
				"split": for l: Array in [[[-16, 9], [-8, -10], [-3, 9]], [[3, 9], [8, -10], [16, 9]]]: _line(l, at)
				"giant": for l: Array in [[[0, 9], [0, -8]], [[0, -2], [-8, -11]], [[0, -4], [7, -12]], [[-6, 10], [0, 6], [6, 10]]]: _line(l, at, 2.6)
				"bones": for l: Array in [[[-12, 0], [10, -3]], [[-6, 0], [-7, 7]], [[-1, -1], [-2, 7]], [[4, -2], [3, 6]], [[10, -3], [15, 0], [10, 2]]]: _line(l, at)
				"stones": for k in 6: top.draw_circle(at + Vector2(cos(k * TAU / 6.0) * 9.0, sin(k * TAU / 6.0) * 6.0), 2.2, COAL)
				"arch": _line([[-10, 8], [-9, -3], [0, -9], [9, -3], [10, 8]], at, 3.2)
				"springs", "tar": for q: Array in [[-6, 0], [5, -3], [1, 6]]: top.draw_arc(at + Vector2(q[0], q[1]), 4.0, 0, TAU, 12, COAL, 1.8, true)
			top.draw_string(font, at + Vector2(-90, 26), m.name, HORIZONTAL_ALIGNMENT_CENTER, 180, 15 if m.kind != "isle" else 20, COAL)
	for m: Array in atlas.mine.marks:
		var p := to_map(m[0])
		top.draw_circle(p, 12.5, Color("efdba9e0"), true, -1, true)
		draw_sign(m[1], p)
		if m.size() > 2:
			top.draw_string_outline(font, p + Vector2(-102, 27), m[2], HORIZONTAL_ALIGNMENT_CENTER, 204, 15, 4, Color("f4ddb3"))
			top.draw_string(font, p + Vector2(-102, 27), m[2], HORIZONTAL_ALIGNMENT_CENTER, 204, 15, COAL)
	for a: Actor in main.players():
		if a != main.me and a.position.distance_to(main.me.position) > 2600.0 or a.position.x > Island.deep: continue
		var at := to_map(a.position)
		if a == main.me:
			var d := a.ahead().normalized()
			top.draw_colored_polygon(PackedVector2Array([at + d * 16, at - d * 6 + d.orthogonal() * 7, at - d * 6 - d.orthogonal() * 7]), Color("692f1c"))
		top.draw_circle(at, 5.0, COAL)
		top.draw_circle(at, 3.0, UI.BAD if a == main.me else UI.GOOD)
		if a != main.me: top.draw_string(font, at + Vector2(-60, -9), a.title, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, COAL)

func _chart_details() -> void:
	var f := UILook.font(600)
	var rect := Rect2(Vector2(6, 6), size - Vector2(12, 12))
	for i in 2: top.draw_rect(rect.grow(-i * 3.0), Color(COAL, 0.46), false, 1.0)
	var compass := Vector2(size.x - 49, 62)
	top.draw_circle(compass, 31, Color("ddc392e6"), true, -1, true)
	top.draw_string_outline(f, compass - Vector2(10, 30), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 14, 4, Color("eed6a2"))
	top.draw_string(f, compass - Vector2(10, 30), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 14, COAL)
	UILook.rose(top, compass, 26, COAL)
	var grid: float = [10, 25, 100, 250, 1000, 5000, 15000][zoom]
	var w := grid * Art.M / unit()
	var foot := Vector2(25, size.y - 26)
	top.draw_rect(Rect2(foot - Vector2(6, 20), Vector2(w + 14, 30)), Color("ddc392eb"))
	for i in 4: top.draw_rect(Rect2(foot + Vector2(i * w / 4, 0), Vector2(w / 4, 5)), COAL, i % 2 == 0, -1 if i % 2 == 0 else 1)
	top.draw_string(f, foot + Vector2(0, -6), "%d m" % grid if grid < 1000 else "%d km" % (grid / 1000.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COAL)
	var offset: Vector2 = (middle - main.island.start) / Art.M
	var label := "Surface chart" if main.me.position.x > Island.deep else "%d m %s   /   %d m %s" % [roundi(absf(offset.x)), "E" if offset.x >= 0 else "W", roundi(absf(offset.y)), "S" if offset.y >= 0 else "N"]
	top.draw_string_outline(f, Vector2(size.x - 293, size.y - 22), label, HORIZONTAL_ALIGNMENT_RIGHT, 268, 12, 4, Color("ecd8a8"))
	top.draw_string(f, Vector2(size.x - 293, size.y - 22), label, HORIZONTAL_ALIGNMENT_RIGHT, 268, 12, COAL)
	if atlas.following != "":
		var prev := Vector2.INF
		for report: Dictionary in main.mod.story.trails.get(atlas.following, []):
			if report.p.x > Island.deep: continue
			var at := to_map(report.p)
			if prev.is_finite(): top.draw_dashed_line(prev, at, Color("742616"), 2.0, 5.0)
			top.draw_circle(at, 3.5, Color("742616"))
			top.draw_string(f, at + Vector2(7, -6), "Day %d" % report.day, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COAL)
			prev = at
	if atlas.focused.is_finite():
		var p := to_map(atlas.focused)
		var target := Color("762c1b")
		top.draw_arc(p, 16, 0, TAU, 40, target, 2, true)
		if main.me.position.x < Island.deep and to_map(main.me.position).distance_to(p) < 4000:
			top.draw_dashed_line(to_map(main.me.position), p, target, 1.5, 5.0)

func place(at: Vector2) -> void:
	if at.abs().x >= Island.deep or at.abs().y >= Island.deep: return
	var title := atlas.mark_box.text.strip_edges()
	main.ask("map_mark", [at, sign, title])
	atlas.mark_box.clear()
	atlas.mark_box.release_focus()
	renew()

func center_on(at: Vector2) -> void:
	middle = at.clamp(Vector2.ONE * -(Island.deep - 100.0), Vector2.ONE * (Island.deep - 100.0))
	queue_redraw()
	top.queue_redraw()

func zoom_by(step: int, cursor: Vector2) -> void:
	var at := to_land(cursor)
	zoom = clampi(zoom + step, 0, Atlas.ZOOMS.size() - 1)
	center_on(middle + at - to_land(cursor))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		dragged += e.relative.length()
		if dragged > 5.0:
			center_on(middle - e.relative * unit())
	if not e is InputEventMouseButton: return
	accept_event()
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if not e.pressed: return
			zoom_by(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1, e.position)
		MOUSE_BUTTON_LEFT:
			if e.pressed: dragged = 0.0
			elif dragged <= 5.0: place(to_land(e.position))
		MOUSE_BUTTON_RIGHT:
			if not e.pressed: return
			for m: Array in atlas.mine.marks:
				if to_map(m[0]).distance_to(e.position) < 14.0:
					if atlas.focused == m[0]: atlas.focused = Vector2.INF
					main.ask("map_mark", [m[0], -1])
					renew()
					break
