class_name Tracks extends Module
## Footprints and blood. The host keeps them all; everybody gets those near them. Crouch and click one to read it.
## Others may use: bleed(at, much).

const MOST := 2600
const LAST := 520.0            # seconds a footprint can be seen
const SHOW := 760.0
const CELL := 200.0
const TOLD := 9                # numbers for one print on the way to a friend

var all := {}                  # id -> [kind, place, angle, when, pace 0-2, limp, blood 0-3, size, animal, left or right]
var cells := {}
var next_id := 1
var ground: Node2D
var follow := 0                # the animal whose trail was read last
var redraw := 0.0
var card: PanelContainer
var card_for := 0.0
# host
var last := {}                 # animal -> [where its last print is, side]
var knows := {}                # player -> prints they have

func begin() -> void:
	# A session spent in the editor or field guide never needs a track layer.
	if ground: return
	ground = Node2D.new()
	ground.z_index = -7
	ground.draw.connect(_draw_prints)
	main.add_child(ground)

func clear() -> void:
	all.clear()
	if ground: ground.queue_redraw()
	cells.clear()
	last.clear()
	knows.clear()
	follow = 0
	if card: card.queue_free()
	card = null

func now() -> float: return (main.days + main.clock) * main.DAY

func _add(id: int, p: Array) -> void:
	all[id] = p
	cells.get_or_add(Vector2i((p[1] / CELL).floor()), []).append(id)
	# In the island a stain lies on the soil itself, under whoever stands there
	if p[6] > 0 and main.get("wild") and main.wild.visible and now() - p[3] < 60.0:
		for i in p[6]: main.mod.fx.mark("blood", p[1] + Vector2.from_angle(id * 1.7 + i * 2.3) * (2.0 + i * 5.0), Vector2.RIGHT, 0.35 + 0.22 * ((id + i) % 3))

func _drop(id: int) -> void:
	if not all.has(id): return
	var c := Vector2i((all[id][1] / CELL).floor())
	cells[c].erase(id)
	if cells[c].is_empty(): cells.erase(c)
	all.erase(id)

func near(p: Vector2, far: float) -> Array:
	var found := []
	var a := Vector2i(((p - Vector2(far, far)) / CELL).floor())
	var b := Vector2i(((p + Vector2(far, far)) / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for id: int in cells.get(Vector2i(x, y), []):
				if all[id][1].distance_squared_to(p) <= far * far: found.append(id)
	return found

# ------------------------------------------------------------ host
func _leave(kind: String, at: Vector2, way: float, pace: int, limp: float, blood: int, size: float, who: int, side: int) -> void:
	if all.size() >= MOST: _drop(all.keys()[0])
	_add(next_id, [kind, at, way, now(), pace, limp, blood, size, who, side])
	next_id += 1

## Host: blood on the ground, from whoever
func bleed(at: Vector2, much: float) -> void:
	_leave("", at + Vector2.from_angle(randf() * TAU) * 8.0, randf() * TAU, 0, 0.0, clampi(ceili(much * 3.0), 1, 3), 1.0, 0, 0)
	if main.animals == null: return
	for a: Actor in main.animals.near(at, 1400.0):      # the hungry come to see
		if a.kind == "player" or a.dead or not (Species.hunter(a.kind) or Species.of(a.kind).temper == "scavenge") or a.mind.is_empty() or a.mind.full > 60.0: continue
		if a.position.distance_to(at) < Species.of(a.kind).smells * (0.6 + much):
			a.mind.heard = at
			a.mind.heard_for = 14.0

func host_tick() -> void:
	for a: Actor in main.actors.values():
		if a.dead: continue
		if a.kind == "player":
			if (a.traits.get("bleeding", 0.0) > 0.0 or a.hp < 25.0) and a.moving and randf() < 0.3: bleed(a.position, 0.3)
			continue
		if not a.moving or a.traits.get("alt", 0) > 0 or a.mind.get("near", INF) > 1500.0: continue
		var s := Species.of(a.kind)
		var l: Array = last.get(a.id, [Vector2.INF, 0])
		if l[0] != Vector2.INF and l[0].distance_to(a.position) < maxf(24.0, s.wide * 2.0): continue
		last[a.id] = [a.position, 1 - l[1]]
		var g: int = main.island.ground(a.position)
		if g in [Island.DEEP, Island.SHALLOW, Island.POND, Island.RIVER]: continue
		_leave(a.kind, a.position, a.ahead().angle(), 2 if a.running else 1, a.mind.get("limp", 0.0), clampi(ceili(a.mind.get("blood", 0.0) * 3.0), 0, 3), a.traits.get("size", 1.0), a.id, l[1])
		if a.mind.get("blood", 0.0) > 0.25 and randf() < 0.12: bleed(a.position, a.mind.blood * 0.5)
	var old := now() - LAST
	var wash: float = main.mod.sky.rain * 6.0
	for id: int in all.keys().slice(0, 30):
		if all[id][3] < old: _drop(id)
	for i in int(wash):
		if not all.is_empty(): _drop(all.keys()[randi() % all.size()])
	for id: int in last.keys():
		if not main.actors.has(id): last.erase(id)
	for p: Actor in main.players():
		if p.id == 1: continue
		var has: Dictionary = knows.get_or_add(p.id, {})
		if has.size() > 5000: has.clear()
		var list := PackedInt32Array()
		for id: int in near(p.position, SHOW):
			if has.has(id): continue
			has[id] = true
			var t: Array = all[id]
			list.append_array([id, Species.index.get(t[0], -1), roundi(t[1].x), roundi(t[1].y), roundi(t[2] * 100.0), roundi(now() - t[3]), t[4] | roundi(t[5] * 7.0) << 2 | t[6] << 6 | t[9] << 8, roundi(t[7] * 100.0), t[8]])
			if list.size() >= TOLD * 80: break
		if not list.is_empty(): main.tell(p.id, "tracks", list)

func _read(a: Actor, print_id: int) -> void:
	var t: Array = all[print_id]
	var s := Species.of(t[0])
	var skill: float = maxf(main.mod.craft.skill(a, "tracking"), 0.6 if a.traits.get("tracker", false) else 0.0)
	var hours: float = (now() - t[3]) / main.DAY * 24.0
	var r := {"who": s.name if skill >= 0.08 or t[0] == "fernback" else "Huge animal" if s.mass > 7.0 else "Large animal" if s.mass > 2.5 else "Small animal", "animal": t[8], "way": t[2]}
	r["left"] = ("%d h ago" % maxi(1, roundi(hours)) if hours >= 1.0 else "%d min ago" % (maxi(1, roundi(hours * 12.0)) * 5)) if skill >= 0.2 else "Fresh" if hours < 2.0 else "Old"
	if skill >= 0.32: r["pace"] = "Running" if t[4] == 2 else "Walking"
	if skill >= 0.32 and t[7] < 0.85: r["age"] = "Young"
	if skill >= 0.45 or t[6] > 1: r["wound"] = "Bleeding" if t[6] > 0 else "Limping" if t[5] > 0.15 else "None"
	if skill >= 0.6:
		var others := {}
		for id: int in near(a.position, 260.0):
			if all[id][0] == t[0] and absf(all[id][3] - t[3]) < 60.0: others[all[id][8]] = true
		r["count"] = others.size()
	main.mod.craft.learn(a, "tracking", 1.0)
	main.tell(a.id, "tracks_read", r)

# ------------------------------------------------------------ everybody
func told(what: String, d: Variant) -> bool:
	if what == "tracks_read":
		follow = d.animal
		_show_card(d)
		return true
	if what != "tracks": return false
	for i in range(0, d.size(), TOLD):
		_drop(d[i])
		var kind: String = Species.ids[d[i + 1]] if d[i + 1] >= 0 and d[i + 1] < Species.ids.size() else ""
		_add(d[i], [kind, Vector2(d[i + 2], d[i + 3]), d[i + 4] / 100.0, now() - d[i + 5], d[i + 6] & 3, (d[i + 6] >> 2 & 15) / 7.0, d[i + 6] >> 6 & 3, d[i + 7] / 100.0, d[i + 8], d[i + 6] >> 8 & 1])
	if all.size() > MOST: _drop(all.keys()[0])
	return true

func reach(a: Actor) -> Dictionary:
	if not main.mod.hunt.crouch_of(a): return {}
	var best := 0
	var far := 46.0
	for id: int in near(a.position, far):
		if all[id][0] != "" and all[id][1].distance_to(a.position) < far:
			far = all[id][1].distance_to(a.position)
			best = id
	if best == 0: return {}
	return {"do": "track", "say": "Read tracks", "id": best, "pos": all[best][1], "near": 48.0}

func use(a: Actor, r: Dictionary) -> bool:
	if r.do != "track": return false
	_read(a, r.id)
	return true

func _show_card(d: Dictionary) -> void:
	if card: card.queue_free()
	var side: String = ["East", "South-east", "South", "South-west", "West", "North-west", "North", "North-east"][posmod(roundi(d.way / (PI / 4.0)), 8)]
	var rows := [UI.text(d.who, "heading"), UI.field("Left", UI.text(d.left)), UI.field("Heading", UI.text(side))]
	for k: Array in [["age", "Age"], ["pace", "Pace"], ["wound", "Wound"], ["count", "Animals"]]:
		if d.has(k[0]): rows.append(UI.field(k[1], UI.text(str(d[k[0]]))))
	card = UI.card(UI.column(rows, 3))
	card.custom_minimum_size.x = 190
	main.hud.game.add_child(card)      # under the dial; short messages go by further down
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_top = 112
	card.offset_bottom = 112
	card_for = 7.0

func step(dt: float) -> void:
	if card:
		card_for -= dt
		if card_for <= 0.0:
			card.queue_free()
			card = null
	redraw -= dt
	if redraw > 0.0 or main.me == null: return
	redraw = 0.25
	if not main.hosting:
		for id: int in all.keys().slice(0, 40):
			if all[id][3] < now() - LAST: _drop(id)
	ground.queue_redraw()

func _draw_prints() -> void:
	if main.me == null or not main.playing: return
	var close: bool = main.mod.hunt.crouch_of(main.me)
	var strong := 0.62 if close else 0.30
	var real: bool = main.wild != null and main.wild.visible
	var t0 := now()
	for id: int in near(main.viewed(), SHOW):
		var t: Array = all[id]
		var fade := clampf(1.0 - (t0 - t[3]) / LAST, 0.0, 1.0)
		if fade <= 0.0: continue
		var point: Vector2 = main.get_canvas_transform().affine_inverse() * main.screen_point(t[1])
		var c := Color(0.10, 0.075, 0.05, strong * fade)
		if t[8] == follow and follow != 0: c = Color(0.85, 0.62, 0.22, 0.75 * fade)
		if t[6] > 0 and not (main.get("wild") and main.wild.visible):
			for i in t[6] * 2: ground.draw_circle(point + Vector2.from_angle(id * 1.7 + i * 2.3) * (3.0 + i * 2.6), 1.6 + (id + i) % 3 * 0.8, Color(0.34, 0.03, 0.025, 0.75 * fade))
		if t[0] == "": continue
		var s: Dictionary = Species.ALL[t[0]]
		var size: float = clampf(s.wide * 0.22, 1.8, 11.0) * t[7]
		var way: Vector2 = main.view.to_screen(Vector2.from_angle(t[2]))
		if real and main.view.depth() > 0.0:
			var near_by: float = main.wild.scale_at(t[1]) / (Art.M * main.camera.zoom.x)      # smaller further away
			if near_by < 0.35: continue
			size *= near_by
		var out: Vector2 = way.orthogonal() * s.wide * 0.42 * t[7] * (1.0 if t[9] == 1 else -1.0)
		var p: Vector2 = point + out
		match s.print:
			"pad":
				ground.draw_circle(p, size, c)
				for k in 3: ground.draw_circle(p + way.rotated((k - 1) * 0.6) * size * 1.35, size * 0.32, c)
				ground.draw_circle(point - out - way * s.wide * 0.9, size * 0.9, c)
			"hand":
				ground.draw_circle(p, size * 0.6, c)
				for k in 4: ground.draw_line(p, p + way.rotated((k - 1.5) * 0.42) * size * 2.3, c, maxf(1.0, size * 0.3))
			_: for k in 3: ground.draw_line(p - way * size * 0.4, p + way.rotated((k - 1) * 0.5) * size * (2.2 if k == 1 else 1.8), c, maxf(1.0, size * 0.42))
