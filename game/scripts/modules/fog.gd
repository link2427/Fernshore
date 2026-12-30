class_name Fog extends Module
## Fog of war. Land nobody has looked at lies under mist, land seen before is dim and shows no animals.
## Each computer works out what its own player sees: around them, further ahead from a low camera, and a long way
## while scouting. Hills and cave walls are in the way. The host keeps what everybody has seen, for the save.
## Around the player lies a square of N by N small cells. A cell's place in the arrays is its place in the land modulo N,
## so nothing has to be moved while walking.

const CELL := 32.0             # units, a little over a metre
const N := 160
const BLOCK := 16              # what is remembered is kept in blocks of 16 by 16 cells, one bit each
const BYTES := BLOCK * BLOCK / 8
const DAY := 14.0              # metres one sees all around
const NIGHT := 7.5
const LIGHT := 3.5             # more with a torch in the dark
const LOW := 46.0              # ahead, with the horizon in view
const SCOUT := 86.0            # ahead, scouting with the horizon in view
const EYE := 1.6
const EVERY := 0.1

var known := {}                # host: actor id -> {"blocks": {block: bits}, "old": {map square: true}}
var mine := {"blocks": {}, "old": {}}
var unsent := {}               # blocks the host has not heard of yet
var middle := Vector2i.MAX     # the cell the square lies around
var high := PackedFloat32Array()
var spots := PackedByteArray() # 255 where it has been seen before
var now := PackedByteArray()   # 0 to 255: how well it is seen now
var row := 0
var wait := 0.0
var send_wait := 0.0
var work := -1
var done := []
var gaze := 0.0                # how long one has been scouting from a low camera
var veil: MeshInstance3D
var paint: ShaderMaterial
var pictures: Array[ImageTexture] = []
var blend := 1.0

func begin() -> void:
	high.resize(N * N)
	spots.resize(N * N)
	now.resize(N * N)
	now.fill(0)
	if main.hosting: mine = of(main.me)

func clear() -> void:
	_finish()
	known.clear()
	unsent.clear()
	mine = {"blocks": {}, "old": {}}
	middle = Vector2i.MAX
	gaze = 0.0
	if is_instance_valid(veil): veil.queue_free()
	veil = null
	pictures.clear()

func _exit_tree() -> void: _finish()

func _finish() -> void:
	if work >= 0: WorkerThreadPool.wait_for_task_completion(work)
	work = -1
	done = []

## Whoever played before there was fog has been where their map says
func of(a: Actor) -> Dictionary:
	if not known.has(a.id): known[a.id] = {"blocks": {}, "old": main.mod.map.of(a).seen.duplicate()}
	return known[a.id]

static func cell(p: Vector2) -> Vector2i: return Vector2i((p / CELL).floor())
static func at(c: Vector2i) -> int: return posmod(c.y, N) * N + posmod(c.x, N)
static func block(c: Vector2i) -> Vector2i: return Vector2i(floori(c.x / float(BLOCK)), floori(c.y / float(BLOCK)))

func on() -> bool: return Prefs.get_it("fog")
func _near(c: Vector2i) -> bool:
	var d := (c - middle).abs()
	return middle != Vector2i.MAX and maxi(d.x, d.y) < N / 2

## 0 to 1: how well the player sees a place now
func sight(p: Vector2) -> float:
	if not on(): return 1.0
	var c := cell(p)
	return now[at(c)] / 255.0 if _near(c) else 0.0

func been(p: Vector2) -> bool:
	if not on(): return true
	var c := cell(p)
	return _been(mine, c)

static func _been(d: Dictionary, c: Vector2i) -> bool:
	var bits: PackedByteArray = d.blocks.get(block(c), PackedByteArray())
	if not bits.is_empty():
		var i := posmod(c.y, BLOCK) * BLOCK + posmod(c.x, BLOCK)
		if bits[i >> 3] & (1 << (i & 7)): return true
	return not d.old.is_empty() and d.old.has(Vector2i(((Vector2(c) + Vector2(0.5, 0.5)) * CELL / Atlas.CELL).floor()))

## People and your own animals are never lost. Of the others only what is in sight, and carcasses where you know the land
func sees(a: Actor) -> bool:
	if a.person() or not on() or main.me == null: return true
	if a.id == main.me.traits.get("ride", 0) or a.traits.get("tame", "") == main.me.character_id and main.me.character_id != "": return true
	if a.dead: return been(a.position)
	if sight(a.position) > 0.22: return true
	var wide: float = Species.of(a.kind).wide * a.traits.get("size", 1.0)      # a large one shows over a rise or past the edge
	if wide < 30.0: return false
	for i in 4: if sight(a.position + Vector2.from_angle(a.view + i * PI * 0.5) * wide) > 0.22: return true
	return false

# ------------------------------------------------------------ every frame
func step(dt: float) -> void:
	if main.me == null: return
	_window()
	for x in N / 2: _measure(Vector2i(middle.x - N / 2 + x + (row & 1) * N / 2, middle.y - N / 2 + (row >> 1)))      # land may have been drawn or dug since
	row = (row + 1) % (N * 2)
	var view: View = main.view
	gaze = minf(1.0, gaze + dt * 0.7) if view.scouting and view.depth() > 0.5 else maxf(0.0, gaze - dt * 3.0)
	wait -= dt
	if work >= 0 and WorkerThreadPool.is_task_completed(work):
		WorkerThreadPool.wait_for_task_completion(work)
		work = -1
		_take()
	if work < 0 and wait <= 0.0 and on():
		wait = EVERY
		work = WorkerThreadPool.add_task(_look.bind(high, spots, middle, main.me.position / CELL, high[at(cell(main.me.position))] + _eyes(), _looks()))
	send_wait -= dt
	if send_wait <= 0.0 and not unsent.is_empty():
		send_wait = 2.0
		_send()
	_show(dt)

func _eyes() -> float:
	var a: Actor = main.me
	return EYE + main.mod.build.feet(a) + (2.8 if a.traits.has("up") else 0.0) - (0.7 if a.traits.get("crouch", false) else 0.0)

## Where to look: [direction, half the angle, how far in cells]
func _looks() -> Array:
	var a: Actor = main.me
	if a.much("sleep") > 0.0 or a.much("faint") > 0.0: return [[0.0, PI, 2.0]]
	var sky: Weather = main.mod.sky
	var below: bool = main.mod.caves.below(a.position)
	var dark: float = 1.0 if below else main.dark()
	var clear := 1.0 if below else 1.0 - clampf(sky.fog * 0.45 + sky.snow * 0.25 + sky.dust * 0.45 + sky.ash * 0.3 + sky.rain * 0.12, 0.0, 0.6)
	var near := lerpf(DAY, NIGHT + (LIGHT if main.mod.caves.lit(a) else 0.0), dark) * clear
	if a.traits.has("up"): near *= 1.6
	var unit := Art.M / CELL
	var list := [[0.0, PI, near * unit]]
	var view: View = main.view
	var deep := view.depth()
	var dim := lerpf(1.0, 0.45, dark) * clear
	if deep > 0.0: list.append([view.forward().angle(), 0.85, lerpf(near, maxf(near, lerpf(LOW, SCOUT, gaze) * dim), deep) * unit])
	if main.ahead.length() > 40.0:      # the view has slid away to look at something
		var far: float = main.ahead.length() / Art.M + minf(27.0, main.ahead.length() / Art.M * 0.6)
		list.append([main.ahead.angle(), 0.42, maxf(near, far * lerpf(1.0, 0.75, dark) * lerpf(1.0, clear, 0.5)) * unit])
	return list

func _window() -> void:
	var c := cell(main.me.position)
	if c == middle: return
	var was := middle
	middle = c
	var low := c - Vector2i(N, N) / 2
	var by := (c - was).abs() if was != Vector2i.MAX else Vector2i(N, N)
	if maxi(by.x, by.y) >= N / 2:
		now.fill(0)
		for y in N: for x in N: _fresh(low + Vector2i(x, y))
		return
	for i in by.x:
		var x := low.x + (N - 1 - i if c.x > was.x else i)
		for y in N: _fresh(Vector2i(x, low.y + y))
	for i in by.y:
		var y := low.y + (N - 1 - i if c.y > was.y else i)
		for x in N: _fresh(Vector2i(low.x + x, y))

func _fresh(c: Vector2i) -> void:
	var i := at(c)
	spots[i] = 255 if _been(mine, c) else 0
	now[i] = 0
	_measure(c)

func _measure(c: Vector2i) -> void:
	if main.wild: high[at(c)] = main.wild.terrain.y_at((Vector2(c) + Vector2(0.5, 0.5)) * CELL)

## On another thread. Rays go out from the eye and remember the steepest rise so far: what lies lower behind it is hidden
func _look(land: PackedFloat32Array, before: PackedByteArray, around: Vector2i, from: Vector2, eye: float, looks: Array) -> void:
	var out := PackedByteArray()
	out.resize(N * N)
	var fresh := PackedInt32Array()
	var limit := N * 0.5 - 2.0
	for look: Array in looks:
		var reach := minf(look[2], limit)
		var turn := 0.7 / maxf(reach, 3.0)
		var rays := ceili(look[1] * 2.0 / turn)
		var soft := maxf(2.0, reach * 0.22)
		for r in rays:
			var off: float = -look[1] + turn * r
			var way := Vector2.from_angle(look[0] + off)
			var side := 1.0 if look[1] >= PI else smoothstep(0.0, 0.16, look[1] - absf(off))
			var steep := -INF
			var t := 0.0
			while t < reach:
				var i := posmod(floori(from.y + way.y * t), N) * N + posmod(floori(from.x + way.x * t), N)
				var d := maxf(t, 1.0) * CELL / Art.M
				var rise := (land[i] - eye) / d
				if rise + 0.45 / d >= steep or t < 2.0:
					var v := int(255.0 * side * clampf((reach - t) / soft, 0.0, 1.0))
					if v > out[i]: out[i] = v
				if t >= 1.5: steep = maxf(steep, rise)
				t += 0.75
	for i in N * N:
		if out[i] > 90 and before[i] == 0:
			before[i] = 255
			fresh.append(i)
	done = [out, before, fresh, around]

func _take() -> void:
	if done.is_empty(): return
	var around: Vector2i = done[3]
	now = done[0]
	var low := around - Vector2i(N, N) / 2
	var chart: Atlas = main.mod.map
	for i: int in done[2]:
		var c := low + Vector2i(posmod(i % N - low.x, N), posmod(i / N - low.y, N))
		remember(mine, c)
		if not main.hosting: unsent[block(c)] = true
		if _near(c): spots[i] = 255
		var p := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
		if p.x < Island.deep: chart.mine.seen[chart.cell(p)] = true
	if is_instance_valid(veil):
		blend = 0.0
		_picture(done[0], 0)
		_picture(done[1], 2)
		paint.set_shader_parameter("middle", Vector2(around) + Vector2(0.5, 0.5))
	done = []

static func remember(d: Dictionary, c: Vector2i) -> void:
	var b := block(c)
	if not d.blocks.has(b):
		var empty := PackedByteArray()
		empty.resize(BYTES)
		d.blocks[b] = empty
	var i := posmod(c.y, BLOCK) * BLOCK + posmod(c.x, BLOCK)
	d.blocks[b][i >> 3] |= 1 << (i & 7)

# ------------------------------------------------------------ drawing
func _picture(data: PackedByteArray, first: int) -> void:      # the last one stays, to fade over from
	var swap := pictures[first]
	pictures[first] = pictures[first + 1]
	pictures[first + 1] = swap
	swap.update(Image.create_from_data(N, N, false, Image.FORMAT_R8, data))
	for k in 2: paint.set_shader_parameter(["now_before", "now_after", "been_before", "been_after"][first + k], pictures[first + k])

func _show(dt: float) -> void:
	if main.wild == null: return
	if not is_instance_valid(veil): _make()
	veil.visible = on() and main.wild.visible
	if not veil.visible: return
	blend = minf(1.0, blend + dt / (EVERY * 1.3))
	var deep: float = main.view.depth()
	var below: bool = main.wild.below
	var night: float = main.wild.darkness
	var mist := Color("626f70").lerp(Color("0b1219"), night)
	if below: mist = Color("030608")
	elif deep > 0.0: mist = mist.lerp(main.wild.haze, deep * 0.75)
	paint.set_shader_parameter("blend", blend)
	paint.set_shader_parameter("mist", mist)
	paint.set_shader_parameter("shade", Color("10191f").lerp(mist, deep * 0.5))
	paint.set_shader_parameter("calm", deep)
	paint.set_shader_parameter("dim", lerpf(0.50, 0.34, maxf(deep, night)))

func _make() -> void:
	veil = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	veil.mesh = quad
	veil.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint = ShaderMaterial.new()
	paint.shader = load("res://art/veil.gdshader")
	paint.render_priority = 127
	paint.set_shader_parameter("noise", load("res://art/noise.png"))
	paint.set_shader_parameter("size", float(N))
	paint.set_shader_parameter("metre", Art.M / CELL)
	veil.material_override = paint
	pictures.clear()
	for data: PackedByteArray in [now, now, spots, spots]:
		pictures.append(ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_R8, data)))
	for k in 4: paint.set_shader_parameter(["now_before", "now_after", "been_before", "been_after"][k], pictures[k])
	paint.set_shader_parameter("middle", Vector2(middle))
	main.wild.add_child(veil)

# ------------------------------------------------------------ host and saves
func _send() -> void:
	var list := []
	for b: Vector2i in unsent.keys().slice(0, 60):
		list.append([b, mine.blocks[b]])
		unsent.erase(b)
	main.ask("fog_seen", list)

func asked(a: Actor, what: String, d: Variant) -> bool:
	if what != "fog_seen": return false
	if not d is Array or d.size() > 60: return true
	var his := of(a)
	var chart: Dictionary = main.mod.map.of(a)
	for o: Variant in d:
		if not o is Array or o.size() != 2 or not o[0] is Vector2i or not o[1] is PackedByteArray or o[1].size() != BYTES: return true
		var p := (Vector2(o[0]) + Vector2(0.5, 0.5)) * BLOCK * CELL
		if p.distance_to(a.position) > 4500.0: continue      # further than anyone can look
		var bits: PackedByteArray = his.blocks.get(o[0], PackedByteArray())
		bits.resize(BYTES)
		for i in BYTES: bits[i] |= o[1][i]
		his.blocks[o[0]] = bits
		if p.x < Island.deep: chart.seen[main.mod.map.cell(p)] = true
	return true

static func pack(d: Dictionary) -> Array:
	var where := PackedInt32Array()
	var bits := PackedByteArray()
	for b: Vector2i in d.blocks:
		where.append_array([b.x, b.y])
		bits.append_array(d.blocks[b])
	var all := where.to_byte_array() + bits
	return [where.size() / 2, all.compress(FileAccess.COMPRESSION_ZSTD) if not all.is_empty() else all, Atlas.pack({"seen": d.old, "marks": []})]

static func unpack(a: Array) -> Dictionary:
	var out := {"blocks": {}, "old": Atlas.unpack(a[2]).seen}
	var n: int = a[0]
	if n == 0: return out
	var all: PackedByteArray = a[1].decompress(n * (8 + BYTES), FileAccess.COMPRESSION_ZSTD)
	var where := all.slice(0, n * 8).to_int32_array()
	for i in n: out.blocks[Vector2i(where[i * 2], where[i * 2 + 1])] = all.slice(n * 8 + i * BYTES, n * 8 + (i + 1) * BYTES)
	return out

func save_player(a: Actor) -> Variant: return pack(of(a))
func load_player(a: Actor, d: Variant) -> void:
	known[a.id] = unpack(d)
	if a == main.me: mine = known[a.id]
func world_for(a: Actor) -> Variant: return pack(of(a))
func world_got(d: Variant) -> void:
	mine = unpack(d)
	middle = Vector2i.MAX
