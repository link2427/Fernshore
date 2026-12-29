class_name Rivers extends Module
## Survey only reaches changed by players. The host owns the water budget, catches
## and building costs. Joining and loading an island both restore the same chart.

const JOBS := {
	"channel": {"name": "Channel", "dig": true, "need": {}, "icon": "river_channel", "tip": "Cut adjoining sections from a river to the edge of a field. Water follows the lowest bed."},
	"ditch": {"name": "Drainage ditch", "dig": true, "need": {}, "icon": "river_ditch", "tip": "Draw off standing water. Run the ditch to a lower bank to drain it."},
	"reservoir": {"name": "Reservoir", "dig": true, "need": {}, "icon": "river_reservoir", "tip": "Dig adjoining basins to store rain and river water. Feed them through a channel."},
	"dam": {"name": "Dam", "dig": false, "need": {"stone": 4, "wood": 2}, "icon": "river_dam", "tip": "Span the stream with dam sections. Water can still escape around the ends or over the crest."},
	"sluice": {"name": "Sluice gate", "dig": false, "need": {"wood": 3, "rope": 1}, "icon": "river_sluice", "tip": "Set in a dam or watercourse. Press E nearby to release water or close the gate."},
	"weir": {"name": "Fish weir", "dig": false, "need": {"stick": 5, "fibre": 3}, "icon": "river_weir", "tip": "Intercept fish swimming upstream in spring and autumn. Press E to take the catch."},
	"waterwheel": {"name": "Waterwheel", "dig": false, "need": {"wood": 5, "rope": 2, "stone": 2}, "icon": "river_waterwheel", "tip": "Power a workbench, mill, loom, forge or smithy within 6 m. More current makes work faster."},
	"remove": {"name": "Take down", "dig": true, "need": {}, "icon": "axe", "tip": "Fill a cut or dismantle a structure. Salvage some building materials."},
}
const ARM := 155.0
const SHAFT := 6.0
const CUTS := ["channel", "ditch", "reservoir"]
var flow := RiverFlow.new()
var mode := ""
var menu: RiverMenu
var view: Node
var survey: PanelContainer
var reading: Label
var past := 0.0
var send_wait := 0.0
var last_chart := {}
var read_wait := 0.0
var last_cell := Vector2i.ZERO
var reason := ""

func _attach() -> void:
	if flow.island != main.island:
		flow.configure(main.island)
		main.island.waterways = flow

func begin() -> void:
	_attach()
	past = main.mod.build.now()
	menu = RiverMenu.new(self)
	main.hud.add_screen("rivers", {"title": "Riverworks", "key": KEY_Y, "sign": "water", "build": menu.make, "refresh": menu.refresh})
	if DisplayServer.get_name() == "headless": return
	reading = UI.text("", "small")
	survey = UI.card(reading)
	survey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	survey.hide()
	main.hud.game.add_child(survey)

func clear() -> void:
	if is_instance_valid(view): view.queue_free()
	if survey: survey.queue_free()
	view = null
	survey = null
	reading = null
	mode = ""
	menu = null
	if flow.island: flow.island.waterways = null
	flow.configure(null)
	last_chart.clear()
	send_wait = 0.0
	read_wait = 0.0

func save_world() -> Variant: return flow.pack() if not flow.works.is_empty() else null
func load_world(d: Variant) -> void:
	_attach()
	flow.unpack(d)

func world_got(d: Variant) -> void: load_world(d)
func world_for(_a: Actor) -> Variant: return save_world()

func told(what: String, d: Variant) -> bool:
	if what != "river_chart": return false
	if not main.hosting: flow.unpack(d)
	return true

func _send() -> void:
	if main.multiplayer.get_peers().is_empty(): return
	var chart := flow.pack()
	if chart == last_chart: return
	last_chart = chart
	for peer: Actor in main.players():
		if peer.id != 1: main.tell(peer.id, "river_chart", chart)

func host_tick() -> void:
	var now: float = main.mod.build.now()
	if flow.works.is_empty():
		past = now
		return
	if now - past < 0.96: return
	var sky: Weather = main.mod.sky
	flow.step(now - past, sky.season, 0.0, sky._power("flood") - sky.sinks() * 1.15, sky.weather_at)
	past = now
	send_wait -= 1.0
	if send_wait <= 0.0:
		send_wait = 2.0
		_send()

## A bench connects to the strongest turning wheel in reach of a six metre shaft.
func power(p: Vector2) -> float:
	if flow.works.is_empty(): return 0.0
	var best := 0.0
	var at := RiverFlow.cell(p)
	# The projected grid has 2 m and 1.54 m sides. Measure the shaft in
	# world metres so rotating a workshop won't change its reach.
	var limit := SHAFT * Art.M
	var span := Vector2i((Vector2.ONE * limit / Buildings.CELL).ceil())
	for x in range(-span.x, span.x + 1):
		for y in range(-span.y, span.y + 1):
			var c := at + Vector2i(x, y)
			if not flow.works.has(c) or flow.works[c].kind != "waterwheel": continue
			var q := RiverFlow.center(c)
			if p.distance_squared_to(q) <= limit * limit: best = maxf(best, flow.power(q))
	return best

func choose(id: String) -> void:
	if not JOBS.has(id): return
	main.mod.build.stop_placing()
	main.hud.close_screen()
	mode = id
	read_wait = 0.0

func press(code: Key) -> bool:
	if code != KEY_ESCAPE or mode == "": return false
	mode = ""
	return true

func mouse(e: InputEventMouseButton, aim: Vector2) -> bool:
	if mode == "" or not e.pressed or main.hud.typing(): return false
	if e.button_index == MOUSE_BUTTON_RIGHT:
		mode = ""
		return true
	if e.button_index != MOUSE_BUTTON_LEFT: return false
	var point: Vector2 = main.me.position + aim
	if e.position != Vector2.ZERO:
		point = main.wild.pick(e.position, 0.0) if main.wild and main.wild.visible else main.pointer()
	var c := RiverFlow.cell(point)
	var error := problem(main.me, mode, c)
	if error != "": main.hud.note(error)
	else: main.ask("river_work", [mode, c])
	return true

func step(dt: float) -> void:
	if mode != "" and (main.me.dead or main.hud.typing() or main.hud.open != "" or main.mod.build.placing != ""): mode = ""
	if not survey: return
	if not view:
		if main.wild:
			view = preload("res://scripts/river_sites.gd").new(main, flow)
			main.wild.add_child(view)
		else:
			view = RiverView.new(main, flow)
			main.add_child(view)
	_survey(dt, main.pointer())

func _survey(dt: float, p: Vector2) -> void:
	var c := RiverFlow.cell(p)
	read_wait -= dt
	if read_wait <= 0.0 or last_cell != c:
		read_wait = 0.08
		last_cell = c
		reason = problem(main.me, mode, c) if mode != "" else ""
		var d: Dictionary = flow.cells.get(c, {})
		var show: bool = not main.hud.pause.visible and (mode != "" or (d.get("kind", "") != "" and main.hud.open == "" and not main.hud.typing()))
		survey.visible = show
		if show:
			var words: PackedStringArray = []
			if mode != "":
				words.append(JOBS[mode].name if reason == "" else reason)
				words.append("RMB cancel")
			elif d.kind == "sluice": words.append("Open sluice" if d.open else "Closed sluice")
			else: words.append(JOBS[d.kind].name)
			if not d.is_empty():
				if d.kind == "weir": words.append("%d fish" % floori(d.fish))
				if d.kind == "waterwheel": words.append("%d%% power" % roundi(flow.power(p) * 100.0))
				if not d.wall:
					words.append("%.2f m" % d.water)
					words.append("%.2f m/s" % d.flow.length())
					if absf(d.silt) >= 0.005: words.append("Bed %+.0f cm" % (d.silt * 100.0))
			reading.text = "   ·   ".join(words)
			reading.modulate = UI.BAD if reason != "" else Color.WHITE
			survey.reset_size()
	if survey.visible:
		var room: Vector2 = main.hud.game.size
		survey.position = (main.hud.game.get_local_mouse_position() + Vector2(18, 24)).clamp(Vector2.ZERO, (room - survey.size).max(Vector2.ZERO))
	view.step(dt, mode, p, reason == "")

func problem(a: Actor, kind: String, c: Vector2i) -> String:
	if a.traits.get("storey", 0) != 0: return "Work from the ground"
	var p := RiverFlow.center(c)
	if a.position.distance_to(p) > ARM: return "Out of reach"
	var i: Island = main.island
	if World3.in_cave(p) or absf(p.x) > i.edge or absf(p.y) > i.edge: return "Outside the island"
	var job: Dictionary = JOBS[kind]
	if job.dig and a.bag.get("digging_stick", 0) + a.bag.get("spade", 0) == 0: return "Needs digging tool"
	var old: String = flow.works.get(c, {}).get("kind", "")
	if kind == "remove": return "" if old != "" else "Nothing to remove"
	if not flow.can_add(c): return "Riverworks limit reached"
	if old != "" and (kind in CUTS or old not in CUTS and not (kind == "sluice" and old == "dam")): return "Already built"
	if i.cliff(p) != 0 or i.burns(p) or i.biome(p) == "tar" or (i is World3 and i.blocked(p)): return "Unsuitable ground"
	var g := i.natural_ground(p)
	if g == Island.SHALLOW or g == Island.DEEP: return "Sea water"
	if not kind in CUTS and old == "" and g not in [Island.POND, Island.RIVER]: return "Needs a watercourse"
	for o: Dictionary in main.mod.objects.near(p, 30.0):
		if kind in CUTS and o.kind in ["bridge", "dock", "jetty", "boardwalk"]: continue
		if Buildings.KINDS.has(o.kind) or main.mod.objects.solid(o) > 0.0: return "Site occupied"
	for id: int in i.near(p, 19.0):
		var t: Dictionary = i.things[id]
		if t.left > 0 and t.get("solid", Items.THINGS.get(t.kind, {}).get("solid", 0.0)) > 0.0: return "Clear the site"
	for item: String in job.need:
		if a.bag.get(item, 0) < job.need[item]: return "Needs " + Items.NAMES[item].to_lower()
	return ""

func asked(a: Actor, what: String, data: Variant) -> bool:
	if what != "river_work": return false
	if not data is Array or data.size() != 2 or not data[0] is String or not data[1] is Vector2i: return true
	var kind: String = data[0]
	var c: Vector2i = data[1]
	if not JOBS.has(kind) or a.dead or a.busy > 0.0 or not main.can_act(a): return true
	var error := problem(a, kind, c)
	if error != "":
		main.tell(a.id, "note", error)
		return true
	var job: Dictionary = JOBS[kind]
	var next := flow.works.duplicate(true)
	if kind == "remove":
		var materials: Dictionary = JOBS[next[c].kind].need
		for item: String in materials:
			var left := floori(materials[item] * 0.5)
			if left > 0: main.gained(a, item, left)
		next.erase(c)
	else:
		for item: String in job.need: main.give(a, item, -job.need[item])
		next[c] = {"kind": kind, "open": false}
	a.busy = 0.32
	a.body.effort(1.6 if job.dig else 0.8)
	if job.dig:
		main.mod.craft.worn_by_use(a, "spade" if a.bag.get("spade", 0) > 0 else "digging_stick")
		main.mod.craft.learn(a, "digging", 0.45)
	flow.sync(next)
	main.mod.sound.everywhere("dig" if job.dig else "hammer", RiverFlow.center(c))
	main.tell_stats(a)
	_send()
	return true

func reach(a: Actor) -> Dictionary:
	if flow.works.is_empty() or a.traits.get("storey", 0) != 0: return {}
	var at := RiverFlow.cell(a.position)
	var best := {}
	var distance := 77.0
	for x in range(-2, 3):
		for y in range(-2, 3):
			var c := at + Vector2i(x, y)
			var d: Dictionary = flow.cells.get(c, {})
			var action := ""
			match d.get("kind", ""):
				"sluice": action = "Close sluice" if d.open else "Open sluice"
				"weir": if d.fish >= 1.0: action = "Take fish"
			if action == "": continue
			var far := a.position.distance_to(RiverFlow.center(c))
			if far >= distance: continue
			distance = far
			best = {"do": "river_use", "say": action, "near": distance * 0.45, "cell": c}
	return best

func use(a: Actor, r: Dictionary) -> bool:
	if r.do != "river_use": return false
	if not main.can_act(a) or a.traits.get("storey", 0) != 0 or not flow.works.has(r.cell): return true
	var p := RiverFlow.center(r.cell)
	if a.position.distance_to(p) > 77.0: return true
	if flow.works[r.cell].kind == "sluice":
		var next := flow.works.duplicate(true)
		next[r.cell].open = not next[r.cell].open
		flow.sync(next)
		a.busy = 0.8
		main.mod.sound.everywhere("door", p, 0.7)
		main.mod.sound.everywhere("splash", p, 0.88)
	else:
		var fish := flow.collect(p)
		if fish <= 0: return true
		main.gained(a, "river_fish", fish)
		main.mod.craft.learn(a, "fishing", 0.35)
		main.mod.sound.everywhere("splash", p)
	_send()
	return true
