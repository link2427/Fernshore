class_name Story extends Module
## The journal: what was found, what was done, who died here. It belongs to the island and is the same for everybody.
## Others: main.mod.story.discover(a, "thing:amber", "Amber") on the host, once or a hundred times.

const YEAR := 48.0             # days in a year as long as there are no seasons to go by
const REGION := 26000.0
const ENOUGH := 0.75           # how much of the land counts as all of it
const SHIP := {"wood": 60, "rope": 8, "fibre": 40, "cooked_meat": 8}
const NAMES := {"wood": "wood", "rope": "rope", "fibre": "fibre", "cooked_meat": "cooked meat"}

var found := {}                # number in Lore.FOUND -> [day, who]
var seen := {}                 # what -> [title, day, who]
var done := {}                 # goal -> [day, who]
var people := []               # everybody who died for good: {"name", "from", "to", "why"}
var tally := {}                # name -> {what: how much}
var regions := {}
var year := 0.0                # years lived here
var was_year := -1.0
var since := {}                # name -> the day they came
var placed := false
var fresh := false             # something changed that the others do not know
var wait := 0.0
var was := {}
var why := {}
var gone := {}                 # who comes back as somebody new
var land_regions := 0
var reading := -1
var sailing := 0
var ending: Ending

func _ready() -> void:
	ending = Ending.new()
	main.add_child.call_deferred(ending)
	Items.recipe("ship_keel", {"wood": 12, "stick": 6}, {"group": "Building", "makes": 0})
	Items.RECIPE_NOTE["ship_keel"] = ""
	Objects.KINDS["lore"] = {
		"node": func(o: Dictionary) -> Node2D: return Caves.picture("cave_" + Lore.FOUND[o.data.n].look),
		"solid": func(o: Dictionary) -> float: return {"wreck": 70.0, "camp": 24.0, "painting0": 34.0, "painting1": 34.0, "grave": 14.0}.get(Lore.FOUND[o.data.n].look, 10.0),
		"reach": 110.0, "say": func(a: Actor, o: Dictionary) -> String:
			var far := 108.0 if Lore.FOUND[o.data.n].look == "wreck" else 64.0
			return "" if o.pos.distance_to(a.position) > far else "Look" if Lore.FOUND[o.data.n].look.begins_with("painting") else "Read",
		"use": func(a: Actor, o: Dictionary) -> void:
			if not found.has(o.data.n):
				found[o.data.n] = [main.days, a.title]
				fresh = true
			main.tell(a.id, "story_read", o.data.n)}
	Objects.KINDS["castaway_grave"] = {
		"node": func(_o: Dictionary) -> Node2D: return Caves.picture("cave_grave"), "solid": 12.0, "reach": 58.0,
		"say": func(_a: Actor, o: Dictionary) -> String: return "Take belongings" if not o.data.bag.is_empty() else o.data.name + ", day %d" % o.data.day,
		"use": func(a: Actor, o: Dictionary) -> void:
			for k: String in o.data.bag: main.gained(a, k, o.data.bag[k])
			if o.data.bag.is_empty(): return
			o.data.bag = {}
			main.mod.objects.changed(o.id)}
	Objects.KINDS["ship"] = {
		"node": func(o: Dictionary) -> Node2D: return Caves.picture("cave_ship%d" % stage(o)), "solid": 62.0, "reach": 120.0,
		"say": func(a: Actor, o: Dictionary) -> String:
			if stage(o) == 3: return "Set sail"
			for k: String in SHIP: if left_for(o, k) > 0 and a.bag.get(k, 0) > 0: return "Add " + NAMES[k]
			return "Needs " + ", ".join(SHIP.keys().filter(func(k: String) -> bool: return left_for(o, k) > 0).map(func(k: String) -> String: return "%d %s" % [left_for(o, k), NAMES[k]])),
		"use": func(a: Actor, o: Dictionary) -> void:
			if stage(o) == 3:
				main.tell(a.id, "story_sail", o.id)
				return
			for k: String in SHIP:
				var n: int = mini(mini(6, a.bag.get(k, 0)), left_for(o, k))
				if n <= 0: continue
				main.give(a, k, -n)
				o.data.have[k] = o.data.have.get(k, 0) + n
				a.body.effort(2.0)
				main.tell_all("swing", a.id)
				main.mod.sound.everywhere("hammer", o.pos)
				main.mod.craft.learn(a, "building", 1.0)
				main.mod.objects.changed(o.id)
				return}

func left_for(o: Dictionary, k: String) -> int: return SHIP[k] - o.data.have.get(k, 0)
func stage(o: Dictionary) -> int:
	var have := 0
	var need := 0
	for k: String in SHIP:
		have += o.data.have.get(k, 0)
		need += SHIP[k]
	return 3 if have >= need else 2 if have > need * 0.6 else 1 if have > need * 0.2 else 0

func begin() -> void:
	main.hud.add_screen("journal", {"title": "Journal", "key": KEY_J, "build": _build, "refresh": func(_c: Control) -> void: pass})
	main.hud.add_screen("reading", {"title": "", "build": _build_reading})
	main.hud.add_screen("sail", {"title": "Set sail?", "build": func() -> Control:
		return UI.row([UI.button("Set sail", func() -> void:
			main.ask("story_sail", sailing)
			main.hud.close_screen(), "main"), UI.button("Stay", func() -> void: main.hud.close_screen(), "quiet")])})
	if not main.hosting: return
	if not placed and main.island is World: place()
	land_regions = 0
	if main.island is World:
		for x in range(-5, 5): for y in range(-5, 5): if _is_land(Vector2i(x, y)): land_regions += 1

func clear() -> void:
	for d: Dictionary in [found, seen, done, tally, regions, since, was, why, gone]: d.clear()
	people.clear()
	year = 0.0
	was_year = -1.0
	placed = false
	fresh = false
	ending.close()

func _is_land(r: Vector2i) -> bool: return main.island.height((Vector2(r) + Vector2(0.5, 0.5)) * REGION) > 0.0

# ------------------------------------------------------------ where the old things lie
func place() -> void:
	placed = true
	var rng := RandomNumberGenerator.new()
	rng.seed = main.world_seed + 77
	for i in Lore.FOUND.size():
		var w: Array = Lore.FOUND[i].where
		var at := Vector2.INF
		if w[0] == "cave": at = _cave_spot(w[1], w[2]) if Island.cave else Vector2.INF
		else: at = shore(rng, w[1], w[2]) if w[0] == "beach" else _dry(rng, w[1], w[2])
		if at != Vector2.INF: main.mod.objects.add("lore", at, {"n": i})

func _dry(rng: RandomNumberGenerator, least: float, most: float) -> Vector2:
	var next_best := Vector2.INF
	for i in 300:
		var p: Vector2 = main.island.land_near(rng, main.island.start, least, most)
		if p == Vector2.INF or not main.island.walkable(p): continue
		if main.island.height(p) > 0.1 and main.island.near(p, 100.0).is_empty(): return p
		if next_best == Vector2.INF: next_best = p
	return next_best

## A beach some way from the first one
func shore(rng: RandomNumberGenerator, least: float, most: float) -> Vector2:
	var from: Vector2 = main.island.start
	for i in 3000:
		var p := from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(least, most * (1.0 + i / 200.0))
		var h: float = main.island.height(p)
		if h > 0.02 and h < 0.085 and main.island.walkable(p) and main.island.ground(p) == Island.SAND: return p
	return from

## `far` chambers towards the middle of a level, from below the first way in
func _cave_spot(l: int, far: int) -> Vector2:
	var c: Cave = Island.cave
	var at := c.first if l < 3 else Vector2i((Vector2.from_angle(0.6) * 2.6).round())
	if l == 2:      # start under the closest way down
		var best := INF
		for x in range(-Cave.HALF[1], Cave.HALF[1] + 1):
			for y in range(-Cave.HALF[1], Cave.HALF[1] + 1):
				var s := Vector2i(x, y)
				if c.has_link(s) and Vector2(s).distance_to(Vector2(c.first)) < best:
					best = Vector2(s).distance_to(Vector2(c.first))
					at = s
	if l == 3: at = Vector2i((Vector2.from_angle(0.6 + far * 0.9) * minf(4.0, 1.5 + far * 0.3)).round())
	else: for i in far: at = c.inward(l, at)
	var m := c.landing(l, at, 0.0) + Vector2(0, -10)
	for i in 60:      # against a wall if there is one close
		var p := c.middle(l, at) + Vector2.from_angle(i * 2.4) * (110.0 + i * 5.0)
		if c.room(p) > 24.0 and c.room(p) < 60.0 and c.pools(p, l, at) < -0.2 and c.room(p + Vector2(0, -60)) < 10.0 and main.island.near(p + Vector2(0, 25), 70.0).is_empty(): return p
	return m

# ------------------------------------------------------------ host: watching what happens
func note(a: Actor, what: String, n := 1.0) -> void:
	var s: Dictionary = tally.get_or_add(a.title, {})
	s[what] = s.get(what, 0.0) + n

func discover(a: Actor, what: String, title: String) -> void:
	if seen.has(what): return
	seen[what] = [title, main.days, a.title]
	fresh = true
	if not what.begins_with("item:"): main.tell_all("note", "Found: " + title)

func complete(goal: String, a: Actor) -> void:
	if done.has(goal): return
	done[goal] = [main.days, a.title]
	fresh = true
	share()
	main.tell_all("story_end", goal)

func host_tick() -> void:
	var y: float = main.mod.sky.year_part
	if was_year >= 0.0 and y != was_year: year += fposmod(y - was_year, 1.0) if fposmod(y - was_year, 1.0) < 0.5 else 0.0
	elif y == 0.0: year = maxf(year, (main.days - 1 + main.clock - 0.3) / YEAR)
	was_year = y
	for a: Actor in main.players():
		if not since.has(a.title):
			since[a.title] = main.days
			fresh = true
		if a.dead: continue
		_watch(a)
	if year >= 1.0 and not main.players().is_empty(): complete("year", main.players()[0])
	wait -= 0.5
	if fresh or wait <= 0.0:
		wait = 10.0
		share()

func share() -> void:
	fresh = false
	main.tell_all("story", save_world())

func _watch(a: Actor) -> void:
	var p := a.position
	var gap: float = p.distance_to(was.get(a.id, p))
	if gap < 400.0: note(a, "walked", gap / Art.M)
	was[a.id] = p
	var c: Cave = Island.cave
	if c and c.zone(p):
		var l := c.level(p)
		var sort := c.biome(p)
		var s: Dictionary = tally.get_or_add(a.title, {})
		s["depth"] = maxf(s.get("depth", 0.0), [0.0, 40.0, 160.0, 420.0][l])
		note(a, "below", 0.5)
		discover(a, "cave:%d" % sort, Cave.TITLES[sort])
		if l == 3: complete("deep", a)
	elif main.island is World:
		var h: float = main.island.climate(p)
		if h > 0.36: discover(a, "land:snow", "The snowfields")
		elif h < -0.35: discover(a, "land:dry", "The dry plains")
		elif main.island.ground(p) == Island.FOREST: discover(a, "land:forest", "The deep forest")
		var r := Vector2i((p / REGION).floor())
		if not regions.has(r):
			regions[r] = true
			fresh = true
			if land_regions > 0 and seen_land() >= ENOUGH: complete("map", a)
	for b: Actor in main.actors.values():
		if b.kind != "player" and not seen.has("beast:" + b.kind) and b.position.distance_to(p) < 260.0: discover(a, "beast:" + b.kind, Species.of(b.kind).name)

func seen_land() -> float:
	return regions.keys().filter(_is_land).size() / maxf(1.0, land_regions)

func hurt_player(_a: Actor, n: float, how: Dictionary) -> float:
	var kind: String = how.get("kind", "")
	var by: Actor = how.get("by")
	why[_a.id] = Species.of(by.kind).name if by and by.kind != "player" else {"fall": "Fall", "drown": "Drowned", "air": "Bad air", "crush": "Falling rock", "burn": "Burns", "cold": "Cold", "blood": "Blood loss", "": "Hunger"}.get(kind, kind.capitalize())
	return n

func hurt_animal(a: Actor, n: float, by: Actor, _how: Dictionary) -> float:
	if by: a.set_meta("by", by.id)
	return n

func gathered(a: Actor, t: Dictionary) -> void:
	note(a, "gathered")
	var item: String = Items.THINGS[t.kind].gives
	discover(a, "item:" + item, Items.NAMES[item])
func ate(a: Actor, _what: String) -> void: note(a, "meals")
func made(a: Actor, what: String) -> void:
	note(a, "made")
	if what == "ship_keel": _keel(a)

func _keel(a: Actor) -> void:
	var at := a.position + a.ahead() * 90.0
	var sea := false
	for i in 12: sea = sea or main.island.height(at + Vector2.from_angle(i * TAU / 12.0) * 190.0) < -0.03
	if below(at) or not sea or not main.island.walkable(at):
		main.tell(a.id, "note", "Needs a beach")
		for k: String in Items.RECIPES.ship_keel: main.give(a, k, Items.RECIPES.ship_keel[k])
		return
	main.mod.objects.add("ship", at, {"have": {}})

func below(p: Vector2) -> bool: return Island.cave != null and Island.cave.zone(p)

func died(a: Actor) -> void:
	if a.kind != "player":
		if a.has_meta("by") and main.actors.has(a.get_meta("by")):
			var by: Actor = main.actors[a.get_meta("by")]
			note(by, "kills")
			if a.kind == "old_king" or a.traits.get("king", false): complete("king", by)
		return
	note(a, "deaths")
	if not main.mod.rules.set_to.permadeath: return
	var life := {"name": a.title, "from": since.get(a.title, 1), "to": main.days, "why": why.get(a.id, "")}
	people.append(life)
	gone[a.title] = true
	main.mod.objects.add("castaway_grave", main.island.slide(a.position, Vector2(0, 20)), {"name": a.title, "day": main.days, "bag": a.bag.duplicate()})
	a.bag.clear()
	a.hold = ""
	share()
	main.tell(a.id, "story_lost", life)

## Death is for good: somebody else wakes up on another beach, with nothing, and finds what is left
func revived(a: Actor) -> void:
	if not gone.has(a.title): return
	gone.erase(a.title)
	a.bag.clear()
	a.hold = ""
	a.traits.clear()
	a.body = Body.new()
	a.camp = Vector2.INF
	since[a.title] = main.days
	var rng := RandomNumberGenerator.new()
	rng.seed = main.world_seed + people.size() * 31
	var at := shore(rng, 900.0, 4200.0)
	a.camp = at
	a.position = at
	a.goal = at
	main.mod.caves.send.call_deferred(a, at)
	fresh = true

func asked(a: Actor, what: String, d: Variant) -> bool:
	if what != "story_sail": return false
	var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
	if not o.is_empty() and o.kind == "ship" and stage(o) == 3 and o.pos.distance_to(a.position) < 300.0: complete("ship", a)
	return true

# ------------------------------------------------------------ everybody
func told(what: String, d: Variant) -> bool:
	match what:
		"story": if not main.hosting: load_world(d)
		"story_read":
			reading = d
			if main.hud.open == "reading": main.hud.close_screen()
			main.hud.screens["reading"].title = Lore.FOUND[d].title
			main.hud.toggle_screen("reading")
		"story_sail":
			sailing = d
			if main.hud.open != "sail": main.hud.toggle_screen("sail")
		"story_end":
			main.hud.close_screen()
			var g: Dictionary = Lore.GOALS[d]
			ending.show_end(g.end, g.text, _numbers(main.me.title if main.me.title != "" else main.my_name), [["Leave the island", func() -> void: main.stop(), "main"], ["Stay", ending.close, "quiet"]] if d == "ship" else [["Go on", ending.close, "main"]])
		"story_lost":
			main.hud.close_screen()
			ending.show_end(d.name, Lore.LOST, [["Days", str(d.to - d.from + 1)], ["Cause", d.why]] + _numbers(d.name), [["Wake up", ending.close, "main"]])
		_: return false
	return true

func _numbers(name: String) -> Array:
	var s: Dictionary = tally.get(name, {})
	var list := []
	for k: Array in [["walked", "Walked", "%.1f km", 0.001], ["kills", "Animals killed", "%d", 1.0], ["gathered", "Gathered", "%d", 1.0], ["made", "Made", "%d", 1.0], ["meals", "Meals", "%d", 1.0], ["below", "Underground", "%d min", 1.0 / 60.0], ["depth", "Deepest", "%d m", 1.0], ["deaths", "Deaths", "%d", 1.0]]:
		if s.get(k[0], 0.0) > 0.0: list.append([k[1], k[2] % (s[k[0]] * k[3])])
	return list

func save_world() -> Variant:
	return {"found": found, "seen": seen, "done": done, "people": people, "stats": tally, "regions": regions.keys(), "year": year, "since": since, "placed": placed, "gone": gone, "land": land_regions}.duplicate(true)

func load_world(d: Variant) -> void:
	found = d.found.duplicate()
	seen = d.seen.duplicate(true)
	for slot: String in Species.ORDER:
		var key := "beast:" + slot
		if seen.has(key): seen[key][0] = Species.of(slot).name
	done = d.done.duplicate()
	people = d.people.duplicate(true)
	tally = d.stats.duplicate(true)
	regions.clear()
	for r: Vector2i in d.regions: regions[r] = true
	year = d.year
	since = d.since.duplicate()
	placed = d.placed
	gone = d.gone.duplicate()
	land_regions = d.land

func world_for(_a: Actor) -> Variant: return save_world()
func world_got(d: Variant) -> void: load_world(d)

# ------------------------------------------------------------ the journal on the screen
func progress(goal: String) -> float:
	if done.has(goal): return 1.0
	match goal:
		"year": return clampf(year, 0.0, 0.99)
		"map": return clampf(seen_land() / ENOUGH, 0.0, 0.99) if land_regions > 0 else 0.0
		"deep": return clampf(tally.values().reduce(func(m: float, s: Dictionary) -> float: return maxf(m, s.get("depth", 0.0)), 0.0) / 420.0, 0.0, 0.99)
		"ship":
			var ships: Array = main.mod.objects.of("ship")
			if ships.is_empty(): return 0.0
			var have := 0.0
			for k: String in SHIP: have += float(ships[0].data.have.get(k, 0)) / SHIP[k] / SHIP.size()
			return clampf(0.1 + have * 0.89, 0.0, 0.99)
	return 0.0

func _build() -> Control:
	var goals := []
	for k: String in Lore.GOALS:
		var side: Control = UI.text("Day %d" % done[k][0], "small", UI.GOOD) if done.has(k) else UI.bar(progress(k), 1.0)
		goals.append(UI.field(Lore.GOALS[k].title, side))
	var notes := []
	for i in Lore.FOUND.size():
		if not found.has(i): continue
		var b := UI.button(Lore.FOUND[i].title, func() -> void: told("story_read", i), "quiet")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		notes.append(b)
	var things := []
	for k: String in seen: things.append(UI.field(seen[k][0], UI.text("Day %d" % seen[k][1], "small", UI.QUIET)))
	var dead := []
	for i in people.size():
		var p: Dictionary = people[i]
		dead.append(UI.field(p.name, UI.text("Day %d to %d   %s" % [p.from, p.to, p.why], "small", UI.QUIET)))
	var numbers := []
	for name: String in tally:
		if tally.size() > 1: numbers.append(UI.text(name, "heading"))
		for n: Array in _numbers(name): numbers.append(UI.field(n[0], UI.text(n[1])))
	var pages := []
	for p: Array in [["Goals", goals, ""], ["Writings", notes, "Nothing found yet"], ["Discoveries", things, "Nothing found yet"], ["Graves", dead, "Nobody died here"], ["Statistics", numbers, "Nothing yet"]]:
		var kids: Array = p[1] if not p[1].is_empty() else [UI.text(p[2], "body", UI.QUIET)]
		var s := UI.scroll(UI.column(kids), 330.0)
		s.custom_minimum_size.x = 500.0
		pages.append([p[0], s])
	return UI.tabs(pages)

func _build_reading() -> Control:
	var l := UI.text(Lore.FOUND[reading].text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 460.0
	return UI.column([l, UI.button("Close", func() -> void: main.hud.close_screen(), "quiet")], 16)
