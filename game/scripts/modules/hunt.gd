class_name Hunt extends Module
## Fighting and hunting: dodging, bracing, crouching, shooting, taking an animal apart. Also nests, the old king, and how animals look.
## Others may use: danger_near(p), animal noise through main.animals.noise(at, far, by), lay(item, at), Items.DATA[item].ranged.

const BY_HAND := ["raw_meat", "organs", "feather"]      # what comes off without a blade
const TAKE := ["raw_meat", "organs", "animal_fat", "feather", "hide", "thick_hide", "sinew", "claw", "king_tooth", "bone"]
const LEARN := {"raw_meat": 0.3, "hide": 1.5, "thick_hide": 2.0, "sinew": 1.0}
const TONES := [Color(1, 1, 1), Color(1.07, 1.02, 0.95), Color(0.92, 0.94, 0.99), Color(1.05, 0.97, 0.92), Color(0.93, 0.91, 0.87)]
const DODGE := 24.0            # breath it costs
const Fight := preload("res://scripts/fight.gd")
const Overlay := preload("res://scripts/fight_view.gd")
const ROLL_WAIT := 0.89
const RANGED := {      # only used for what nobody else has made
	"bow": ["Bow", {"tool": [5.0, 40.0], "weight": 1.0, "ranged": {"ammo": "arrow", "speed": 760.0, "damage": 27.0, "kind": "arrow"}}, {"stick": 3, "sinew": 2}],
	"sling": ["Sling", {"tool": [4.0, 38.0], "weight": 0.2, "ranged": {"ammo": "stone", "speed": 600.0, "damage": 15.0, "kind": "stone"}}, {"hide": 1, "fibre": 2}],
	"atlatl": ["Atlatl", {"tool": [8.0, 44.0], "weight": 0.6, "ranged": {"ammo": "dart", "speed": 680.0, "damage": 40.0, "kind": "arrow"}}, {"wood": 1, "bone": 1, "fibre": 2}],
	"bola": ["Bola", {"weight": 1.2, "ranged": {"ammo": "bola", "speed": 480.0, "damage": 4.0, "kind": "bola"}}, {"stone": 3, "fibre": 4}],
	"blowgun": ["Blowgun", {"tool": [4.0, 40.0], "weight": 0.5, "ranged": {"ammo": "poison_dart", "speed": 560.0, "damage": 4.0, "kind": "poison"}}, {"wood": 1, "fibre": 1}],
	"arrow": ["Arrow", {"weight": 0.05}, {"stick": 1, "stone": 1, "feather": 1}],
	"dart": ["Dart", {"weight": 0.2}, {"stick": 2, "bone": 1}],
	"poison_dart": ["Poison dart", {"weight": 0.02}, {"stick": 1, "organs": 1}],
}

# host
var safe := {}                 # id -> seconds until next dodge
var active := {}               # id -> swing in progress
var shots := {}                # flying things, on every computer: id -> {...}
var next_shot := 1
var king := {}
var breed := 0.0
# this computer
var dash := Vector2.ZERO
var dash_for := 0.0
var shove := Vector2.ZERO
var crouch := false
var brace := false
var brace_way := 0.0
var send := 0.0
var draw := -1.0               # below 0: not drawing a bow
var aim_height := 0.0
var again := 0.0
var recovery := 0.4
var roll := 0.0
var last_action := ""
var queued := []
var steady := false
var bow := ""
var overlay := Overlay.new()
var stabs := []               # weapons that are in an animal right now: {"by", "in", "left", "way", "at", "bone"}

func _ready() -> void:
	Species.register()
	add_child(overlay)
	overlay.setup(self)
	Objects.KINDS["nest"] = {"node": _nest_node, "reach": 50.0, "say": _nest_say, "use": _nest_use}
	Objects.KINDS["laid"] = {"node": _laid_node, "reach": 40.0, "say": func(_a: Actor, o: Dictionary) -> String: return "Take " + Items.NAMES.get(o.data.item, "it").to_lower(), "use": _laid_use}

func begin() -> void:
	Species.register_items()
	for k: String in RANGED:
		var had := Items.NAMES.has(k)
		if not had or RANGED[k][1].has("ranged") and not Items.DATA.get(k, {}).has("ranged"): Items.add(k, Items.NAMES.get(k, RANGED[k][0]), RANGED[k][1])
		if not Items.RECIPES.has(k): Items.recipe(k, RANGED[k][2], {"group": "Hunting"})
	if main.hosting and king.is_empty() and main.island is World: _crown(true)

func clear() -> void:
	safe.clear()
	active.clear()
	queued.clear()
	overlay.reset()
	stabs.clear()
	roll = 0.0
	again = 0.0
	steady = false
	shots.clear()
	king = {}
	dash_for = 0.0
	shove = Vector2.ZERO
	crouch = false
	brace = false
	draw = -1.0
	bow = ""

func save_world() -> Variant:
	if king.has("id") and main.actors.has(king.id): _note_king(main.actors[king.id])
	var k := king.duplicate(true)
	k.erase("id")
	return {"animals": main.animals.save(), "king": k}
func load_world(d: Variant) -> void:
	main.animals.load_from(d.get("animals", {}))
	king = d.get("king", {})
	if main.characters.migrating and king.has("mind"): main.animals.migrate_memory(king.mind)
	for a: Actor in main.actors.values():
		if a.kind == "old_king": king["id"] = a.id

# ------------------------------------------------------------ for others
## 0: nothing to fear, 1: it is right here. Works on every computer
func danger_near(p: Vector2) -> float:
	var worst := 0.0
	for a: Actor in main.actors.values():
		if a.kind == "player" or a.dead or not (Species.hunter(a.kind) or Species.base(a.kind) == "rotback") or a.traits.get("pose", 0) == 1 or a.traits.has("tame"): continue
		var s: Dictionary = Species.ALL[a.kind]
		var far := 1500.0 if a.kind == "old_king" else 850.0
		worst = maxf(worst, clampf(1.0 - a.position.distance_to(p) / far, 0.0, 1.0) * clampf(0.5 + s.damage / 30.0, 0.0, 1.0) * (0.4 if a.traits.has("hid") else 1.0))
	return worst

## A specific animal targeting this player. A neighbour that happens to
## be a carnivore is not enough to steer the camera or draw a warning.
func threat() -> Dictionary:
	var me: Actor = main.me
	if not me or me.dead: return {}
	var best := {}
	var strongest := 0.0
	for a: Actor in main.actors.values():
		if a.traits.get("pursuit", 0) != me.id or a.dead or a.traits.has("tame"): continue
		var d := a.position.distance_to(me.position)
		var intensity := clampf(1.0 - d / 920.0, 0.0, 1.0)
		if intensity <= strongest: continue
		strongest = intensity
		best = {"from": a.position, "distance": d, "intensity": intensity, "id": a.id}
	return best

func damage_height(id: int) -> float:
	var a: Actor = main.actors.get(id)
	if not a or a.person(): return 2.0
	var s := Species.of(a.kind)
	return a.altitude() + clampf(s.pic[0] * 0.51, 0.75, 4.8) * a.traits.get("size", 1.0)

## Host: something lies on the ground for whoever takes it
func lay(item: String, at: Vector2, n := 1, facts := {}) -> void:
	if item != "" and Items.NAMES.has(item): main.mod.objects.add("laid", at, {"item": item, "n": n, "facts": facts})

func dodging(p: Actor) -> bool:
	return p.kind == "player" and safe.get(p.id, 0.0) > ROLL_WAIT - 0.32

func push(p: Actor, way: Vector2, far: float) -> void:
	if p.kind == "player" and far > 0.0: main.tell(p.id, "hunt_push", way * far)

func long_weapon(a: Actor) -> bool: return Fight.family(a.hold) == "spear"

func _pay(a: Actor, cost: float) -> bool:
	if a.wind < cost: return false
	a.wind -= cost
	if a != main.me: main.tell(a.id, "hunt_paid", cost)
	return true

func _guarding(p: Actor, a: Actor, arc: float) -> bool:
	if p.kind != "player" or not p.traits.has("brace") or p.busy > 0.0 or dodging(p) or not _can_fight(p): return false
	return absf(Vector2.from_angle(p.traits.brace).angle_to(a.position - p.position)) <= arc

## An incoming charge drives the point in. The defender still gives ground.
func braced(p: Actor, a: Actor) -> bool:
	if not _guarding(p, a, 0.76) or not long_weapon(p) or not _pay(p, 13.0): return false
	var way := (a.position - p.position).normalized()
	main.animals.hurt(a, Items.TOOLS[p.hold][0] * main.strength(p) * 3.7, p,
		{"part": "body", "kind": "brace", "sound": "impale", "way": way, "force": 42.0, "stun": 1.35})
	push(p, -way, 30.0)
	return true

## A perfectly timed guard repels a blow. A held shield eats breath
## proportional to the force of the attack and can be broken through.
func block(p: Actor, a: Actor, charge := false) -> bool:
	if not _guarding(p, a, 1.16) or not Fight.shield(p): return false
	var perfect: bool = p.get_meta("parry", 0.0) > 0.0
	var price := 4.0 if perfect else clampf(6.0 + Species.of(a.kind).damage * 0.52, 9.0, 28.0)
	if not _pay(p, price):
		main.tell(p.id, "note", "Guard broken")
		main.tell(p.id, "hunt_broken")
		p.busy = 0.46
		p.traits.erase("brace")
		return false
	p.set_meta("parry", 0.0)
	main.mod.craft.worn_by_use(p, "shield", 0.35 if perfect else 1.0)
	var way := (a.position - p.position).normalized()
	if perfect or charge:
		main.animals.repel(a, way, 49.0 if perfect else 12.0, 1.10 if perfect else 0.36)
	push(p, -way, 4.0 if perfect else 62.0 if charge else 18.0)
	main.mod.sound.everywhere("parry" if perfect else "shield", p.position)
	main.mod.fx.everywhere("burst", "spark", p.position + way * 14.0, way, 1.4 if perfect else 0.5)
	main.tell_all("hunt_contact", [p.id, a.id, p.position + way * 18.0, 0.70 if perfect else 0.34, "Parry" if perfect else "Block"])
	return true

# ------------------------------------------------------------ this computer
func ranged(item: String) -> Dictionary: return Items.DATA.get(item, {}).get("ranged", {})

func aiming() -> bool: return draw >= 0.0 or brace

func readout() -> Dictionary:
	var r := ranged(main.me.hold)
	var action := last_action if again > 0.0 else ""
	if draw >= 0.0: action = "Steady" if steady else "Draw"
	elif brace: action = "Brace" if long_weapon(main.me) else "Guard"
	var ammo: int = main.me.bag.get(r.ammo, 0) if not r.is_empty() else -1
	return {"action": action, "recovery": 1.0 - clampf(again / recovery, 0.0, 1.0),
		"roll": 1.0 - roll / ROLL_WAIT if main.me.wind >= DODGE else 0.0, "draw": draw, "ammo": ammo,
		"guard": brace, "steady": steady}

func _modifier() -> bool:
	return main.down(KEY_F)

func _can_fight(a: Actor, interrupt := false) -> bool:
	return not a.dead and (interrupt or a.hand_action.is_empty()) and a.doing not in ["climb", "dodge"] and not main.mod.boats.swims(a) and main.can_act(a)

func _free(interrupt := false) -> bool:
	return not main.hud.typing() and main.hud.open == "" and main.mod.build.placing == "" and _can_fight(main.me, interrupt)

## Pick through the body of a flying animal rather than its shadow. This
## selects an elevation only. The host still traces the full trajectory.
func _elevation() -> float:
	for a: Actor in main.actors.values():
		if a.dead or a.person() or a.altitude() < 0.1: continue
		if a.position.distance_squared_to(main.me.position) > 800.0 * 800.0: continue
		var p: Vector2 = main.pointer(a.altitude() + 0.55)
		if Fight.contact(a, p, p, 4.0) == 0.0: return a.altitude()
	return 0.0

func _aim(height := 0.0) -> Vector2:
	var aim: Vector2 = main.pointer(0.55 + height) - main.me.position
	return aim if aim.length_squared() >= 4.0 and aim.is_finite() else main.me.ahead() * 42.0

## Called by main.swing_at. A press during the very end of recovery is
## remembered once, to make quick knife sequences work on slower frames.
func attack(aim: Vector2) -> void:
	var mode := "heavy" if _modifier() else "light"
	_attack(aim, mode)

func _attack(aim: Vector2, mode: String, height := 0.0) -> void:
	if not _free() or not aim.is_finite() or dash_for > 0.0: return
	var left := maxf(again, main.me.busy if main.hosting else 0.0)
	if left > 0.0:
		if left <= 0.13 and last_action != "" and ranged(main.me.hold).is_empty():
			queued = [aim, mode, main.me.hold, height]
		return
	if not swing(mode): return
	if mode == "throw" and height > 0.0: main.ask("hunt_throw", Vector3(aim.x, aim.y, height))
	else: main.ask("hit" if mode == "light" else "hunt_" + mode, aim)

func swing(mode := "light") -> bool:
	var me: Actor = main.me
	if again > 0.0 or draw >= 0.0 or me.busy > 0.0 or not _can_fight(me): return false
	var r := ranged(me.hold)
	if not r.is_empty() and mode != "bash":
		if me.bag.get(r.ammo, 0) <= 0:
			main.hud.note("Out of " + Items.NAMES.get(r.ammo, r.ammo).to_lower())
		elif me.wind >= 4.0:
			draw = 0.0
			bow = me.hold
			main.ask("hunt_draw", true)
		else: main.hud.note("Catch your breath")
		return false
	if me.wind < Fight.move_for(me, mode).cost:
		main.hud.note("Catch your breath")
		return false
	return true

func press(code: Key) -> bool:
	var me: Actor = main.me
	if code not in [KEY_ALT, KEY_R] or not _free(code == KEY_ALT): return false
	if code == KEY_R:
		if main.mod.boats.aboard(me) != 0: return false
		if not long_weapon(me) and not Fight.shield(me): return false
		var throwing := long_weapon(me) and not (Fight.shield(me) and _modifier())
		var height := _elevation() if throwing else 0.0
		_attack(_aim(height), "throw" if throwing else "bash", height)
		return true
	if roll > 0.0 or not main.can_move(me) or me.wind < DODGE: return false
	dodge(me.speed.normalized() if me.moving and me.speed.length() > 1.0 else -me.ahead())
	return true

func dodge(way: Vector2) -> void:
	if roll > 0.0 or main.me.wind < DODGE: return
	_cancel_draw()
	queued.clear()
	main.ask("hunt_dodge", way.normalized())

func speed(a: Actor) -> float:
	if dash_for > 0.0: return 0.0
	if last_action == "Grapple" and again > 0.0: return 0.0
	var slow := 0.5 if crouch else 1.0
	if brace: slow *= 0.3 if long_weapon(a) else 0.52
	if draw >= 0.0: slow *= 0.20 if steady else 0.55
	if again > recovery * 0.34: slow *= 0.62
	return slow

func _cancel_draw() -> void:
	if draw >= 0.0: main.ask("hunt_draw", false)
	draw = -1.0
	steady = false

func _slide(me: Actor, step: Vector2) -> void:
	var parts := maxi(1, ceili(step.length() / 9.0))
	for i in parts:
		var next: Vector2 = main.island.slide(me.position, step / parts, 9.0, func(p: Vector2) -> bool: return main.passable(me, p))
		for o: Dictionary in main.mod.objects.near(next, 84.0):
			var gap: float = main.mod.objects.solid(o)
			if gap > 0.0 and o.pos.distance_to(next) < gap + 8.0 and o.pos.distance_to(next) < o.pos.distance_to(me.position): return
		me.position = next
		me.goal = next

func _mine(dt: float) -> void:
	var me: Actor = main.me
	again = maxf(0.0, again - dt)
	roll = maxf(0.0, roll - dt)
	var free := _free()
	var c: bool = not me.dead and main.down(KEY_CTRL) and not main.mod.boats.swims(me)
	var b := free and _modifier()
	send -= dt
	if DisplayServer.get_name() != "headless":
		if c != crouch: sneak(c)
		var can_guard := b and (long_weapon(me) or Fight.shield(me)) and again <= 0.0 and dash_for <= 0.0 and draw < 0.0
		hold_spear(can_guard, _aim().angle() if can_guard else 0.0)
	# The host advances busy after this module's local step. Wait for both
	# clocks to be ready so the final buffered click cannot arrive a frame early.
	if not free or (not queued.is_empty() and me.hold != queued[2]): queued.clear()
	if not queued.is_empty() and again <= 0.0 and (not main.hosting or me.busy <= 0.0):
		var next := queued
		queued = []
		if me.hold == next[2] and free: _attack(next[0], next[1], next[3])
	if draw >= 0.0:
		steady = b and me.wind >= 5.0
		var before := draw
		draw = minf(1.0, draw + dt / (0.75 if me.held_kind() == "bow" else 0.52))
		if before < 0.5 and draw >= 0.5 and me.held_kind() == "bow":
			main.mod.sound.play("nock", me.position, 1.12, 0.54, me.id)
		aim_height = _elevation()
		var aim := _aim(aim_height)
		me.face(aim)
		if not free or me.hold != bow or me.wind < 4.0: _cancel_draw()
		elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not main.down(KEY_SPACE):
			shoot(aim, draw, steady, aim_height)
			_cancel_draw()
		else:
			me.wind = maxf(0.0, me.wind - dt * (26.0 if steady else 17.0))
	if me.dead or not main.can_move(me):
		dash_for = 0.0
		shove = Vector2.ZERO
	if dash_for > 0.0:
		var was := dash_for / 0.26
		dash_for = maxf(0.0, dash_for - dt)
		_slide(me, dash * 74.0 * (was * was - pow(dash_for / 0.26, 2)))
	if shove.length() > 2.0:
		var go := shove * (1.0 - exp(-dt * 11.0))
		shove -= go
		_slide(me, go)
	if DisplayServer.get_name() != "headless": overlay.tick(dt)

func sneak(on: bool) -> void:
	crouch = on
	main.ask("hunt_crouch", on)

func hold_spear(on: bool, way: float) -> void:
	if on: main.me.face(Vector2.from_angle(way))
	if on == brace and (not on or send > 0.0 or absf(angle_difference(way, brace_way)) < 0.08): return
	brace = on
	brace_way = way
	send = 0.07
	main.ask("hunt_brace", [on, way])

func shoot(aim: Vector2, power: float, holding := false, height := 0.0) -> void:
	if power > 0.2: main.ask("hunt_shoot", [aim, power, holding, height])

# ------------------------------------------------------------ messages
func asked(a: Actor, what: String, d: Variant) -> bool:
	match what:
		"hunt_crouch":
			if d is bool: main.animals.show(a, "crouch", d, false)
		"hunt_brace":
			if not (d is Array and d.size() == 2 and d[0] is bool and d[1] is float and is_finite(d[1])): return true
			var on: bool = d[0] and (long_weapon(a) or Fight.shield(a)) and _can_fight(a)
			if on and not a.traits.has("brace") and a.get_meta("guard_wait", 0.0) <= 0.0:
				a.set_meta("parry", 0.21)
				a.set_meta("guard_wait", 0.72)
			main.animals.show(a, "brace", snappedf(d[1], 0.025) if on else INF, INF)
		"hunt_draw":
			if d is bool:
				var on: bool = d and not ranged(a.hold).is_empty() and _can_fight(a) and a.busy <= 0.0
				if on and not a.traits.has("drawing") and a.held_kind() == "bow":
					main.mod.sound.everywhere("bow_draw", a.position, 1.0, 1.0, a.id)
				main.animals.show(a, "drawing", a.hold if on else "", "")
		"hunt_dodge":
			if d != null and not (d is Vector2 and d.is_finite()): return true
			if safe.has(a.id) or not _can_fight(a, true) or not main.can_move(a) or not _pay(a, DODGE): return true
			if not a.hand_action.is_empty(): main.mod.labour._cancel(a)
			safe[a.id] = ROLL_WAIT
			active.erase(a.id)
			a.busy = maxf(a.busy, 0.32)
			a.traits.erase("brace")
			# A player's dodge() supplies the travel direction. Legacy
			# action-only requests evade in place.
			main.tell_all("hunt_roll", [a.id, Vector2.ZERO if d == null else d.normalized()])
		"hunt_heavy", "hunt_throw", "hunt_bash":
			if d is Vector2: strike(a, d, what.trim_prefix("hunt_"))
			elif what == "hunt_throw" and d is Vector3 and d.is_finite():
				strike(a, Vector2(d.x, d.y), "throw", clampf(d.z, 0.0, 4.0))
		"hunt_shoot":
			if not (d is Array and d.size() in [3, 4] and d[0] is Vector2 and d[0].is_finite()): return true
			if not (d[1] is float and is_finite(d[1]) and d[2] is bool): return true
			if d.size() == 4 and not (d[3] is float and is_finite(d[3])): return true
			_shoot(a, d[0], clampf(d[1], 0.2, 1.0), d[2], clampf(d[3], 0.0, 4.0) if d.size() == 4 else 0.0)
		_: return false
	return true

func told(what: String, d: Variant) -> bool:
	match what:
		"hunt_push": shove += d
		"hunt_broken":
			brace = false
			recovery = 0.46
			again = recovery
			last_action = "Guard broken"
		"hunt_paid": main.me.wind = maxf(0.0, main.me.wind - d)
		"hunt_miss": last_action = "Miss"
		"hunt_roll":
			var a: Actor = main.actors.get(d[0])
			if a:
				a.swing = 0.0
				a.play("dodge", 0.32)
				overlay.trails.erase(a.id)
				main.mod.sound.play("dodge", a.position)
				main.mod.fx.burst("dust", a.position, -d[1], 1.25)
				if a == main.me:
					dash = d[1]
					dash_for = 0.26
					roll = ROLL_WAIT
					again = maxf(0.32, again)
					recovery = maxf(0.32, recovery)
					last_action = "Dodge"
					brace = false
		"hunt_swing":
			var a: Actor = main.actors.get(d[0])
			if a:
				a.face(d[3])
				a.set_meta("swing_style", d[1])
				a.set_meta("swing_duration", d[2])
				a.set_meta("swing_aim", d[3].normalized())
				a.swing = 1.0
				if a == main.me:
					last_action = "Release" if d[1] == "throw" and not ranged(a.hold).is_empty() else d[1].capitalize()
					recovery = d[2]
					again = d[2]
				if d[4] > 0.0: overlay.start(a, d)
		"hunt_contact":
			for i in 2:
				var a: Actor = main.actors.get(d[i])
				if a: a.set_meta("impact_pause", 0.022 + 0.058 * d[3])
			if main.me and main.me.id == d[0]:
				main.mod.fx.shake(d[3] * 0.79)
				overlay.hit(d[2], d[3], d[4])
				if d[4] in ["Grapple", "Blocked"]: last_action = d[4]
		"hunt_stab": _stab(d)
		"hunt_shot":
			shots[d[0]] = {"pos": d[1], "vel": d[2], "left": d[3], "duration": d[3], "kind": d[4], "loft": d[6]}.merged(shots.get(d[0], {}), true)
			var cue: String = {"arrow": "bow", "stone": "sling_cast", "bola": "bola_cast"}.get(d[4], "throw")
			main.mod.sound.play(cue, d[1], 1.0, 1.0, d[5])
		"hunt_stop": shots.erase(d)
		_: return false
	return true

# ------------------------------------------------------------ host combat
func strike(a: Actor, aim: Vector2, mode := "light", height := 0.0) -> void:
	if a.busy > 0.0 or not aim.is_finite() or not _can_fight(a) or dodging(a): return
	if mode == "throw" and not long_weapon(a) or mode == "bash" and not Fight.shield(a): return
	if mode != "bash" and not ranged(a.hold).is_empty(): return
	if not Items.TOOLS.has(a.hold) or a.hold != "" and a.bag.get(a.hold, 0) <= 0: return
	var m := Fight.move_for(a, mode)
	if not _pay(a, m.cost): return
	if aim.length_squared() < 1.0: aim = a.ahead() * m.reach
	a.busy = m.long
	a.body.effort(m.cost / 8.0)
	m["age"] = 0.0
	m["aim"] = aim.limit_length(900.0)
	m["height"] = height
	m["way"] = aim.normalized()
	m["hit"] = {}
	active[a.id] = m
	main.tell_all("hunt_swing", [a.id, m.style, m.long, m.aim, m.reach if mode != "throw" else 0.0, m.arc, m.heavy])

func _advance(a: Actor, m: Dictionary, dt: float) -> void:
	if a == null or not _can_fight(a) or a.hold != m.item or m.style == "bash" and not Fight.shield(a):
		m.age = 2.0
		return
	var before: float = m.age
	m.age += dt / m.long
	if m.has("grab"):
		if m.age >= 0.57:
			m.age = 2.0
			var prey: Actor = main.actors.get(m.grab)
			if prey == null or not Fight.eligible(a, prey) or prey.position.distance_to(a.position) > 48.0: return
			main.animals.hurt(prey, m.damage * main.strength(a) * 2.65, a,
				{"part": "head", "kind": "pierce", "sound": "impale", "way": m.way, "force": 17.0, "finish": true})
		return
	if m.style == "throw":
		if m.age >= 0.49 and a.bag.get(a.hold, 0) > 0:
			var item := a.hold
			var damage: float = m.damage * main.strength(a)
			var facts: Dictionary = main.mod.craft._facts_out(a, item)
			main.give(a, item, -1)
			if a.bag.get(item, 0) <= 0: a.hold = ""
			_launch(a, m.aim, m.way * 520.0, "spear", item, damage, 0.88, facts, m.height)
			m.age = 2.0
		return
	if before < 0.22 and m.age >= 0.22:
		var sound := "heavy_swing" if m.heavy else "thrust" if m.style in ["thrust", "jab"] else "swish"
		main.mod.sound.everywhere(sound, a.position, 1.10 if m.long < 0.3 else 1.0)
	var opening := Fight.opening(m.style)
	if m.age < opening: return
	var start := clampf(inverse_lerp(opening, Fight.CLOSE, before), 0.0, 1.0)
	var end := clampf(inverse_lerp(opening, Fight.CLOSE, m.age), 0.0, 1.0)
	# Subdivide even at low frame rates so a fast tip cannot skip over prey.
	var count := maxi(1, ceili((end - start) * maxf(4.0, m.arc * 24.0)))
	var targets: Array = []
	for b: Actor in main.actors.values():
		if b.position.distance_squared_to(a.position) > 580.0 * 580.0 or not Fight.eligible(a, b) or m.hit.has(b.id): continue
		if Species.of(b.kind).get("flies", 0.0) * b.traits.get("alt", 0) > 46.0: continue
		if (b.position - a.position).dot(m.way) < -1.0: continue
		targets.append(b)
	var things: Array = main.mod.objects.near(a.position, m.reach + 35.0)
	for id: int in main.island.near(a.position, m.reach + 13.0):
		var t: Dictionary = main.island.things[id]
		if t.left > 0 and t.kind in ["tree", "rock"] and (t.pos - a.position).dot(m.way) > 0.0:
			things.append({"terrain": true, "kind": t.kind, "pos": t.pos})
	for i in count + 1:
		var tip: Vector2 = a.position + Fight.tip(m.way, m.reach, m.arc, lerpf(start, end, float(i) / count))
		if _trace(a, m, targets, things, tip):
			m.age = 0.22 if m.has("grab") else 2.0
			return
	if m.age >= Fight.CLOSE and m.hit.is_empty(): main.tell(a.id, "hunt_miss")

func _trace(a: Actor, m: Dictionary, targets: Array, things: Array, tip: Vector2) -> bool:
	var victim: Actor
	var first := INF
	for b: Actor in targets:
		if m.hit.has(b.id) or b.dead: continue
		var t := Fight.contact(b, a.position, tip, m.radius)
		if t == INF or t > first: continue
		# Two overlapping silhouettes can both contain the weapon at
		# contact. Prefer the animal under the point over spawn order.
		if t == first:
			var alignment := a.position.direction_to(b.position).dot(m.way)
			if alignment <= a.position.direction_to(victim.position).dot(m.way): continue
		first = t
		victim = b
	for o: Dictionary in things:
		var gap: float = 10.0 if o.has("terrain") else main.mod.objects.solid(o)
		var can_damage: bool = not o.has("terrain") and Objects.KINDS.get(o.kind, {}).has("hurt")
		if gap <= 0.0 and not can_damage: continue
		var closest := Geometry2D.get_closest_point_to_segment(o.pos, a.position, tip)
		if closest.distance_to(o.pos) > maxf(7.0, gap) + 3.0 or closest.distance_to(a.position) > tip.distance_to(a.position) * first: continue
		if can_damage: Objects.KINDS[o.kind].hurt.call(o, m.damage * main.strength(a), a)
		var material := "stone" if o.kind == "rock" else "wood"
		main.mod.sound.everywhere(material + "_hit", closest)
		main.mod.fx.everywhere("burst", material, closest, -m.way)
		main.tell(a.id, "hunt_contact", [a.id, a.id, closest, 0.27, "Blocked" if not can_damage else ""])
		return true
	if victim == null: return false
	m.hit[victim.id] = true
	var damage: float = m.damage * main.strength(a) * pow(0.84, m.hit.size() - 1)
	var spot := a.position.lerp(tip, first)
	if m.style == "jab" and (victim.mind.stuck > 0.0 or victim.hp <= Species.of(victim.kind).hp * 0.32):
		var distance := a.position.distance_to(victim.position)
		if distance <= 42.0 and Species.of(victim.kind).mass <= 5.5 and not victim.mind.tame.has("rider"):
			# Take hold before striking. Dodging or swapping tools interrupts
			# the finish, and an ally can knock the quarry out of reach.
			m["grab"] = victim.id
			victim.mind.impulse = (a.position - victim.position).normalized() * maxf(0.0, distance - 24.0)
			victim.mind.stuck = maxf(0.36, victim.mind.stuck)
			main.animals._interrupt(victim)
			main.tell_all("hunt_contact", [a.id, victim.id, victim.position, 0.28, "Grapple"])
			main.mod.sound.everywhere("thump", victim.position, 1.20, 0.56)
			return true
		damage *= 1.45
	var offset := Fight.location(victim, a.position + m.aim, spot, m.arc < 0.4)
	var how := {"aim": offset, "kind": m.kind, "sound": m.sound, "way": m.way,
		"force": m.force, "stun": m.stun, "item": m.item, "weapon": Fight.family(m.item), "heavy": m.heavy}
	if m.style == "bash" and Fight.family(m.item) != "shield":
		how["ranged"] = true
		main.mod.craft.worn_by_use(a, "shield")
	main.animals.hurt(victim, damage, a, how)
	if m.kind == "pierce":      # the point stays in for a moment and has to be pulled out again
		var bone: bool = how.get("inside", "") in ["", "bone"]
		var hold := 0.07 if bone else 0.20 if m.style == "thrust" else 0.17
		a.busy += hold + PULL
		main.tell_all("hunt_stab", [a.id, victim.id, offset.rotated(-victim.ahead().angle()), m.way, hold, bone])
	return m.hit.size() >= m.count or a.hold != m.item

# ------------------------------------------------------------ a point going in and coming out
const PULL := 0.12

func _stab(d: Array) -> void:
	var a: Actor = main.actors.get(d[0])
	var b: Actor = main.actors.get(d[1])
	if a == null or b == null: return
	stabs.append({"by": d[0], "in": d[1], "at": d[2], "way": d[3], "left": d[4], "bone": d[5]})
	a.set_meta("impact_pause", d[4])      # the arms stop with the point inside
	a.set_meta("swing_duration", a.get_meta("swing_duration", 0.4) + PULL * 2.0)
	b.set_meta("impact_pause", 0.05)
	if d[5]: main.mod.sound.play("crack", b.position, 1.5, 0.45)
	if a == main.me:
		again += d[4] + PULL
		recovery += d[4] + PULL
		shove += d[3] * (9.0 if d[5] else 27.0)      # the whole weight goes behind it
		main.mod.fx.shake(0.10)

func _pull_out(dt: float) -> void:
	for s: Dictionary in stabs.duplicate():
		s.left -= dt
		if s.left > 0.0: continue
		stabs.erase(s)
		var a: Actor = main.actors.get(s.by)
		var b: Actor = main.actors.get(s["in"])
		if a and a == main.me: shove -= s.way * (5.0 if s.bone else 20.0)
		if b == null or s.bone: continue
		var at: Vector2 = b.position + (s.at as Vector2).rotated(b.ahead().angle())
		main.mod.fx.burst("drops", at, -s.way, 1.1)      # what comes out with it comes towards you
		main.mod.sound.play("cut", at, 0.72, 0.65)
		if b.figure and b.figure.motion: b.figure.motion.impact(b, -s.way, 7)

## An open artery beats, a pierced lung bubbles
func _bleeds(a: Actor, dt: float) -> void:
	var beat: float = a.get_meta("beat", 0.0) - dt
	if beat <= 0.0:
		var much: float = a.traits.get("spurt", 0.0)
		beat = 0.42 if a.running else 0.62
		var hole: Vector2 = (a.traits.get("hole", Vector2.ZERO) as Vector2).rotated(a.ahead().angle())
		if much > 0.0: main.mod.fx.burst("drops", a.position + hole, hole if hole != Vector2.ZERO else Vector2.UP, 0.25 + much * 0.8)
		elif a.traits.has("froth"): main.mod.fx.burst("drops", a.position + a.ahead() * wide_of(a), a.ahead(), 0.2)
	a.set_meta("beat", beat)

func wide_of(a: Actor) -> float: return Species.of(a.kind).pic[0] * Art.M * 0.33 * a.traits.get("size", 1.0)

# ------------------------------------------------------------ projectiles
func _shoot(a: Actor, aim: Vector2, power: float, holding: bool, height := 0.0) -> void:
	var r := ranged(a.hold)
	if a.busy > 0.0 or not _can_fight(a) or r.is_empty() or a.bag.get(a.hold, 0) <= 0 or a.bag.get(r.ammo, 0) <= 0 or aim.length() < 4.0: return
	if not _pay(a, 4.0): return
	a.busy = 0.37
	a.body.effort(0.8)
	main.give(a, r.ammo, -1)
	var skill: float = main.mod.craft.skill(a, "hunting")
	var wild := lerpf(0.145, 0.027, power) * lerpf(1.0, 0.35, skill) * (0.28 if holding else 1.0) * (1.8 if a.moving else 1.0)
	var way := aim.normalized().rotated(main.animals.rng.randfn(0.0, wild * 0.5))
	main.tell_all("hunt_swing", [a.id, "throw", a.busy, aim, 0.0, 0.0, false])
	var damage: float = r.damage * power * main.strength(a)
	if a.hold != r.ammo: main.mod.craft.worn_by_use(a)
	if a.hold == r.ammo and a.bag.get(a.hold, 0) <= 0: a.hold = ""
	_launch(a, aim, way * r.speed * lerpf(0.44, 1.0, power), r.kind, r.ammo, damage, lerpf(0.43, 0.84, power), {}, height)

func _launch(a: Actor, aim: Vector2, velocity: Vector2, kind: String, ammo: String, damage: float, duration: float, facts := {}, height := 0.0) -> void:
	var id := next_shot
	next_shot += 1
	shots[id] = {"by": a.id, "damage": damage, "ammo": ammo, "cursor": a.position + aim, "facts": facts}
	var loft := Vector2(height, clampf((aim.length() - 9.0) / velocity.length(), 0.04, duration))
	main.tell_all("hunt_shot", [id, a.position + velocity.normalized() * 9.0, velocity, duration, kind, a.id, loft])
	main.animals.noise(a.position, 130.0, a)
	main.tell_stats(a)

func _fly(dt: float) -> void:
	for id: int in shots.keys():
		var s: Dictionary = shots[id]
		var step: Vector2 = s.vel * minf(dt, maxf(0.0, s.left))
		var start: Vector2 = s.pos
		s.left -= dt
		s.pos += step
		if not main.hosting:
			if s.left < -0.5: told("hunt_stop", id)
			continue
		var by: Actor = main.actors.get(s.by)
		var victim: Actor
		var first := INF
		var height := Fight.shot_height(s)
		for a: Actor in main.actors.values():
			if a.position.distance_squared_to(start) > pow(480.0 + step.length(), 2) or not Fight.eligible(by, a): continue
			if a.altitude() > height + 0.45 or s.loft.x > 0.0 and height > damage_height(a.id) + 0.5: continue
			var t := Fight.contact(a, start, s.pos, 4.0)
			if t < first:
				first = t
				victim = a
		if victim: s.pos = start.lerp(s.pos, first)
		# Check blockers up to the first animal, including on slow frames.
		var count := maxi(1, ceili(start.distance_to(s.pos) / 8.0))
		for i in range(1, count + 1):
			var p := start.lerp(s.pos, float(i) / count)
			var material := _blocked(p)
			if material == "": continue
			main.mod.sound.everywhere(material + "_hit", p)
			main.mod.fx.everywhere("burst", material, p, -s.vel.normalized())
			s["blocked"] = true
			s.pos = start.lerp(s.pos, float(i - 1) / count)
			s.left = 0.0
			victim = null
			break
		if victim or s.left <= 0.0: _end(id, s, victim)

func _blocked(p: Vector2) -> String:
	for id: int in main.island.near(p, 13.0):
		var t: Dictionary = main.island.things[id]
		if t.left > 0 and t.kind in ["tree", "rock"]: return "wood" if t.kind == "tree" else "stone"
	for o: Dictionary in main.mod.objects.near(p, 60.0):
		if main.mod.objects.solid(o) > o.pos.distance_to(p): return "wood"
	return ""

func _end(id: int, s: Dictionary, hit: Actor) -> void:
	var by: Actor = main.actors.get(s.by)
	main.tell_all("hunt_stop", id)
	if hit == null:
		if not s.get("blocked", false) and main.island.ground(s.pos) in [Island.RIVER, Island.POND, Island.DEEP, Island.SHALLOW]:
			main.mod.sound.everywhere("splash", s.pos, 1.35, 0.65)
			main.mod.fx.everywhere("burst", "splash", s.pos, -s.vel.normalized(), 0.75)
		elif not s.get("blocked", false):
			main.mod.sound.everywhere("thump", s.pos, 1.35, 0.52)
			main.mod.fx.everywhere("burst", "dust", s.pos, -s.vel.normalized(), 0.75)
		lay(s.ammo, s.pos, 1, s.facts)
		return
	var m := hit.mind
	var falls := clampf(0.6 + s.left, 0.6, 1.0)
	var way: Vector2 = s.vel.normalized()
	match s.kind:
		"bola":
			if Species.of(hit.kind).mass <= 5.0: m.stuck = 7.0
			lay(s.ammo, hit.position)
		"poison": m.poison = 11.0
		"arrow", "spear":
			m.arrows[s.ammo] = m.arrows.get(s.ammo, 0) + 1
			if s.kind == "spear": m.embedded.get_or_add(s.ammo, []).append(s.facts)
			# Keep a bounded picture of the shafts and all recoverable items.
			m.shafts.append([s.kind, (s.pos - hit.position).rotated(-hit.aim), way.angle() - hit.aim])
			if m.shafts.size() > 6: m.shafts.pop_front()
			hit.traits["shafts"] = m.shafts.duplicate(true)
		_: lay(s.ammo, hit.position)
	var offset := Fight.location(hit, s.cursor, s.pos, true)
	main.animals.hurt(hit, s.damage * falls, by, {"aim": offset, "kind": s.kind, "way": way, "ranged": true,
		"sound": "club_hit" if s.kind in ["stone", "bola"] else "impale",
		"force": 30.0 if s.kind == "spear" else 9.0, "stun": 0.33 if s.kind == "stone" else 0.0})

# ------------------------------------------------------------ bodies
func blade(a: Actor) -> bool:
	if a.hold in ["axe", "spear"]: return true
	var tags: Array = Items.DATA.get(a.hold, {}).get("tags", [])
	return tags.has("blade") or tags.has("knife") or "knife" in a.hold

func reach(a: Actor) -> Dictionary:
	var best := {}
	var least := 46.0
	for b: Actor in main.actors.values():
		if b.kind == "player" or not b.dead or b.mind.has("loot") and b.mind.loot.is_empty() and b.meat <= 0: continue
		var d: float = b.position.distance_to(a.position) - Species.of(b.kind).wide * b.traits.get("size", 1.0) * 0.8
		if d < least:
			least = d
			best = {"do": "butcher", "id": b.id, "say": "Butcher" if not b.traits.get("bare", false) or blade(a) else "Needs a blade", "near": minf(b.position.distance_to(a.position), maxf(d, 0.0))}
	if not best.is_empty(): return best
	if crouch_of(a) and not a.traits.get("mud", false) and (main.island.can_drink(a.position) or Species.biome(main.island, a.position) == "swamp"): return {"do": "mud", "say": "Smear mud", "near": 49.0}
	return {}

func crouch_of(a: Actor) -> bool: return a.traits.get("crouch", false) or (a == main.me and crouch)

func use(a: Actor, r: Dictionary) -> bool:
	if r.do == "mud":
		main.animals.show(a, "mud", true, false)
		a.set_meta("mud", 260.0)
		main.mod.sound.everywhere("splash", a.position, 0.8, 0.6)
		return true
	if r.do != "butcher": return false
	var b: Actor = main.actors.get(r.id)
	if b and b.dead: butcher(a, b)
	return true

func butcher(a: Actor, b: Actor) -> void:
	var loot: Dictionary = b.mind.get("loot", {})
	var sharp := blade(a)
	var skill: float = main.mod.craft.skill(a, "butchering")
	for k: String in TAKE:
		if loot.get(k, 0) <= 0 or not (sharp or k in BY_HAND): continue
		var n := mini(loot[k], 2 if skill > 0.5 else 1)
		loot[k] -= n
		if loot[k] <= 0: loot.erase(k)
		main.mod.craft.learn(a, "butchering", LEARN.get(k, 0.5))
		main.mod.sound.everywhere("chop", b.position, 1.5, 0.4)
		if k in ["hide", "thick_hide"] and main.animals.rng.randf() > 0.65 + skill * 0.35 + (0.1 if not a.hold in ["axe", "spear"] else 0.0): main.tell(a.id, "note", "Hide ruined")
		else: main.gained(a, k, n)
		if k == "bone" and Items.NAMES.has("marrow") and (a.hold == "axe" or "hammer" in a.hold): main.gained(a, "marrow")
		break
	a.body.effort(1.2 if sharp else 1.8)      # it is heavy work
	recover_weapons(b, a)
	b.mind["stripped"] = true
	main.mod.tracks.bleed(b.position, 0.3)
	main.animals.ready(b)
	if loot.is_empty(): b.back = minf(b.back, 200.0)      # the bones stay a while

## Hand ammunition back once. Extra spears retain their own material and
## durability and fall to the ground if the player already owns one.
func recover_weapons(b: Actor, a: Actor = null) -> void:
	for k: String in b.mind.get("arrows", {}):
		var n: int = b.mind.arrows[k]
		for facts: Dictionary in b.mind.get("embedded", {}).get(k, []):
			if a and not a.bag.has(k): main.mod.craft.receive(a, {k: 1}, {k: [facts]}, true)
			else: lay(k, b.position, 1, facts)
			n -= 1
		if n <= 0: continue
		if a: main.gained(a, k, n)
		else: lay(k, b.position, n)
	b.mind["arrows"] = {}
	b.mind["embedded"] = {}
	b.mind["shafts"] = []
	b.traits.erase("shafts")

# ------------------------------------------------------------ nests and things on the ground
func _picture(name: String, wide: float, foot := 0.62) -> Node2D:
	var n := Node2D.new()
	for sh: bool in [true, false]:
		var s := Sprite2D.new()
		s.name = "shadow" if sh else "art"
		s.texture = Art.picture(name + ("_shadow" if sh else ""))
		var w := wide * (1.6 if sh else 1.0)
		s.scale = Vector2.ONE * w * Art.M / s.texture.get_width()
		s.offset = Vector2(0, (0.5 - foot) * s.texture.get_height())
		if sh: Art.as_shadow(s)
		n.add_child(s)
	return n

func _nest_node(o: Dictionary) -> Node2D: return _picture("nest%d" % clampi(o.data.eggs, 0, 3), 1.5 * clampf(sqrt(Species.of(o.data.kind).mass) * 0.6, 0.7, 2.4))
func _laid_node(o: Dictionary) -> Node2D:
	return _picture("nest_egg" if o.data.item.begins_with("egg") else "nest_bundle", 0.8)
func _laid_use(a: Actor, o: Dictionary) -> void:
	var item: String = o.data.item
	if Items.one_only(item) and a.bag.has(item):
		main.tell(a.id, "note", "Already carrying " + Items.NAMES[item].to_lower())
		return
	main.mod.craft.receive(a, {item: o.data.n}, {item: [o.data.get("facts", {})]}, true)
	main.mod.objects.remove(o.id)

func nest_changed(o: Dictionary) -> void: main.mod.objects.changed(o.id)

func _nest_say(a: Actor, o: Dictionary) -> String:
	return "Take egg" if o.data.eggs > 0 and (o.data.get("owner", "") in ["", a.character_id]) else ""
func _nest_use(a: Actor, o: Dictionary) -> void:
	if o.data.eggs <= 0: return
	o.data.eggs -= 1
	main.gained(a, "egg_" + o.data.kind)
	nest_changed(o)
	if o.data.get("owner", "") != "": return
	var parent: Actor
	for b: Actor in main.animals.near(o.pos, 460.0):      # the parents
		if b.kind != o.data.kind or b.dead or b.mind.age < Species.GROWN: continue
		if parent == null or b.id == o.data.get("mother", 0): parent = b
		main.animals.wake(b)
		if Species.of(b.kind).temper == "flee" and Species.of(b.kind).mass < 3.0 and Species.base(b.kind) != "ashstrider": continue
		b.mind.mad = 9.0
		b.mind.prey = a.id
		if Species.base(b.kind) in ["ashstrider", "bellower"]:
			b.mind.panic = 0.0
			main.animals._charge(b, a, false)
	if parent: main.animals.calls.say(parent, "alarm", "player")
	else: main.mod.sound.everywhere("leaves", o.pos, 1.1, 0.6)

func _nests(t: float) -> void:
	var animals: Animals = main.animals
	for o: Dictionary in main.mod.objects.of("nest"):
		var mine: String = o.data.get("owner", "")
		if main.island.ground(o.pos) not in [Island.GRASS, Island.FOREST, Island.SAND]:      # the water has it
			main.mod.objects.remove(o.id)
			continue
		if o.data.eggs <= 0:
			o.data["left"] = minf(o.data.get("left", 0.0), 60.0) - t
			if o.data.left <= 0.0: main.mod.objects.remove(o.id)
			continue
		if mine != "" and not main.fires.values().any(func(f: Thing) -> bool: return f.fuel > 0.0 and f.position.distance_to(o.pos) < 130.0): continue      # it needs warmth
		o.data["left"] = o.data.get("left", 200.0) - t
		if o.data.left > 0.0: continue
		if mine == "" and not main.players().any(func(p: Actor) -> bool: return p.position.distance_to(o.pos) < Animals.GONE):      # hatched with nobody there
			for i in o.data.eggs: animals.wilds.add(o.data.kind, o.pos, 0.02, animals.rng.randf() < 0.5, o.data.get("herd", 0), o.pos)
			animals.births += o.data.eggs
			main.mod.objects.remove(o.id)
			continue
		for i in o.data.eggs:
			var a := animals.make(o.data.kind, o.pos + Vector2.from_angle(i * 2.1) * 16.0, 0.02)
			a.mind.herd = o.data.get("herd", 0)
			a.mind.mother = o.data.get("mother", 0)
			a.mind.mum = o.data.get("mum", 0)
			a.mind.full = 60.0
			animals.births += 1
			if mine != "": main.mod.taming.own(a, mine)
			if i == 0: animals.calls.say(a, "offspring")
		animals.fewer(o.data.kind, o.pos, -0.12)
		o.data.eggs = 0
		o.data.left = 90.0
		nest_changed(o)

## Dry ground that stays dry when the tide is in and the rivers are full
func dry(p: Vector2) -> bool:
	var land: Island = main.island
	for i in 9:
		var q := p + (Vector2.from_angle(i * TAU / 8.0) * 44.0 if i < 8 else Vector2.ZERO)
		if land.ground(q) not in [Island.GRASS, Island.FOREST, Island.SAND] or not land.walkable(q): return false
		if land.has_method("height") and not World3.in_cave(q):
			if land.height(q) < 0.06 or land.river(q) > -0.7: return false
			if land.has_method("bog") and land.bog(q) > -0.4: return false
	return true

## Looked for close by first. Water hunters come out onto the bank
func _nest_spot(a: Actor) -> Vector2:
	var s := Species.of(a.kind)
	var turn: float = main.animals.rng.randf() * TAU
	for far: float in ([90.0, 150.0, 230.0, 320.0] if s.temper == "ambush" else [s.wide + 20.0, 80.0, 150.0]):
		for i in 8:
			var p: Vector2 = a.position + Vector2.from_angle(turn + i * TAU / 8.0) * far
			if main.island.near(p, 40.0).is_empty() and dry(p): return p
	return Vector2.INF

func _breed() -> void:
	var animals: Animals = main.animals
	var spring: bool = main.mod.sky.season == Weather.SPRING
	for a: Actor in main.actors.values():
		if a.kind == "player" or a.dead or a.mind.is_empty() or a.mind.male or a.mind.age < Species.GROWN or a.mind.mated > 0.0 or a.mind.panic > 0.0 or a.mind.full < 40.0 or a.mind.wet < 40.0 or a.mind.age > Species.OLD * 0.9: continue
		if main.mod.sky.reserve < 0.3 and animals.rng.randf() > main.mod.sky.reserve * 3.0: continue      # few are born in a drought
		var s := Species.of(a.kind)
		if not s.has("young") or animals.rng.randf() > (0.10 if spring else 0.025) * s.get("nests", 1.0): continue
		var mate := animals.near(a.position, 600.0).filter(func(b: Actor) -> bool: return b.kind == a.kind and not b.dead and b.mind.male and b.mind.age > Species.GROWN and b.mind.tame.get("owner", "") == a.mind.tame.get("owner", ""))
		if mate.is_empty() and (s.group[0] > 1 or not a.mind.tame.is_empty() or not animals.wilds.mate(a.kind, a.position)) or main.mod.objects.near(a.position, 900.0, "nest").size() > 2 or animals.count(a.kind, a.position) > s.around * 1.5 + 2: continue
		var p := _nest_spot(a)
		if p == Vector2.INF: continue
		a.mind.mated = main.DAY * (1.0 if s.eats == "plants" else 2.4)
		animals.calls.say(a, "courtship")
		a.mind.full -= 40.0
		if s.temper != "ambush": a.mind.home = p
		var d := {"kind": a.kind, "eggs": animals.rng.randi_range(1, s.young), "left": main.DAY * 0.6, "herd": a.mind.herd, "mother": a.id, "mum": a.mind.uid}
		if not a.mind.tame.is_empty(): d["owner"] = a.mind.tame.owner
		main.mod.objects.add("nest", p, d)

# ------------------------------------------------------------ the old king
func land_of_king() -> Vector2:
	if main.island is World3: return main.island.heart()
	var s: Vector2 = main.island.start
	return s * maxf(0.0, 1.0 - 17000.0 / maxf(1.0, s.length()))
const REALM := 14500.0

## The old king has a family out of sight. One of them follows him; when none is left, there is no king any more
func _kin(t: float) -> void:
	var rng: RandomNumberGenerator = main.animals.rng
	var d: float = t / main.DAY
	var kin: Array = king.get_or_add("kin", [[6.0, false], [1.2, true]])
	for k: Array in kin.duplicate():
		k[0] += d
		if rng.randf() < Wilds.chance(1.8 if k[0] > Species.OLD else 0.03 if k[0] < Species.GROWN else 0.0, d): kin.erase(k)
	var male: bool = king.dead <= 0.0 or kin.any(func(k: Array) -> bool: return k[1] and k[0] > Species.GROWN)
	if male and kin.size() < 4 and kin.any(func(k: Array) -> bool: return not k[1] and k[0] > Species.GROWN) and rng.randf() < Wilds.chance(0.25, d): kin.append([0.0, rng.randf() < 0.5])

func _heir() -> void:
	var kin: Array = king.kin
	var best := []
	for k: Array in kin: if k[0] >= Species.GROWN and (best.is_empty() or k[1] and not best[1] or k[1] == best[1] and k[0] > best[0]): best = k
	if best.is_empty(): return
	var others := kin.filter(func(k: Array) -> bool: return k != best)
	_crown()
	if king.dead > 0.0: return
	king["kin"] = others
	king.mind = {"age": best[0], "male": best[1]}

func _crown(first := false) -> void:
	var animals: Animals = main.animals
	for i in 60:
		var p := land_of_king() + Vector2.from_angle(animals.rng.randf() * TAU) * animals.rng.randf() * REALM * 0.8
		if not main.island.walkable(p) or p.distance_to(main.island.start) < 9000.0: continue
		king = {"at": p, "to": p, "hp": Species.ALL.old_king.hp, "name": Animals.FIRST[animals.rng.randi() % Animals.FIRST.size()] + Animals.LAST[animals.rng.randi() % Animals.LAST.size()], "roar": 60.0, "mind": {"age": 9.0, "scars": 2, "male": true}, "dead": 0.0, "since": 0.0 if first else main.days}
		return

func _note_king(a: Actor) -> void:
	king.at = a.position
	king.hp = a.hp
	king.mind = main.animals.pack(a)[7]

func king_away(a: Actor) -> void:
	if not a.dead: _note_king(a)
	king.erase("id")
	main.animals.gone(a)

func _king(t: float) -> void:
	if king.is_empty(): return
	var animals: Animals = main.animals
	_kin(t)
	if king.dead > 0.0:
		king.dead = maxf(0.01, king.dead - t)
		if king.dead <= 0.01: _heir()
		return
	var a: Actor = main.actors.get(king.get("id", 0))
	if a: king.at = a.position
	else:
		var d: Vector2 = king.to - king.at
		if d.length() < 80.0:
			for i in 12:
				var p := land_of_king() + Vector2.from_angle(animals.rng.randf() * TAU) * sqrt(animals.rng.randf()) * REALM
				if main.island.walkable(p):
					king.to = p
					break
		else: king.at += d.limit_length(55.0 * t)
		king.hp = minf(Species.ALL.old_king.hp, king.hp + t * 0.8)
		king.mind["age"] = king.mind.get("age", 9.0) + t / main.DAY
		if king.mind.age > Species.OLD and animals.rng.randf() < Wilds.chance(1.8, t / main.DAY):
			king.dead = main.DAY
			return
		for p: Actor in main.players():
			if p.position.distance_to(king.at) > 2300.0 or (main.days <= 1 and p.position.distance_to(main.island.start) < 5000.0): continue
			var at := animals.spot("old_king", king.at, 0.0, 500.0)
			if at == Vector2.INF or main.players().any(func(q: Actor) -> bool: return q.position.distance_to(at) < 900.0): continue
			a = animals.make("old_king", at, king.mind.get("age", 9.0))
			a.mind.merge(king.mind.duplicate(true), true)
			a.mind.name = king.name
			a.hp = king.hp
			a.mind.home = at
			animals.ready(a)
			king["id"] = a.id
			break
	if a and not a.dead and a.mind.do in ["idle", "walk"]: a.mind.home = a.mind.home.lerp(king.to, 0.004)
	king.roar -= t
	if king.roar > 0.0: return
	king.roar = animals.rng.randf_range(80.0, 170.0)
	if a and a.mind.do == "sleep": return
	# Heard well beyond the distance at which the king has a live actor.
	main.mod.sound.everywhere("roar_old_king", a.position if a else king.at, 0.92, 1.4, a.id if a else 0)
	if a: animals.noise(a.position, 1400.0, a)

func died(a: Actor) -> void:
	if a.kind == "old_king":
		king.erase("id")
		king["dead"] = main.DAY
		main.tell_all("note", king.get("name", "The old king") + " is dead.")
	if a.kind == "player":
		for k: String in ["crouch", "brace", "mud", "drawing"]: a.traits.erase(k)
		safe.erase(a.id)
		active.erase(a.id)

# ------------------------------------------------------------ steps
func host_step(dt: float) -> void:
	for id: int in safe.keys():
		safe[id] -= dt
		if safe[id] <= 0.0: safe.erase(id)
	for a: Actor in main.players():
		for key: String in ["guard_wait", "parry"]:
			if a.has_meta(key): a.set_meta(key, maxf(0.0, a.get_meta(key) - dt))
		# Guests run their own movement. Mirror their breath recovery for
		# authoritative attack and guard costs without double charging.
		if a != main.me:
			var change := -7.0 if a.running else 7.0 if a.moving else 14.0
			if a.traits.has("drawing"): change -= 17.0
			a.wind = clampf(a.wind + dt * change, 0.0, main.most_breath(a))
	for id: int in active.keys():
		var move: Dictionary = active[id]
		_advance(main.actors.get(id), move, dt)
		if move.age >= Fight.CLOSE: active.erase(id)

func host_tick() -> void:
	breed += 0.5
	_king(0.5)
	for p: Actor in main.players():
		if p.dead or p.traits.get("drawing", p.hold) != p.hold: p.traits.erase("drawing")
		if not p.traits.get("mud", false): continue
		var left: float = p.get_meta("mud", 0.0) - 0.5 * (1.0 + 6.0 * main.mod.sky.rain)
		p.set_meta("mud", left)
		if left <= 0.0 or main.island.ground(p.position) == Island.RIVER and p.moving: main.animals.show(p, "mud", false, false)
	if breed < 5.0: return
	_nests(breed)
	_breed()
	main.animals.recover(breed)
	breed = 0.0

func gathered(a: Actor, t: Dictionary) -> void:
	if t.kind in ["tree", "rock"]: main.animals.noise(a.position, 420.0 if a.hold == "axe" else 200.0, a)

func step(dt: float) -> void:
	if main.me == null: return
	_mine(dt)
	_pull_out(dt)
	_fly(dt)
	for a: Actor in main.actors.values():
		if a.kind != "player":
			_dress(a, dt)
			if not a.dead and (a.traits.has("spurt") or a.traits.has("froth")): _bleeds(a, dt)
		else:
			a.scale.y = 0.88 if crouch_of(a) and not a.dead else 1.0
			a.art.self_modulate = Color(0.72, 0.62, 0.50) if a.traits.get("mud", false) else Color.WHITE

## What stands in the traits of an animal, made visible
func _dress(a: Actor, dt: float) -> void:
	var t := a.traits
	var size: float = t.get("size", 1.0)
	a.scale = Vector2.ONE * size
	var s := Species.of(a.kind)
	if s.has("flies"):
		var alt := move_toward(a.get_meta("alt", 0.0), s.flies * t.get("alt", 0) if not a.dead else 0.0, dt * 110.0)
		a.set_meta("alt", alt)
		a.art.position.y = -alt / size
		a.over.position.y = -alt / size
		a.art.z_index = 7 if alt > 30.0 else 0
		if alt > 6.0: a.moving = true
	a.shadow.visible = not t.has("hid")
	var c: Color = TONES[t.get("tone", 0) % TONES.size()]
	if t.get("scars", 0) > 0: c = c * Color(0.86, 0.80, 0.80)
	if t.has("hid"): c *= Color(0.72, 0.88, 0.91, 0.84)
	a.art.self_modulate = a.art.self_modulate.lerp(c, minf(1.0, dt * 6.0))
	a.art.rotation = sin(a.walk * 0.8) * 0.09 * t.get("limp", 0.0) if a.moving else 0.0
