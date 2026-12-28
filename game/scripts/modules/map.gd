class_name Atlas extends Module
## A map on bark that only shows where this player has been. The host keeps what everybody has seen; each computer also keeps its own.

const CELL := 320.0            # what one has seen is remembered in squares of this size
const SIGHT := Vector2(620, 400)
const TILE := 64
const ZOOMS := [30.0, 90.0, 300.0]      # units for each point of the map
const SIGNS := ["Camp", "Danger", "Food", "Water", "Cave", "Tracks"]
const MOST_MARKS := 60

var known := {}                # host: actor id -> {"seen": {place: true}, "marks": [[where, sign], ...]}
var mine := {"seen": {}, "marks": []}
var before := {}               # host: how many maps somebody had when they began to make one
var last := Vector2i.MAX

func _ready() -> void:
	Items.add("bark_map", "Bark map", {"weight": 0.2})
	Items.RECIPE_NOTE["bark_map"] = ""
	Items.recipe("bark_map", {"wood": 1, "stick": 1, "fibre": 2}, {"group": "Tools"})

func begin() -> void:
	main.hud.add_screen("map", {"title": "Map", "key": KEY_M, "build": _build, "refresh": _refresh})
	if main.hosting: mine = of(main.me)

func clear() -> void:
	known.clear()
	before.clear()
	mine = {"seen": {}, "marks": []}
	last = Vector2i.MAX

func has_map(a: Actor) -> bool: return a.bag.get("bark_map", 0) > 0
func of(a: Actor) -> Dictionary: return known.get_or_add(a.id, {"seen": {}, "marks": []})
func seen(p: Vector2) -> bool: return mine.seen.has(cell(p))
func cell(p: Vector2) -> Vector2i: return Vector2i((p / CELL).floor())

static func look_at(d: Dictionary, p: Vector2) -> void:
	var a := Vector2i(((p - SIGHT) / CELL).round())
	var b := Vector2i(((p + SIGHT) / CELL).round())
	for x in range(a.x, b.x): for y in range(a.y, b.y): d.seen[Vector2i(x, y)] = true

func step(_dt: float) -> void:
	var c := cell(main.me.position)
	if c == last or main.me.position.x > 199000.0: return
	last = c
	look_at(mine, main.me.position)

func host_tick() -> void:
	for a: Actor in main.players():
		if a != main.me and a.position.x < 199000.0: look_at(of(a), a.position)

## The way to friends: with a map how far, without one only the direction, and only when they are near
func ways() -> String:
	var list := []
	for a: Actor in main.players():
		if a == main.me: continue
		var t: String = main.way_to(a.title, a.position)
		if t == "": continue
		if has_map(main.me): list.append(t)
		elif a.position.distance_to(main.me.position) < 2600.0: list.append(a.title + "  " + t.get_slice(" ", t.get_slice_count(" ") - 1))
	return "\n".join(list)

# ------------------------------------------------------------ host
func asked(a: Actor, what: String, d: Variant) -> bool:
	match what:
		"make":
			if d is String and d == "bark_map": before[a.id] = a.bag.get("bark_map", 0)
			return false
		"map_mark":
			if not d is Array or d.size() != 2 or not d[0] is Vector2 or not d[1] is int or not d[0].is_finite(): return true
			var marks: Array = of(a).marks
			if d[1] >= 0 and d[1] < SIGNS.size():
				if marks.size() < MOST_MARKS: marks.append([d[0], d[1]])
			else:
				for m: Array in marks.duplicate(): if m[0].distance_to(d[0]) < 1.0: marks.erase(m)
			if a != main.me: main.tell(a.id, "map_marks", marks)
		"map_copy":
			var to: Actor = main.actors.get(d) if d is int else null
			if to == null or to.kind != "player" or not has_map(a) or to.position.distance_to(a.position) > 160.0: return true
			if not has_map(to):
				if a.bag["bark_map"] < 2: return true
				main.give(a, "bark_map", -1)
				main.gained(to, "bark_map")
				main.tell_stats(a)
				main.tell_stats(to)
			var from := of(a)
			var into := of(to)
			into.seen.merge(from.seen)
			for m: Array in from.marks: if m not in into.marks and into.marks.size() < MOST_MARKS: into.marks.append(m)
			if to != main.me: main.tell(to.id, "map_know", pack(into))
			main.tell(to.id, "note", "Map from " + a.title)
			main.tell(a.id, "note", "Map copied")
		_: return false
	return true

func made(a: Actor, what: String) -> void:
	if what == "bark_map" and before.has(a.id) and a.bag.get(what, 0) == before[a.id]: main.gained(a, what)
	before.erase(a.id)

func told(what: String, d: Variant) -> bool:
	match what:
		"map_marks": mine.marks = d
		"map_know":
			var k := unpack(d)
			mine.seen.merge(k.seen)
			mine.marks = k.marks
		_: return false
	return true

static func pack(d: Dictionary) -> Array:
	var n := PackedInt32Array()
	for c: Vector2i in d.seen: n.append_array([c.x, c.y])
	return [n.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD), n.size() * 4, d.marks]

static func unpack(a: Array) -> Dictionary:
	var out := {"seen": {}, "marks": a[2].duplicate(true)}
	if a[1] == 0: return out
	var n: PackedInt32Array = a[0].decompress(a[1], FileAccess.COMPRESSION_ZSTD).to_int32_array()
	for i in range(0, n.size(), 2): out.seen[Vector2i(n[i], n[i + 1])] = true
	return out

func save_player(a: Actor) -> Variant: return pack(of(a))
func load_player(a: Actor, d: Variant) -> void:
	known[a.id] = unpack(d)
	if a == main.me: mine = known[a.id]
func world_for(a: Actor) -> Variant: return pack(of(a))
func world_got(d: Variant) -> void: mine = unpack(d)

# ------------------------------------------------------------ the screen
func _build() -> Control:
	if not has_map(main.me): return UI.text("No map", "body", UI.QUIET)
	var v := BarkMap.new()
	v.atlas = self
	v.main = main
	v.custom_minimum_size = Vector2(780, 460)
	return UI.column([v, UI.row([UI.choice(SIGNS, 0, func(i: int) -> void: v.sign = i), UI.row([])])])

func _refresh(c: Control) -> void:
	if not c is BoxContainer: return
	c.get_child(0).renew()
	var friends: Array = main.players().filter(func(a: Actor) -> bool: return a != main.me and a.position.distance_to(main.me.position) < 160.0)
	var to: Node = c.get_child(1).get_child(1)
	var names := ",".join(friends.map(func(a: Actor) -> String: return a.title))
	if to.get_meta("names", "") == names: return
	to.set_meta("names", names)
	for n in to.get_children(): n.queue_free()
	for a: Actor in friends: to.add_child(UI.button("Copy for " + a.title, func() -> void: main.ask("map_copy", a.id)))
