class_name AnimalCalls extends RefCounted
## The host chooses who calls and who responds. No listener can learn a call by
## blowing a whistle. Only the caller's position, never its prey's, carries.

const MEANINGS := ["alarm", "separation", "courtship", "territory", "feeding", "offspring"]
const REACH := {"alarm": 1700.0, "separation": 1150.0, "courtship": 1000.0, "territory": 1400.0, "feeding": 620.0, "offspring": 780.0}
const LEVEL := {"alarm": 1.22, "separation": 0.87, "courtship": 0.9, "territory": 1.08, "feeding": 0.65, "offspring": 0.84}

var main: Node2D
var time := 0.0
var recent := []     # shared quiet intervals for nearby animals, not across the island

func _init(m: Node2D) -> void:
	main = m

## NW, NE, SW, SE. Young hear the local dialect at the nest and keep it when they migrate.
static func dialect(at: Vector2) -> int:
	return (1 if at.x >= 0.0 else 0) + (2 if at.y >= 0.0 else 0)

## Alarm contour, highest for a human approach, lowest for a giant hunter.
static func alarm_pitch(threat: String) -> float:
	if threat == "player": return 1.28
	if not Species.ALL.has(threat): return 1.0
	var s := Species.of(threat)
	if s.has("flies"): return 1.14
	if s.temper == "ambush": return 0.9
	return 0.78 if s.mass >= 6.0 else 1.0

func step(dt: float) -> void:
	time += dt
	while not recent.is_empty() and time - recent[0].at >= 6.0: recent.pop_front()

## A warning can cut in over a feeding call. A whole herd stampeding should
## still sound like one or two sentries giving the alarm.
func say(a: Actor, meaning: String, threat := "") -> bool:
	if a.dead or a.mind.is_empty() or not REACH.has(meaning) or not Species.ALL.has(a.kind): return false
	var m := a.mind
	var urgent := meaning == "alarm"
	if time < m.get("alarm_again" if urgent else "call_again", 0.0): return false
	if not urgent and m.do == "sleep": return false
	for last: Dictionary in recent:
		if urgent and last.meaning != "alarm": continue
		if a.position.distance_squared_to(last.pos) > 850.0 * 850.0: continue
		if time - last.at < (0.95 if urgent else 2.0) or (last.meaning == meaning and last.kind == a.kind): return false
	recent.append({"pos": a.position, "kind": a.kind, "at": time, "meaning": meaning})
	m["call_again"] = time + 15.0 + posmod(a.id, 13)
	if urgent: m["alarm_again"] = time + 8.0
	if m.dialect < 0: m.dialect = dialect(a.position)
	var accent: int = m.dialect
	var pitch := alarm_pitch(threat) if urgent else 1.0
	var reach: float = REACH[meaning]
	main.mod.sound.everywhere("%s_%s@%d" % [meaning, a.kind, accent], a.position, pitch, LEVEL[meaning], a.id)
	if main.mod.has("acoustics"): main.mod.acoustics.hear(a, meaning, accent, threat, reach)
	_listen(a, a.kind, meaning, accent, reach)
	return true

## Check on relatives a few times a minute. Births, danger and food discoveries
## call say() directly. Quiet animals need no per-frame social search.
func social(a: Actor) -> void:
	var m := a.mind
	if time < m.get("social_at", 1.0 + posmod(a.id, 10)) or time < m.get("call_again", 0.0): return
	m["social_at"] = time + 7.0 + posmod(a.id, 6)
	if m.panic > 0.0 or m.prey != 0 or m.do not in ["walk", "idle", "watch", "go", "lurk", "brood", "graze", "browse"]: return
	var young: bool = m.age < Species.GROWN
	var nearest := INF
	var calf := false
	var mate := false
	var rival := false
	for other: Actor in main.animals.near(a.position, 730.0):
		if other == a or other.dead or other.kind != a.kind or other.mind.is_empty(): continue
		var n := other.mind
		if n.tame.get("owner", "") != m.tame.get("owner", ""): continue
		var d := a.position.distance_to(other.position)
		if n.herd == m.herd and m.herd != 0:
			if n.age >= Species.GROWN: nearest = minf(nearest, d)
			elif d < 230.0: calf = true
		elif not young and n.male == m.male and n.age > Species.GROWN and d < 240.0:
			rival = true
		if not young and n.age >= Species.GROWN and n.male != m.male and n.mated <= 0.0: mate = true
	if rival and m.tame.is_empty(): say(a, "territory")
	elif m.herd != 0 and nearest > 310.0 and (young or nearest != INF):
		say(a, "separation")
	elif (young and nearest < 230.0) or calf or m.do == "brood":
		say(a, "offspring")
	elif not young and m.mated <= 0.0 and m.full >= 40.0 and m.wet >= 40.0:
		if mate or main.mod.sky.season == Weather.SPRING: say(a, "courtship")
		elif Species.hunter(a.kind) and m.home.distance_to(a.position) < 200.0: say(a, "territory")

## The instrument module has already checked the survivor's inventory and field notes.
func imitate(player: Actor, kind: String, meaning: String, accent: int, reach: float) -> int:
	if player.dead or player.kind != "player" or not Species.ALL.has(kind) or accent < 0 or accent > 3: return 0
	if meaning not in ["separation", "offspring"] or not is_finite(reach) or reach <= 0.0: return 0
	return _listen(player, kind, meaning, accent, minf(reach, 1700.0))

func _listen(source: Actor, kind: String, meaning: String, accent: int, reach: float) -> int:
	var imitate_call := source.kind == "player"
	var changed := 0
	var weather: Dictionary = main.mod.sky.weather_at(source.position)
	var clear := 1.0 - 0.45 * maxf(weather.rain, weather.storm)
	var loud_alarm := meaning == "alarm" and Species.of(kind).has("alarm")
	for b: Actor in main.animals.near(source.position, reach):
		if b == source or b.dead or b.kind == "player" or b.mind.is_empty(): continue
		var m := b.mind
		if not m.tame.is_empty() or m.stuck > 0.0 or m.panic > 0.0 or m.do in ["fight", "charge", "strike"]: continue
		var s := Species.of(b.kind)
		var d := b.position.distance_to(source.position)
		var carries := 1.0 if loud_alarm else clear * (0.65 if m.do == "sleep" else 1.0)
		if d > reach * carries * clampf(s.hears / 240.0, 0.45, 1.0): continue
		var alike := b.kind == kind
		var kin: bool = alike and (m.dialect == accent if imitate_call else m.herd != 0 and m.herd == source.mind.herd)
		var hungry: bool = Species.hunter(b.kind) and m.full < 60.0 and s.diet != "insectivore"
		match meaning:
			"alarm":
				if m.do == "sleep": main.animals.wake(b)
				if hungry and not alike and m.prey == 0:
					_investigate(b, source.position, d)
				elif s.temper in ["flee", "thief"] and (kin or d < 380.0):
					# Nearby members of a fleeing herd already know which way to run.
					if kin and d < 480.0: continue
					main.animals._flee(b, source.position, 3.5)
				else: continue
			"territory":
				if kin or (not alike and not Species.hunter(kind)): continue
				if s.mass >= Species.of(kind).mass * 1.2 or d > 400.0: continue
				main.animals._flee(b, source.position, 3.0)
			"separation", "offspring":
				if m.prey != 0 or not (kin or hungry and not alike): continue
				if not imitate_call and kin and d < 130.0: continue
				# Hungry outsiders eavesdrop on juveniles, especially a lost one.
				if not imitate_call and not kin and meaning == "offspring" and source.mind.age >= Species.GROWN: continue
				if imitate_call:
					if time < m.get("decoy_until", 0.0): continue
					m["decoy_until"] = time + 20.0
				_investigate(b, source.position, d)
			"feeding":
				if m.prey != 0 or not kin or m.full >= 65.0 or d < 90.0: continue
				_investigate(b, source.position, d)
			"courtship":
				if not alike or m.prey != 0 or m.age < Species.GROWN or m.mated > 0.0 or m.male == source.mind.male or d < 130.0: continue
				_investigate(b, source.position, d)
		changed += 1
	return changed

func _investigate(b: Actor, at: Vector2, distance: float) -> void:
	var m := b.mind
	main.animals.wake(b)
	m.heard = at
	m.pace = Species.of(b.kind).walk * 1.75
	m.heard_for = clampf(distance / m.pace, 2.0, 22.0)
	m.do = "go"
	m.to = at
	m["for"] = m.heard_for
