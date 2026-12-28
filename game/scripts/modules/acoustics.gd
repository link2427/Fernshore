class_name Acoustics extends Module
## The host records each listener's observations. Practice playback stays on that
## listener's computer. Only real instruments send sound back into the world.

const REGIONS := ["Northwest", "Northeast", "Southwest", "Southeast"]
const MEANINGS := AnimalCalls.MEANINGS
const CAPTIONS := ["Danger", "Separation", "Courtship", "Territory", "Feeding", "Offspring"]
const LEARN := 3
const LURES := {"offspring": "bone_whistle", "separation": "reed_pipe"}
const KIT := {
	"bone_whistle": ["Bone whistle", 0.14, {"bone": 1, "#binding": 1}, "Signal a halt or imitate a juvenile."],
	"reed_pipe": ["Reed pipe", 0.18, {"reed": 3, "#binding": 1}, "Start a drive or imitate a separated animal."],
	"hunting_horn": ["Hunting horn", 0.65, {"bone": 2, "hide": 1, "#binding": 2}, "One blast to gather, two to flank, three to retreat."],
	"bone_chime": ["Warning chimes", 1.1, {"stick": 2, "bone": 2, "#binding": 2}, "Wild predators and alarm calls set off the chimes. Posts up to 12 m apart relay warnings. Press E to take them down."],
}
# Instrument, pitch of each blast, interval between attacks, hearing distance.
const SIGNALS := {
	"Hold": ["bone_whistle", [1.13], 0.0, 1100.0],
	"Drive": ["reed_pipe", [0.89, 1.11], 0.42, 1100.0],
	"Gather": ["hunting_horn", [0.91], 0.0, 3600.0],
	"Flank": ["hunting_horn", [1.04, 1.04], 0.82, 3600.0],
	"Retreat": ["hunting_horn", [1.23, 1.23, 1.23], 0.57, 3600.0],
}
const CHIME_REACH := 1800.0
const CHIME_WATCH := 160.0
const CHIME_WAIT := 14.0
const LINK := 12.0 * Art.M
const HOPS := 5
const DIRECTIONS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]

var listeners := {}            # player -> {notes: {kind: {region: {meaning: count}}}, recent: []}
var mine := blank()
var reading := ""              # species chosen in the field guide
var revision := 0
var playing := {}              # player -> pending beats of their signal
var rings := {}                # chime -> seconds until the striker settles
var relay := {}                # chime -> hops left when it warns its neighbors
var quiet := 0.0               # local toast limit for wild calls
var next_notice := 0.0
var next_chime := 0.0

static func blank() -> Dictionary: return {"notes": {}, "recent": []}

func _ready() -> void:
	for item: String in KIT:
		var k: Array = KIT[item]
		Items.add(item, k[0], {"weight": k[1], "about": k[3], "use": "Place" if item == "bone_chime" else "Signals"})
		Items.recipe(item, k[2], {"group": "Signals"})
	Objects.KINDS["bone_chime"] = {
		"node": func(_o: Dictionary) -> Node2D: return BoneChime.new(),
		"say": func(_a: Actor, _o: Dictionary) -> String: return "Take chimes",
		"use": _take,
	}

func begin() -> void:
	if main.hosting: mine = of(main.me)
	main.hud.add_screen("calls", {"title": "Calls and signals", "sign": "sound", "key": KEY_U,
		"build": func() -> Control: return UICallBook.new(self, reading),
		"refresh": func(c: Control) -> void: c.refresh(),
		"closed": func() -> void: reading = ""})

func clear() -> void:
	listeners.clear()
	playing.clear()
	rings.clear()
	relay.clear()
	mine = blank()
	reading = ""
	revision = 0
	quiet = 0.0
	next_notice = 0.0
	next_chime = 0.0

func of(a: Actor) -> Dictionary:
	if not listeners.has(a.id): listeners[a.id] = blank()
	return listeners[a.id]

func save_player(a: Actor) -> Variant: return of(a)
func load_player(a: Actor, data: Variant) -> void:
	listeners[a.id] = data
	if a == main.me: mine = of(a)
func world_for(a: Actor) -> Variant: return of(a)
func world_got(data: Variant) -> void: mine = data

static func direction(offset: Vector2) -> String:
	if offset.length_squared() < 16.0 * 16.0: return "Here"
	return DIRECTIONS[posmod(roundi(offset.angle() / (PI / 4.0)), 8)]

static func cue(kind: String, region: int, meaning: String) -> String:
	return "%s_%s@%d" % [meaning, kind, region]

static func count(book: Dictionary, kind: String, region: int, meaning: String) -> int:
	return book.notes.get(kind, {}).get(region, {}).get(meaning, 0)

## A noise is a clue. Watching nearby earns a second observation. Each region
## has its own dialect. A caller from another valley retains its original one.
func hear(source: Actor, meaning: String, dialect: int, threat: String, reach_: float) -> void:
	if not main.hosting or meaning not in MEANINGS or dialect < 0 or dialect >= REGIONS.size(): return
	if meaning == "alarm":
		for o: Dictionary in main.mod.objects.near(source.position, CHIME_WATCH, "bone_chime"): _ring(o)
	for a: Actor in main.players():
		var d := source.position - a.position
		if a.dead or d.length_squared() > reach_ * reach_: continue
		var book := of(a)
		var n := count(book, source.kind, dialect, meaning)
		var now := mini(999, n + (2 if d.length_squared() < 240.0 * 240.0 else 1))
		var predator := threat if meaning == "alarm" and now >= LEARN and Species.ALL.has(threat) else ""
		var pitch := AnimalCalls.alarm_pitch(threat) if meaning == "alarm" else 1.0
		var event := [source.kind, dialect, meaning, direction(d), predator, main.days, pitch]
		_record(book, event, now)
		main.tell(a.id, "acoustics_heard", [event, now, n < LEARN and now >= LEARN])

func _record(book: Dictionary, event: Array, n: int) -> void:
	var calls: Dictionary = book.notes.get_or_add(event[0], {}).get_or_add(event[1], {})
	calls[event[2]] = n
	book.recent.push_front(event)
	if book.recent.size() > 16: book.recent.pop_back()

func told(what: String, data: Variant) -> bool:
	match what:
		"acoustics_heard":
			var event: Array = data[0]
			if not main.hosting: _record(mine, event, data[1])
			revision += 1
			if event[4] != "" and next_notice <= 0.0:
				main.hud.game.toasts.add("%s · %s" % [Species.of(event[4]).genus, event[3]], "danger", 0, UI.WARN)
				next_notice = 4.0
			elif data[2] and quiet <= 0.0:
				main.hud.game.toasts.add("%s · %s" % [Species.of(event[0]).genus, CAPTIONS[MEANINGS.find(event[2])]], "sound")
				quiet = 8.0
		"acoustics_open":
			if main.hud.open != "calls": main.hud.toggle_screen("calls")
			main.hud.inside.tabs.current_tab = 2
		"acoustics_signal":
			main.hud.game.toasts.add("%s · %s · %s" % [data[0], data[1], data[2]], data[3])
		"acoustics_ring":
			main.mod.sound.play("bone_chime", data[2], 1.0, 0.86)
			var node: Node2D = main.mod.objects.nodes.get(data[0])
			if is_instance_valid(node): node.ring()
			if next_chime <= 0.0:
				main.hud.game.toasts.add("Chimes · " + data[1], "bone_chime", 0, UI.WARN)
				next_chime = 4.0
		_: return false
	return true

func step(dt: float) -> void:
	quiet = maxf(0.0, quiet - dt)
	next_notice = maxf(0.0, next_notice - dt)
	next_chime = maxf(0.0, next_chime - dt)

func asked(a: Actor, what: String, data: Variant) -> bool:
	if what == "use_item":
		if not data is String or not KIT.has(data): return false
	elif what not in ["acoustics_signal", "acoustics_lure"]: return false
	if a.dead or not main.can_act(a): return true
	if what == "use_item":
		if a.bag.get(data, 0) < 1: return true
		if data == "bone_chime": _plant(a)
		else: main.tell(a.id, "acoustics_open")
		return true
	if playing.has(a.id):
		main.tell(a.id, "note", "Catch your breath")
		return true
	if what == "acoustics_signal":
		if data is String and SIGNALS.has(data): _signal(a, data)
	elif data is Array and data.size() == 3 and data[0] is String and data[1] is int and data[2] is String:
		_lure(a, data[0], data[1], data[2])
	return true

func _lure(a: Actor, kind: String, region: int, meaning: String) -> void:
	if not LURES.has(meaning) or not Species.ALL.has(kind) or region < 0 or region >= REGIONS.size(): return
	var tool: String = LURES[meaning]
	if a.bag.get(tool, 0) < 1 or count(of(a), kind, region, meaning) < LEARN: return
	playing[a.id] = {"wait": 4.0, "signal": ""}
	main.mod.sound.everywhere(tool, a.position, 0.86 + region * 0.09, 0.38, a.id)
	main.mod.sound.everywhere(cue(kind, region, meaning), a.position, 1.0, 0.82, a.id)
	main.animals.calls.imitate(a, kind, meaning, region, 1100.0)

func _signal(a: Actor, signal_name: String) -> void:
	var s: Array = SIGNALS[signal_name]
	if a.bag.get(s[0], 0) < 1: return
	playing[a.id] = {"wait": 3.0, "signal": signal_name, "next": s[2], "beat": 1}
	main.mod.sound.everywhere(s[0], a.position, s[1][0], 1.0, a.id)
	main.animals.noise(a.position, s[3] * 0.52, a)
	for p: Actor in main.players():
		if p != a and not p.dead and p.position.distance_to(a.position) < s[3]:
			main.tell(p.id, "acoustics_signal", [signal_name, a.title, direction(a.position - p.position), s[0]])

func host_step(dt: float) -> void:
	if playing.is_empty(): return
	for id: int in playing.keys():
		var p: Dictionary = playing[id]
		var a: Actor = main.actors.get(id)
		p.wait -= dt
		if p.wait <= 0.0 or not a or a.dead:
			playing.erase(id)
			continue
		if p.signal == "": continue
		var s: Array = SIGNALS[p.signal]
		if p.beat >= s[1].size() or a.bag.get(s[0], 0) < 1: continue
		p.next -= dt
		if p.next <= 0.0:
			main.mod.sound.everywhere(s[0], a.position, s[1][p.beat], 1.0, a.id)
			p.next += s[2]
			p.beat += 1

func _plant(a: Actor) -> void:
	if a.busy > 0.0: return
	var at := a.position + a.ahead() * 28.0
	var objects: Objects = main.mod.objects
	if not main.island.walkable(at) or not objects.near(at, 70.0, "bone_chime").is_empty():
		main.tell(a.id, "note", "No room for chimes")
		return
	for o: Dictionary in objects.near(at, 60.0):
		if objects.solid(o) > 0.0 and o.pos.distance_to(at) < objects.solid(o) + 6.0:
			main.tell(a.id, "note", "No room for chimes")
			return
	main.give(a, "bone_chime", -1)
	if not objects.near(at, LINK, "bone_chime").is_empty(): main.tell(a.id, "note", "Chimes linked")
	objects.add("bone_chime", at)
	main.mod.sound.everywhere("build", at)
	a.busy = 0.5
	main.tell_stats(a)

func _take(a: Actor, o: Dictionary) -> void:
	rings.erase(o.id)
	relay.erase(o.id)
	main.mod.objects.remove(o.id)
	main.gained(a, "bone_chime")

func _ring(o: Dictionary, hops := HOPS) -> void:
	if rings.has(o.id): return
	rings[o.id] = CHIME_WAIT
	if hops > 0: relay[o.id] = hops
	main.animals.noise(o.pos, 350.0)
	for a: Actor in main.players():
		if a.position.distance_to(o.pos) < CHIME_REACH:
			main.tell(a.id, "acoustics_ring", [o.id, direction(o.pos - a.position), o.pos])

func host_tick() -> void:
	for id: int in rings.keys():
		rings[id] -= 0.5
		if rings[id] <= 0.0: rings.erase(id)
	# One hop each half second. The striker settles after the wave has passed,
	# so a loop of posts cannot keep sounding itself.
	var wave := relay
	relay = {}
	for id: int in wave:
		var source: Dictionary = main.mod.objects.all.get(id, {})
		if source.is_empty(): continue
		for linked: Dictionary in main.mod.objects.near(source.pos, LINK, "bone_chime"):
			_ring(linked, wave[id] - 1)
	for o: Dictionary in main.mod.objects.of("bone_chime"):
		if rings.has(o.id): continue
		for a: Actor in main.animals.near(o.pos, CHIME_WATCH):
			if a.dead or not Species.hunter(a.kind) or not a.mind.get("tame", {}).is_empty() or a.mind.get("do") == "sleep": continue
			_ring(o)
			break
