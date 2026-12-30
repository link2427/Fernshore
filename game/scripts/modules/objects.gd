class_name Objects extends Module
## Things people put in the world: buildings, workstations, snares, dropped goods, boats, nests, graves.
## Everybody knows all of them, the host saves them, and they are only drawn near the player.
##
## Register a kind once, in your module's _ready():
##   Objects.KINDS["snare"] = {
##     "node": func(o: Dictionary) -> Node2D: ...,         # draws it; o is {"id", "kind", "pos", "data"}
##     "change": func(n: Node2D, o: Dictionary) -> void,   # optional: data changed, without this the node is made anew
##     "solid": 0.0,                                       # optional: how wide it blocks the way, in units. May be a Callable(o) -> float
##     "reach": 46.0,                                      # optional: how near one has to be
##     "say": func(a: Actor, o: Dictionary) -> String,     # optional: what a click does; "" for nothing. Runs on every side
##     "use": func(a: Actor, o: Dictionary) -> void,       # optional, host
##     "hurt": func(o: Dictionary, n: float, by: Actor) -> void,  # optional, host: somebody hits it
##   }
static var KINDS := {}
const SHOW := 1700.0
const HIDE := 2100.0
const CELL := 256.0

var all := {}                  # id -> {"id", "kind", "pos", "data"}
var nodes := {}
var cells := {}
var next_id := 1
var look := 0.0

func clear() -> void:
	for id: int in all.keys(): _drop(id)
	next_id = 1

# ---- host
func add(kind: String, at: Vector2, data := {}) -> int:
	var id := next_id
	next_id += 1
	main.tell_all("obj", [id, kind, at, data])
	return id

## Tell everybody after changing o.data
func changed(id: int) -> void:
	if all.has(id): main.tell_all("obj_data", [id, all[id].data])

func move(id: int, at: Vector2) -> void: main.tell_all("obj_move", [id, at])
func remove(id: int) -> void: main.tell_all("obj_gone", id)

# ---- everybody
func cell(p: Vector2) -> Vector2i: return Vector2i((p / CELL).floor())

func near(p: Vector2, far: float, kind := "") -> Array:      # nearest first
	var found := []
	var a := cell(p - Vector2(far, far))
	var b := cell(p + Vector2(far, far))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for id: int in cells.get(Vector2i(x, y), []):
				var o: Dictionary = all[id]
				if (kind == "" or o.kind == kind) and o.pos.distance_to(p) <= far: found.append(o)
	found.sort_custom(func(m: Dictionary, n: Dictionary) -> bool: return m.pos.distance_squared_to(p) < n.pos.distance_squared_to(p))
	return found

func of(kind: String) -> Array: return all.values().filter(func(o: Dictionary) -> bool: return o.kind == kind)

func solid(o: Dictionary) -> float:
	var s: Variant = KINDS.get(o.kind, {}).get("solid", 0.0)
	return s.call(o) if s is Callable else s

func _put(id: int, kind: String, at: Vector2, data: Dictionary) -> void:
	_drop(id)
	all[id] = {"id": id, "kind": kind, "pos": at, "data": data}
	cells.get_or_add(cell(at), []).append(id)
	next_id = maxi(next_id, id + 1)
	look = 0.0

func _drop(id: int) -> void:
	if not all.has(id): return
	cells[cell(all[id].pos)].erase(id)
	all.erase(id)
	_hide(id)

func _hide(id: int) -> void:
	if nodes.has(id):
		nodes[id].queue_free()
		nodes.erase(id)

func _show(o: Dictionary) -> void:
	var k: Dictionary = KINDS.get(o.kind, {})
	if nodes.has(o.id) or not k.has("node"): return
	var n: Node2D = k.node.call(o)
	n.position = o.pos
	main.entities.add_child(n)
	nodes[o.id] = n

func step(dt: float) -> void:
	look -= dt
	if look > 0.0 or main.me == null: return
	look = 0.4
	for o: Dictionary in near(main.me.position, SHOW): _show(o)
	for id: int in nodes.keys():
		if all[id].pos.distance_to(main.me.position) > HIDE: _hide(id)

func told(what: String, d: Variant) -> bool:
	match what:
		"obj": _put(d[0], d[1], d[2], d[3])
		"obj_data":
			if not all.has(d[0]): return true
			var o: Dictionary = all[d[0]]
			o.data = d[1]
			if nodes.has(o.id):
				if KINDS[o.kind].has("change"): KINDS[o.kind].change.call(nodes[o.id], o)
				else:
					_hide(o.id)
					_show(o)
		"obj_move":
			if not all.has(d[0]): return true
			var o: Dictionary = all[d[0]]
			cells[cell(o.pos)].erase(o.id)
			o.pos = d[1]
			cells.get_or_add(cell(o.pos), []).append(o.id)
			if nodes.has(o.id): nodes[o.id].position = o.pos
		"obj_gone": _drop(d)
		_: return false
	return true

func reach(a: Actor) -> Dictionary:
	for o: Dictionary in near(a.position, 90.0):
		var r := offer(a, o)
		if not r.is_empty(): return r
	return {}

func offer(a: Actor, o: Dictionary) -> Dictionary:
	var k: Dictionary = KINDS.get(o.kind, {})
	var d: float = o.pos.distance_to(a.position)
	if not k.has("say") or d > k.get("reach", 46.0): return {}
	var t: String = k.say.call(a, o)
	return {"do": "object", "id": o.id, "say": t, "near": d} if t != "" else {}

func use(a: Actor, r: Dictionary) -> bool:
	if r.do != "object": return false
	var o: Dictionary = all.get(r.id, {})
	if not o.is_empty() and KINDS[o.kind].has("use"): KINDS[o.kind].use.call(a, o)
	return true

func save_world() -> Variant: return [next_id, all.values().map(func(o: Dictionary) -> Array: return [o.id, o.kind, o.pos, o.data])]
func load_world(d: Variant) -> void:
	for o: Array in d[1]: _put(o[0], o[1], o[2], o[3])
	next_id = d[0]
func world_for(_a: Actor) -> Variant: return save_world()
func world_got(d: Variant) -> void: load_world(d)
