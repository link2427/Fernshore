class_name Atlas extends Module
## A map on bark that only shows where this player has been. The host keeps what everybody has seen; each computer also keeps its own.

const CELL := 320.0            # what one has seen is remembered in squares of this size
const SIGHT := Vector2(620, 400)
const TILE := 64
const ZOOMS := [3.0, 9.0, 30.0, 90.0, 300.0]      # units for each point of the map
const SIGNS := ["Camp", "Danger", "Food", "Water", "Cave", "Tracks"]
const MOST_MARKS := 60

var known := {}                # host: actor id -> {"seen": {place: true}, "marks": [[where, sign], ...]}
var mine := {"seen": {}, "marks": []}
var before := {}               # host: how many maps somebody had when they began to make one
var last := Vector2i.MAX
var focused := Vector2.INF
var route_name := ""
var map_origin := Vector2.INF
var following := ""
var places: VBoxContainer
var copy: VBoxContainer
var chart: BarkMap
var mark_box: LineEdit
var index_key := 0

func _ready() -> void:
	Items.add("bark_map", "Bark map", {"weight": 0.2})
	Items.RECIPE_NOTE["bark_map"] = ""
	Items.recipe("bark_map", {"wood": 1, "stick": 1, "fibre": 2}, {"group": "Tools"})

func begin() -> void:
	main.hud.add_screen("map", {"title": "Bark map", "key": KEY_M, "build": _build, "refresh": _refresh})
	if main.hosting: mine = of(main.me)

func clear() -> void:
	known.clear()
	before.clear()
	mine = {"seen": {}, "marks": []}
	last = Vector2i.MAX
	focused = Vector2.INF
	map_origin = Vector2.INF
	route_name = ""
	following = ""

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
			if not d is Array or d.size() not in [2, 3] or not d[0] is Vector2 or not d[1] is int or not d[0].is_finite(): return true
			if d[0].abs().x >= 199000.0 or d[0].abs().y >= 199000.0 or (d.size() == 3 and not d[2] is String): return true
			var marks: Array = of(a).marks
			if d[1] >= 0 and d[1] < SIGNS.size():
				if marks.size() >= MOST_MARKS:
					main.tell(a.id, "note", "Erase a mark to make space")
					return true
				var label: String = d[2].strip_edges().replace("\n", " ").replace("\r", " ").left(26) if d.size() == 3 else ""
				marks.append([d[0], d[1]] if label.is_empty() else [d[0], d[1], label])
			else:
				for m: Array in marks.duplicate(): if m[0].distance_to(d[0]) < 1.0: marks.erase(m)
			if a != main.me: main.tell(a.id, "map_marks", marks)
		"map_copy":
			var to: Actor = main.actors.get(d) if d is int else null
			if to == null or to == a or to.kind != "player" or not has_map(a) or to.position.distance_to(a.position) > 160.0: return true
			if not has_map(to):
				if a.bag["bark_map"] < 2:
					main.tell(a.id, "note", "Craft a spare bark map first")
					return true
				main.give(a, "bark_map", -1)
				main.gained(to, "bark_map")
				main.tell_stats(a)
				main.tell_stats(to)
			var from := of(a)
			var into := of(to)
			into.seen.merge(from.seen)
			for m: Array in from.marks: if m not in into.marks and into.marks.size() < MOST_MARKS: into.marks.append(m.duplicate())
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
func show_place(at: Vector2, title: String, species := "") -> void:
	following = species
	map_origin = at
	focused = at
	route_name = title
	if main.hud.open != "map": main.hud.toggle_screen("map")
	else:
		chart.center_on(at)
		chart.renew()

func _build() -> Control:
	if not has_map(main.me):
		var prompt := UI.prose("Craft a bark map with 1 wood, 1 stick and 2 fibre.\n\nYour route is already recorded. When you have a map, open it to name places and copy your discoveries for nearby companions.\n\n%s   Craft       %s   Field journal" % [main.hud.key_name(KEY_C), main.hud.key_name(KEY_J)], UI.INK, 400)
		return prompt
	chart = BarkMap.new()
	chart.atlas = self
	chart.main = main
	chart.custom_minimum_size = Vector2(568, 435)
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mark_box = UI.entry("", "Name this place")
	mark_box.max_length = 26
	mark_box.text_submitted.connect(func(_t: String) -> void: mark_box.release_focus())
	var mark_sign := UI.choice(SIGNS, 0, func(i: int) -> void: chart.sign = i)
	mark_sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var here := UI.button("Here", func() -> void:
		if main.me.position.x >= 199000:
			main.hud.note("Mark the surface from above ground")
			return
		chart.place(main.me.position))
	var centre := UI.button("Centre", func() -> void: chart.center_on(main.me.position if main.me.position.x < 199000 else main.island.start), "quiet")
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var zoom := UI.row([UI.icon_button("minus", func() -> void: chart.zoom_by(1, chart.size * 0.5), "Zoom out"),
		centre, UI.icon_button("plus", func() -> void: chart.zoom_by(-1, chart.size * 0.5), "Zoom in")])
	copy = UI.column([])
	places = UI.column([], 4)
	index_key = -1
	var rail := UI.column([
		UI.button("Field journal", func() -> void: main.hud.toggle_screen("journal"), "quiet", "journal"),
		zoom, UI.line(), UI.section("New mark", UI.column([mark_box, UI.row([mark_sign, here])])),
		UI.prose("Click to mark. Drag to pan. Right click a mark to erase it.", UI.QUIET, 190),
		UI.line(), places, copy])
	var side := UI.scroll(rail, 435)
	side.custom_minimum_size.x = 245.0
	return UI.row([chart, side], 14)

func _refresh(c: Control) -> void:
	if not c is BoxContainer: return
	chart.renew()
	var friends: Array = main.players().filter(func(a: Actor) -> bool: return a != main.me and a.position.distance_to(main.me.position) < 160.0)
	var key := hash([friends.map(func(a: Actor) -> Array: return [a.id, a.title]), mine.marks, mine.seen.size(), focused])
	if key == index_key: return
	index_key = key
	for box: Control in [places, copy]:
		for n in box.get_children():
			box.remove_child(n)
			n.queue_free()
	if not friends.is_empty(): copy.add_child(UI.text("SHARE KNOWLEDGE", "tiny", UI.FIRE))
	for a: Actor in friends:
		var b := UI.button("Copy for " + a.title, func() -> void: main.ask("map_copy", a.id))
		b.clip_text = true
		copy.add_child(b)
	if focused.is_finite():
		places.add_child(UI.button("Clear route", func() -> void:
			focused = Vector2.INF
			following = ""
			_refresh(c), "quiet"))
	places.add_child(UI.text("PLACES    ·    %d / %d" % [mine.marks.size(), MOST_MARKS], "tiny", UI.FIRE))
	for m: Array in mine.marks:
		var title: String = m[2] if m.size() == 3 else SIGNS[m[1]]
		_place_row(m[0], title)
	if main.island is World3:
		for m: Dictionary in main.island.marks:
			if seen(m.pos): _place_row(m.pos, m.name)
	if places.get_child_count() == 1: places.add_child(UI.prose("Mark a place to follow its bearing.", UI.QUIET, 190))

func _place_row(at: Vector2, title: String) -> void:
	var b := UI.button(title, show_place.bind(at, title), "main" if focused == at else "quiet", "pin")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.tooltip_text = "%s   ·   %d m" % [title, roundi(main.me.position.distance_to(at) / Art.M)]
	places.add_child(b)
