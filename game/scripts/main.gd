extends Node2D
## Runs a game. One player hosts: their computer decides everything except where the friend walks.
## Messages: a player asks the host with ask(), the host answers with tell() or tell_all().

const VERSION := "0.9"
const DAY := 900.0             # seconds in a full day and night
const WALK := Actor.WALK
const RUN := Actor.RUN
const SAVE_EVERY := 60.0
const ZOOM := 2.3              # how close the camera starts; the wheel changes it
const ZOOMS := [1.35, 4.2]
const SEND := 2200.0          # how far away a friend is told about animals
const SIGHT := 1500.0         # how far the view can slide while scouting: nearly 60 m
const MOST_PLAYERS := 8

var port := 24555
var island: Island
var world_seed := 0
var hosting := false
var playing := false
var joining := false
var quitting := false
var clock := 0.30              # 0 is midnight, 0.5 is noon
var days := 1
var me: Actor
var my_name := "Player"
var actors := {}               # players have their network number, animals a negative one
var spots := {}                # drawings of the things on the ground, by id
var fires := {}
var next_fire := 1
var number := 0                # which saved island this is
var island_name := ""
var save_wait := SAVE_EVERY
var left_behind := {}          # what a friend had when they left, by character ID
var scenery: Scenery
var entities := Node2D.new()
var faded := {}
var tint := CanvasModulate.new()
var camera := Camera2D.new()
var ahead := Vector2.ZERO      # how far the view has slid towards the pointer
var zoom := ZOOM
var view: View
var zooming := false
var hud: Hud
var animals: Animals
var send_wait := 0.0
var sent := 0
var stat_wait := 0.0
var characters := preload("res://scripts/characters.gd").new()
var death_note := ""
var save_question: UIDialog
var join_attempt := 0
var chase := 0.0
var bindings := preload("res://scripts/wild/bindings.gd").new()
var wild: Node3D
var dressing: SubViewport
var hint := ""
var mod: Dictionary = {}       # every module by name: main.mod.sky, main.mod.medical ... see modules.gd
var heard_traits := {}         # friend: the last word about each actor, which can come before the actor itself
var told_traits := {}          # host: what every friend was last told about each actor

func _ready() -> void:
	for a in OS.get_cmdline_user_args():      # the test players never touch your own islands
		if a.begins_with("--bot="):
			Saves.dir = "user://test_islands"
			port = 24577
		if a.begins_with("--port="):      # lets several tests run side by side
			port = a.trim_prefix("--port=").to_int()
			Saves.dir = "user://test_islands/%d" % port
	mod = Modules.make(self)
	get_tree().auto_accept_quit = false
	scenery = Scenery.new(self)
	add_child(scenery)
	camera.zoom = Vector2.ONE * ZOOM
	entities.y_sort_enabled = true
	add_child(entities)
	add_child(tint)
	add_child(camera)
	view = View.new(self)
	add_child(view)
	add_child(preload("res://scripts/reflections.gd").new(self))
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	add_child(bindings)
	bindings.setup(self)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(send_hello)
	multiplayer.connection_failed.connect(func() -> void: stop("Could not reach that address. Is your friend hosting?"))
	multiplayer.server_disconnected.connect(func() -> void: stop("The host closed the game."))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot="):
			# --bot=host runs host() in tests/bot.gd; --bot=medical:host runs host() in tests/medical.gd
			var which := a.trim_prefix("--bot=")
			var bot: Node = load("res://tests/%s.gd" % (which.get_slice(":", 0) if ":" in which else "bot")).new()
			bot.set("part", which.get_slice(":", 1) if ":" in which else which)
			bot.set("main", self)
			add_child(bot)

# ------------------------------------------------------------ starting and stopping
## Hosts a new island, or carries on with a saved one when given its number.
## how, for a new one: {"name", "mode" (see Rules.MODES), "set" (the sliders of "custom")}
func host_game(who: String, fixed_seed := 0, saved := 0, how := {}) -> void:
	var old := Saves.read(saved) if saved > 0 else {}
	if saved > 0 and old.is_empty():
		hud.show_menu("That world could not be read.")
		return
	var peer: MultiplayerPeer = mod.net.host_peer()
	if peer == null:
		hud.show_menu("Could not host. Is another copy already hosting on this computer?")
		return
	multiplayer.multiplayer_peer = peer
	hosting = true
	my_name = who
	clock = 0.30
	days = 1
	next_fire = 1
	number = saved if saved > 0 else Saves.free_number()
	island_name = old.get("name", "") if saved > 0 else how.get("name", "")
	if island_name == "": island_name = "World %d" % number
	if saved == 0: mod.rules.choose(how.get("mode", "standard"), how.get("set", {}))
	save_wait = SAVE_EVERY
	build(old.seed if saved > 0 else fixed_seed if fixed_seed != 0 else randi_range(1, 999999999), old.get("world", 1) if saved > 0 else how.get("world", 4))
	var survivor := characters.start(old)
	me = add_player(1, who)
	me.character_id = survivor
	me.legacy_name = old.get("host", {}).get("title", who)
	me.local = true
	animals = Animals.new(self)
	if saved > 0: unpack(old)
	else: animals.fill()
	if saved > 0:
		for k: String in mod:
			if old.get("mods", {}).get(k) != null: mod[k].load_world(old.mods[k])
		if characters.migrating:
			mod.taming.migrate()
			characters.migrating = false
	begin()
	save()

# ------------------------------------------------------------ saving (host)
func pack_player(a: Actor) -> Dictionary:
	var mods := {}
	for k: String in mod:
		var d: Variant = mod[k].save_player(a)
		if d != null: mods[k] = d
	return {"title": a.title, "bag": a.bag.duplicate(), "hp": a.hp, "body": a.body.pack(), "at": a.position, "dead": a.dead, "hold": a.hold, "camp": a.camp, "mods": mods}

func unpack_player(a: Actor, k: Dictionary) -> void:
	a.bag = k.bag.duplicate()
	a.hp = k.hp
	if k.has("body"): a.body.unpack(k.body)
	else:      # an island saved by version 0.2
		a.body.energy = 200.0 + k.food * 8.0
		a.body.water = k.water
	a.hold = k.hold
	a.camp = k.get("camp", Vector2.INF)
	a.position = k.at
	a.goal = k.at
	for m: String in k.get("mods", {}):
		if mod.has(m): mod[m].load_player(a, k.mods[m])
	if k.dead: revive(a)

func save() -> bool:
	if not hosting or not playing: return false
	var things := []
	for id: int in island.changed: things.append([id] + island.changed[id])
	var burning := []
	for f: int in fires: burning.append([f, fires[f].position, fires[f].fuel, fires[f].get_meta("cold", 0.0)])
	var beasts := []
	for a: Actor in actors.values():
		if a.kind != "player": beasts.append(animals.pack(a))
	var friends := left_behind.duplicate(true)
	for a: Actor in players():
		if a != me: friends[a.character_id] = pack_player(a)
	var mods := {}
	for k: String in mod:
		var d: Variant = mod[k].save_world()
		if d != null: mods[k] = d
	var ok := Saves.write(number, {"characters": characters.pack(), "mods": mods, "name": island_name, "mode": mod.rules.mode, "seed": world_seed, "world": island.sort, "clock": clock, "days": days, "things": things, "fires": burning,
		"next_fire": next_fire, "animals": beasts, "host": pack_player(me), "friends": friends, "at": int(Time.get_unix_time_from_system())})
	if not ok: hud.note("The world could not be saved. Is the disk full?")
	return ok

func unpack(d: Dictionary) -> void:
	clock = d.clock
	days = d.days
	next_fire = d.next_fire
	for t: Array in d.things:
		if t.size() < 4 and not island.things.has(t[0]): continue
		if t.size() > 3: island.changed[t[0]] = [t[1], t[2], t[3]]
		island.set_left(t[0], t[1], t[2], t.size() > 4 and t[4])
	for f: Array in d.fires:
		_set_fire(f[0], f[1], f[2])
		fires[f[0]].set_meta("cold", f[3])
	for b: Array in d.animals: animals.put_back(b)
	left_behind = d.friends.duplicate(true)
	unpack_player(me, d.host)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: request_quit()

func request_quit() -> void:
	if quitting or is_instance_valid(save_question): return
	if hosting and playing and not save():
		_save_failed(true)
		return
	_exit_game()

func _save_failed(exit_game: bool, why := "") -> void:
	if is_instance_valid(save_question): return
	var retry := request_quit if exit_game else stop.bind(why)
	var abandon := _exit_game if exit_game else _leave.bind(why)
	var warning := "Check free space and folder permissions. Retry to save your latest progress, or cancel to keep playing."
	save_question = UI.confirm("Could not save the world", "Retry", _resolve_save.bind(retry), warning, "main")
	save_question.name = "SaveFailed"
	save_question.content.add_child(UI.button("Quit without saving" if exit_game else "Leave without saving", _resolve_save.bind(abandon), "danger"))

func _resolve_save(action: Callable) -> void:
	if not is_instance_valid(save_question): return
	save_question.queue_free()
	save_question = null
	action.call()

func _exit_game() -> void:
	if quitting: return
	quitting = true
	if mod.sound.on:
		mod.sound.shutdown()
		# Give the mixer time to retire the active Vorbis decoders before engine teardown.
		await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().quit()

func join_game(who: String, address: String) -> void:
	var peer: MultiplayerPeer = mod.net.join_peer(address)
	if peer == null:
		hud.show_menu("That address does not look right.")
		return
	join_with(who, peer)

func send_hello() -> void:
	if not joining: return
	# Older hosts only accept two fields. Let them explain a version mismatch.
	ask("hello", [my_name, VERSION])

func send_profile() -> void:
	if not joining: return
	_watch_join()
	ask("hello", [my_name, VERSION, characters.profile(), characters.claim])

## Goes in through a connection that is being made: an address, or a friend on Steam (modules/net.gd)
func join_with(who: String, peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	my_name = who
	joining = true
	characters.choosing = false
	characters.claim = ""
	_watch_join()

func _watch_join() -> void:
	join_attempt += 1
	var attempt := join_attempt
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		if joining and not characters.choosing and attempt == join_attempt: stop("No answer from that address. Is your friend hosting?"))

## `sort` is 1 for the small islands of the first versions and 2 for World, 3 for the archipelago and 4 for the boundless world
func build(s: int, sort: int) -> void:
	world_seed = s
	Island.cave = null
	Cave.lay(false)
	island = World4.new(s) if sort == 4 else World3.new(s) if sort == 3 else World.new(s) if sort == 2 else Island.new(s)
	Island.cave = Cave.new(island, s) if sort >= 2 else null

func begin() -> void:
	playing = true
	joining = false
	camera.position = me.position
	view.start()
	scenery.fill(me.position)
	camera.make_current()
	camera.reset_smoothing()
	for m: Module in mod.values(): m.begin()
	if DisplayServer.get_name() != "headless":
		wild = load("res://scripts/wild/scene.gd").new()
		add_child(wild)
		wild.setup(self)
	hud.show_game()

func stop(why := "") -> bool:
	if is_instance_valid(save_question): return false
	if hosting and playing and not save():
		_save_failed(false, why)
		return false
	_leave(why)
	return true

func _leave(why: String) -> void:
	characters.choosing = false
	characters.claim = ""
	death_note = ""
	chase = 0.0
	bindings.close()
	if wild:
		wild.retire()
		wild.queue_free()
		wild = null
	if dressing:
		dressing.queue_free()
		dressing = null
	for m: Module in mod.values(): m.clear()
	told_traits.clear()
	heard_traits.clear()
	joining = false
	playing = false
	hosting = false
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	scenery.clear()
	for n in entities.get_children(): n.queue_free()
	faded.clear()
	actors.clear()
	spots.clear()
	fires.clear()
	left_behind.clear()
	animals = null
	me = null
	tint.color = Color.WHITE
	hud.show_menu(why)

func add_player(id: int, who: String) -> Actor:
	var a := add_actor(id, "player", island.start + Vector2(0 if id == 1 else 34, 0))
	a.title = who
	a.character_id = characters.temporary(id)
	a.body = Body.new()
	return a

func add_actor(id: int, kind: String, at: Vector2) -> Actor:
	var a := Actor.new()
	a.id = id
	a.kind = kind
	a.main = self
	if kind == "player" and id != 1: a.coat = Color.from_hsv(fposmod(0.58 + absi(id) % 97 * 0.31, 1.0), 0.42, 0.52)
	a.position = at
	a.goal = at
	a.hp = Actor.FULL[kind]
	# Reliable appearance updates can arrive before the first movement snapshot.
	if not hosting and heard_traits.has(id): a.traits = heard_traits[id]
	entities.add_child(a)
	actors[id] = a
	return a

func drop_actor(id: int) -> void:
	if actors.has(id):
		actors[id].queue_free()
		actors.erase(id)

func players() -> Array:
	return actors.values().filter(func(a: Actor) -> bool: return a.kind == "player")

func _peer_left(id: int) -> void:
	if not hosting or not actors.has(id): return
	var a: Actor = actors[id]
	told_traits.erase(id)
	left_behind[a.character_id] = pack_player(a)
	hud.note(a.title + " left. Their things are kept for next time.")
	drop_actor(id)
	save()

# ------------------------------------------------------------ messages
func ask(what: String, data: Variant = null) -> void:
	if hosting: _asked(1, what, data)
	else: request.rpc_id(1, what, data)

func tell(id: int, what: String, data: Variant = null) -> void:
	if id == 1: _told(what, data)
	elif multiplayer.get_peers().has(id): message.rpc_id(id, what, data)

func tell_all(what: String, data: Variant = null) -> void:
	for a: Actor in players(): tell(a.id, what, data)

@rpc("any_peer", "call_remote", "reliable")
func request(what: String, data: Variant) -> void:
	if hosting: _asked(multiplayer.get_remote_sender_id(), what, data)

@rpc("authority", "call_remote", "reliable")
func message(what: String, data: Variant) -> void:
	_told(what, data)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func moved(at: Vector2, aim: float, moving: bool, running: bool) -> void:
	if not hosting: return
	var a: Actor = actors.get(multiplayer.get_remote_sender_id())
	if a == null or a.dead or not at.is_finite() or not mod.values().all(func(m: Module) -> bool: return m.can_move(a)): return
	a.goal = at.clamp(Vector2.ONE * -Cave.TO, Vector2.ONE * Cave.TO)
	if is_finite(aim): a.aim = wrapf(aim, -PI, PI)
	a.moving = moving
	a.running = running and moving

@rpc("authority", "call_remote", "unreliable_ordered")
func snapshot(time: float, day: int, list: Array, herd := PackedInt32Array(), whole := true) -> void:
	if not playing: return
	clock = time
	days = day
	var seen := {}
	for e: Array in list:
		var id: int = e[0]
		seen[id] = true
		var a: Actor = actors.get(id)
		if a == null:
			a = add_player(id, e[8]) if e[1] == "player" else add_actor(id, e[1], e[2])
			# Reliable appearance updates can arrive before the first position.
			if heard_traits.has(id): a.traits = heard_traits[id]
		if e.size() > 11: a.character_id = e[11]
		if not a.local:
			a.goal = e[2]
			a.aim = e[3]
			a.moving = e[4]
		a.dead = e[5]
		a.hold = e[6]
		a.hp = e[7]
		if a.body and not a.local:
			a.body.fat = e[9]
			a.body.muscle = e[10]
	for i in range(0, herd.size(), 5):      # animals: id, x, y, flags and kind, health
		var id := herd[i]
		seen[id] = true
		var f := herd[i + 3]
		var species := f >> 8 & 65535
		if species >= Species.ids.size(): continue
		var a: Actor = actors.get(id)
		if a == null or a.kind != Species.ids[species]:
			if a: drop_actor(id)
			a = add_actor(id, Species.ids[species], Vector2(herd[i + 1], herd[i + 2]))
		a.goal = Vector2(herd[i + 1], herd[i + 2])
		a.aim = wrapf((f >> 24 & 255) * TAU / 256.0, -PI, PI)
		a.moving = f & 8 != 0
		a.dead = f & 16 != 0
		a.running = f & 32 != 0
		a.hp = herd[i + 4]
	for id: int in actors.keys():
		if not seen.has(id) and actors[id] != me and (whole or actors[id].kind == "player"): drop_actor(id)

## The host handles what a player wants to do. Nothing in `data` is trusted.
func _asked(from: int, what: String, data: Variant) -> void:
	if what == "hello":
		if data is Array and data.size() in [2,4] and data[0] is String and data[1] is String:
			if data.size() == 2 and data[1] == VERSION:
				if not actors.has(from): message.rpc_id(from, "identify", null)
			else:
				_welcome(from, data[0], data[1], data[2] if data.size() == 4 else "", data[3] if data.size() == 4 else "")
		return
	var a: Actor = actors.get(from)
	if a == null or a.dead: return
	for m: Module in mod.values():
		if m.asked(a, what, data): return
	if not can_act(a): return
	match what:
		"use": mod.labour.begin_use(a, data)
		"hit": if data is Vector2 and data.is_finite(): mod.hunt.strike(a, data)
		"make": if data is String and Items.RECIPES.has(data): _make(a, data)
		"eat": if data is String and Items.FOOD.has(data): _eat(a, data)
		"hold":
			if data is String and (data == "" or Items.TOOLS.has(data) and a.bag.get(data, 0) > 0):
				a.hold = data
				mod.hands.check(a)

func _welcome(id: int, who: String, version: String, profile: Variant = "", claim: Variant = "") -> void:
	if actors.has(id): return
	if version != VERSION:
		message.rpc_id(id, "bye", "Host version %s · Your version %s. Open the launcher to update." % [VERSION, version])
		return
	who = who.strip_edges().left(16)
	if who == "": who = "Friend"
	var result := characters.resolve(profile, claim)
	if result.has("choices"):
		message.rpc_id(id, "legacy", result.choices)
		return
	if result.has("error"):
		message.rpc_id(id, "bye", result.error)
		return
	for present: Actor in players():
		if present.character_id == result.id:
			message.rpc_id(id, "bye", "That survivor is already playing in this world.")
			return
	var a := add_player(id, who)
	a.character_id = result.id
	a.legacy_name = characters.legacy_name(a.character_id)
	if left_behind.has(a.character_id):
		unpack_player(a, left_behind[a.character_id])
		left_behind.erase(a.character_id)
	else:      # somebody new starts beside the host, who may be far from the first beach by now
		a.position = island.slide(me.position, Vector2(34, 0))
		a.goal = a.position
	var changed := []
	for t: int in island.changed: changed.append([t, island.changed[t][0], island.felled(t)])
	var burning := []
	for f: int in fires: burning.append([f, fires[f].position, fires[f].fuel])
	var mods := {}
	for k: String in mod:
		var d: Variant = mod[k].world_for(a)
		if d != null: mods[k] = d
	tell(id, "welcome", var_to_bytes([world_seed, clock, days, a.position, changed, burning, who, island.sort, mods, island_name, a.character_id]).compress(FileAccess.COMPRESSION_GZIP))      # Steam takes half a megabyte at most
	tell_stats(a)
	tell_all("note", who + " has joined.")

## Something the host says has happened.
func _told(what: String, data: Variant) -> void:
	if what == "identify" and joining and not characters.choosing:
		send_profile()
		return
	if what == "legacy" and joining:
		characters.choosing = true
		hud.menu.legacy(data)
		return
	if what == "welcome": data = bytes_to_var(data.decompress_dynamic(1 << 27, FileAccess.COMPRESSION_GZIP))
	elif not playing and what != "bye": return
	for m: Module in mod.values():
		if m.told(what, data): return
	match what:
		"welcome":
			build(data[0], data[7])
			clock = data[1]
			days = data[2]
			my_name = data[6]
			island_name = data[9]
			me = add_player(multiplayer.get_unique_id(), my_name)
			me.character_id = data[10]
			characters.choosing = false
			me.local = true
			me.position = data[3]
			for c: Array in data[4]: _set_left(c[0], c[1], c.size() > 2 and c[2])
			for f: Array in data[5]: _set_fire(f[0], f[1], f[2])
			for k: String in data[8]:
				if mod.has(k): mod[k].world_got(data[8][k])
			begin()
		"bye": stop(data)
		"note": hud.note(data)
		"impact_from": hud.game.struck(data)
		"death_note": death_note = data
		"left": _set_left(data[0], data[1], data.size() >= 4 and data[3] in ["chop", "trample"])
		"fire": _set_fire(data[0], data[1], data[2])
		"stats":
			if me == null: return
			if not hosting: me.body.unpack(data[0])
			me.bag = data[1]
			if data.size() > 3: me.camp = data[3]
			for k: String in data[2]: mod[k].stats_got(data[2][k])
			hud.refresh()
		"swing":
			var id: int = data[0] if data is Array else data
			if actors.has(id):
				var a: Actor = actors[id]
				a.swing = 1.0
				if data is Array:      # an animal's move, see assault.gd; without a name it breaks off
					a.swing = 1.0 if data[1] != "" else 0.0
					a.set_meta("swing_style", data[1])
					a.set_meta("swing_duration", data[2])
					a.set_meta("swing_side", data[3])
		"hurt":
			var a: Actor = actors.get(data[0])
			if a:
				a.flash = 1.0 if a.person() else 0.28      # the wound, the blood and the flinch tell the rest
				if not a.person(): a.hurt_at = a.since
				if data.size() > 4 and a.figure and a.figure.motion: a.figure.motion.impact(a, data[4], data[2])
			var detail: String = " · " + data[6] if data.size() > 6 and data[6] != "" else ""
			hud.pop(data[1], str(data[2]) + detail, Color(1.0, 0.45, 0.35), mod.hunt.damage_height(data[0]))
		"put":
			if me:
				me.position = data
				me.goal = data
		"traits":
			heard_traits[data[0]] = data[1]
			if actors.has(data[0]): actors[data[0]].traits = data[1]

func _set_left(id: int, n: int, cut := false) -> void:
	island.set_left(id, n, 0.0, cut)
	if spots.has(id):
		spots[id].felled = island.felled(id)
		spots[id].change(n)

func _set_fire(id: int, at: Vector2, fuel: float) -> void:
	if fuel < 0.0:
		if fires.has(id):
			fires[id].queue_free()
			fires.erase(id)
		return
	if not fires.has(id):
		var f := Thing.new()
		f.setup("campfire", at, 1, id)
		entities.add_child(f)
		fires[id] = f
	fires[id].fuel = fuel

func tell_stats(a: Actor) -> void:
	var mods := {}
	for k: String in mod:
		var d: Variant = mod[k].stats(a)
		if d != null: mods[k] = d
	tell(a.id, "stats", [a.body.pack(), a.bag, mods, a.camp])

# ------------------------------------------------------------ what the modules have to say
func can_act(a: Actor) -> bool: return mod.values().all(func(m: Module) -> bool: return m.can_act(a))
func can_move(a: Actor) -> bool: return mod.values().all(func(m: Module) -> bool: return m.can_move(a))
func strength(a: Actor) -> float:
	var n := a.body.strength()
	for m: Module in mod.values(): n *= m.strength(a)
	return n
func most_breath(a: Actor) -> float:
	var n := a.body.stamina()
	for m: Module in mod.values(): n *= m.stamina(a)
	return maxf(5.0, n)
func passable(a: Actor, p: Vector2) -> bool:
	for m: Module in mod.values():
		var n := m.passable(a, p)
		if n != 0: return n > 0
	return island.walkable(p)

## Host: a.traits[key] = value is seen by everybody within a quarter of a second. For what others can see: wounds, clothes, crouching...
func _send_traits() -> void:
	for to: Actor in players():
		if to.id == 1: continue
		var knows: Dictionary = told_traits.get_or_add(to.id, {})
		for a: Actor in actors.values():
			if a.kind != "player" and a.position.distance_to(to.goal) > SEND:
				knows.erase(a.id)
				continue
			var h := hash(a.traits)
			if a.traits.is_empty() and not knows.has(a.id) or knows.get(a.id) == h: continue
			knows[a.id] = h
			tell(to.id, "traits", [a.id, a.traits])

# ------------------------------------------------------------ what players do (host)
## The nearest thing a player can use. Both computers work it out the same way: one for the hint, one to do it.
func in_reach(a: Actor) -> Dictionary:
	var best := _usual_reach(a)
	var d: float = best.get("near", 50.0 if best.has("do") else INF)
	for m: Module in mod.values():
		var r := m.reach(a)
		if not r.is_empty() and r.get("near", 40.0) <= d:
			d = r.get("near", 40.0)
			best = r
	return best

## Everything there is to do from here, so that a click can choose
func all_reach(a: Actor) -> Array:
	var list := [_usual_reach(a)]
	if a.traits.get("storey", 0) == 0 and a.body.water < 99.5 and island.can_drink(a.position): list.append({"do": "drink", "say": "Drink · untreated water"})
	for m: Module in mod.values(): list.append(m.reach(a))
	return list.filter(func(r: Dictionary) -> bool: return r.has("do"))

func _usual_reach(a: Actor) -> Dictionary:
	if a.traits.get("storey", 0) != 0: return {}
	var best := {}
	var near := 58.0
	for b: Actor in actors.values():
		if b.kind != "player" and b.dead and b.meat > 0 and b.position.distance_to(a.position) < near:
			near = b.position.distance_to(a.position)
			best = {"do": "meat", "id": b.id, "say": "Take meat", "near": near}
	if not best.is_empty(): return best
	near = 46.0
	for id in island.near(a.position, near):
		var t: Dictionary = island.things[id]
		var d: float = t.pos.distance_to(a.position)
		if t.left > 0 and d < near:
			near = d
			best = mod.labour.gather(a, id)
	if not best.is_empty(): return best
	if a.body.water < 99.5 and island.can_drink(a.position): return {"do": "drink", "say": "Drink · untreated water"}
	return {}

func give(a: Actor, item: String, n := 1) -> void:
	a.bag[item] = a.bag.get(item, 0) + n
	if a.bag[item] <= 0: a.bag.erase(item)

func gained(a: Actor, item: String, n := 1) -> void:
	give(a, item, n)
	if not a.hand_action.is_empty() and a.hand_action.get("taking", false) and a.hand_action.item == "":
		a.hand_action.item = item
	tell(a.id, "note", "+%d %s" % [n, Items.NAMES[item]])

## Only called by Labour at contact, after rechecking the original target.
func finish_use(a: Actor, r: Dictionary) -> void:
	if r.do == "drink" and a.body.water >= 99.5: return
	for m: Module in mod.values():
		if m.use(a, r):
			tell_stats(a)
			return
	if r.do == "gather": a.body.effort(1.0 if island.things[r.id].kind in ["tree", "rock"] else 0.3)
	match r.do:
		"meat":
			var b: Actor = actors[r.id]
			gained(a, "raw_meat")
			b.meat -= 1
			if b.meat <= 0: animals.gone(b)
		"gather":
			var t: Dictionary = island.things[r.id]
			gained(a, Items.THINGS[t.kind].gives)
			if t.kind == "tree" and a.hold == "axe": gained(a, "wood")
			tell_all("left", [r.id, t.left - 1, a.position, a.hand_action.action])
			if t.left <= 0: island.changed[r.id][1] = Items.THINGS[t.kind].back
			for m: Module in mod.values(): m.gathered(a, t)
		"drink":
			a.body.water = minf(100.0, a.body.water + 18.0)
			mod.story.note(a, "drinks")
			mod.sound.everywhere("drink", a.position)
	tell_stats(a)

func _make(a: Actor, what: String) -> void:
	if not Items.can_make(what, a.bag): return
	if what == "campfire":
		var at := a.position + a.ahead() * 30.0
		if not island.walkable(at) or island.ground(at) in [Island.SHALLOW, Island.RIVER]:
			tell(a.id, "note", "A campfire needs dry ground.")
			return
		tell_all("fire", [next_fire, at, Items.FIRE_START])
		next_fire += 1
		a.camp = a.position
		a.traits.camp = a.camp
		a.traits.erase("home_bed")
	for k: String in Items.RECIPES[what]: give(a, k, -Items.RECIPES[what][k])
	if Items.TOOLS.has(what):
		give(a, what)
		a.hold = what
	elif Items.NAMES.has(what): gained(a, what, Items.RULES.get(what, {}).get("makes", 1))
	for m: Module in mod.values(): m.made(a, what)
	tell_stats(a)

func _eat(a: Actor, what: String) -> void:
	if a.busy > 0.0 or a.bag.get(what, 0) <= 0: return
	if what in ["waterskin_full", "waterskin_clean"] and a.body.water >= 99.5:
		tell(a.id, "note", "You're already hydrated.")
		return
	if not a.body.can_eat(Items.FOOD[what][3]):
		tell(a.id, "note", "Your stomach is full. Give it time to digest.")
		return
	mod.labour.eat(a, what)

func finish_eat(a: Actor, what: String) -> void:
	if what in ["waterskin_full", "waterskin_clean"]:
		if a.body.water >= 99.5: return
		mod.story.note(a, "drinks")
	var v: Array = Items.FOOD[what]
	give(a, what, -1)
	a.body.eat(v[0], v[1], v[2], v[3])
	if v[4] < 0.0:
		tell(a.id, "note", "Raw meat hurts your stomach. Cook it at a campfire.")
		harm(a, -v[4], true, {"kind": "food"})
	else: a.hp = minf(100.0, a.hp + v[4])
	for m: Module in mod.values(): m.ate(a, what)
	tell_stats(a)

## how: {"by": Actor, "kind": "bite", "part": "left_leg"}, all optional
func harm(a: Actor, n: float, show := true, how := {}) -> void:
	if a.dead: return
	for m: Module in mod.values(): n = m.hurt_player(a, n, how)
	if n <= 0.0: return
	a.hp = maxf(0.0, a.hp - n)
	if how.get("by") is Actor: tell(a.id, "impact_from", how.by.position)
	if show:
		var cue: String = {"bite":"bite", "claw":"cut", "charge":"club_hit", "tail":"club_hit", "stomp":"club_hit"}.get(how.get("kind", ""), "")
		var direction: Vector2 = how.by.position.direction_to(a.position) if how.get("by") is Actor else Vector2.ZERO
		tell_all("hurt", [a.id, a.position, roundi(n), cue, direction])
	if a.hp <= 0.0: kill_player(a, how)

func kill_player(a: Actor, how: Dictionary) -> void:
	if a.dead: return
	a.hp = 0.0
	a.dead = true
	a.moving = false
	a.back = 6.0
	var lost := 0
	var kept := 0
	for k: String in a.bag:
		if Items.TOOLS.has(k): kept += a.bag[k]
		else: lost += a.bag[k]
	var cause := str(how.get("cause", how.get("kind", "Injury"))).replace("_", " ").capitalize()
	if cause.is_empty(): cause = "Injury"
	if how.get("by") is Actor and how.by.kind != "player": cause += " · " + Species.of(how.by.kind).name
	var where := "home" if a.camp != Vector2.INF else "the starting beach"
	var recap := "%s · %d lost · %d tools kept · Returning to %s" % [cause, lost, kept, where]
	if mod.rules.set_to.permadeath: recap = "%s · Life ended · A new survivor starts on the coast" % cause
	tell(a.id, "death_note", recap)
	for k: String in a.bag.keys():
		if not Items.TOOLS.has(k): a.bag.erase(k)
	tell_stats(a)
	tell_all("note", a.title + " died.")
	for m: Module in mod.values(): m.died(a)

func revive(a: Actor) -> void:
	a.dead = false
	a.hp = 100.0
	var b := a.body
	b.energy = maxf(b.energy, 500.0)
	b.water = 60.0
	b.protein = maxf(b.protein, 25.0)
	b.full = 0.0
	b.gut_cal = 0.0
	b.gut_protein = 0.0
	b.muscle = maxf(20.0, b.muscle * 0.95)
	var at := a.camp if a.camp != Vector2.INF else island.start      # where they last made a campfire, or the first beach
	a.position = at
	a.goal = at
	for m: Module in mod.values(): m.revived(a)
	tell(a.id, "put", a.position)
	tell_stats(a)

# ------------------------------------------------------------ every frame
## Which way and how far to something, such as "Buddy 340 m north"
func way_to(what: String, p: Vector2) -> String:
	if Island.cave and Island.cave.zone(p) != Island.cave.zone(me.position): return ""
	var d := p - me.position
	var m := d.length() / Art.M
	if m < 25.0: return ""
	var side: String = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]
	return "%s  %s %s" % [what, "%d m" % (roundi(m / 10.0) * 10) if m < 1000.0 else "%.1f km" % (m / 1000.0), side]

func ways() -> String: return mod.map.ways()

func dark() -> float:
	return smoothstep(0.02, -0.30, -cos(clock * TAU))      # 0 by day, 1 at night

func _process(dt: float) -> void:
	if not playing or paused(): return
	clock += dt / DAY
	if clock >= 1.0:
		clock -= 1.0
		days += 1
	var d := dark()
	Thing.night = d
	scenery.look.set_shader_parameter("night", d)
	tint.color = Color.WHITE.lerp(Color(1.0, 0.78, 0.60), 4.0 * d * (1.0 - d) * 0.8).lerp(Color(0.17, 0.21, 0.36), d)
	for m: Module in mod.values(): m.step(dt)
	if hosting: _host_step(dt)
	if not playing: return
	_my_step(dt)
	if island is World4 and World4.round_the_world(me.position) != me.position:
		var over := World4.round_the_world(me.position) - me.position
		me.position += over
		me.goal = me.position
		camera.position += over
	scenery.step(viewed())
	send_wait -= dt
	if send_wait <= 0.0:
		send_wait = 0.06
		if hosting: _send_snapshot()
		elif not me.dead: moved.rpc_id(1, me.position, me.aim, me.moving, me.running)

func _send_snapshot() -> void:
	if multiplayer.get_peers().is_empty(): return
	sent += 1
	for to: Actor in players():
		if to.id == 1: continue
		var list := []      # all players, but only the animals close enough to matter to this one
		var whole := (sent + to.id) % 5 == 0
		var herd := PackedInt32Array()
		for a: Actor in actors.values():
			if a.kind != "player":
				if a.position.distance_to(to.goal) < (SEND if whole else 800.0):
					var flags := int(a.moving) << 3 | int(a.dead) << 4 | int(a.running) << 5
					var turn := posmod(roundi(a.aim / TAU * 256.0), 256)
					herd.append_array([a.id, roundi(a.position.x), roundi(a.position.y), turn << 24 | Species.index[a.kind] << 8 | flags, ceili(a.hp)])
				continue
			list.append([a.id, a.kind, a.position.round(), snappedf(a.aim, 0.01), a.moving, a.dead, a.hold, a.hp, a.title, a.body.fat if a.body else 0.0, a.body.muscle if a.body else 0.0, a.character_id])
		snapshot.rpc_id(to.id, clock, days, list, herd, whole)

func _host_step(dt: float) -> void:
	stat_wait -= dt
	var tick := stat_wait <= 0.0
	if tick: stat_wait = 0.5
	for a: Actor in players():
		a.busy = maxf(0.0, a.busy - dt)
		if a.dead:
			a.back -= dt
			if a.back <= 0.0: revive(a)
			continue
		var b := a.body
		b.hunger = mod.rules.set_to.hunger
		b.step(dt * Body.PACE, a.moving, a.running)
		if b.starving() or b.water <= 0.0: harm(a, dt * 1.0, false, {"kind": "thirst" if b.water <= 0.0 else "hunger"})
		elif b.energy > Body.HUNGRY and b.water > 30.0: a.hp = minf(100.0, a.hp + dt * (0.7 if b.protein > 0.0 else 0.25))
		if tick: tell_stats(a)
	for m: Module in mod.values():
		m.host_step(dt)
		if tick: m.host_tick()
	if tick:
		_send_traits()
		for t: int in island.changed.keys():
			var e: Array = island.changed[t]
			if e[0] > 0 or mod.nature.tends(t) or mod.nature.covered(island.things.get(t, {})): continue
			e[1] -= 0.5
			if e[1] <= 0.0: tell_all("left", [t, Items.THINGS[e[2]].left])
		for f: int in fires.keys():
			var left: float = fires[f].fuel - 0.5
			# An empty fire can be lit again for two minutes, then it is gone
			if fires[f].fuel <= 0.0:
				fires[f].set_meta("cold", fires[f].get_meta("cold", 0.0) + 0.5)
				if fires[f].get_meta("cold") > 120.0: tell_all("fire", [f, Vector2.ZERO, -1.0])
			else:
				fires[f].set_meta("cold", 0.0)
				tell_all("fire", [f, fires[f].position, maxf(0.0, left)])
	animals.step(dt)
	save_wait -= dt
	if save_wait <= 0.0:
		save_wait = SAVE_EVERY
		save()
		island.forget(players().map(func(a: Actor) -> Vector2: return a.position))

func paused() -> bool:
	return hosting and (hud.pause.visible or is_instance_valid(save_question)) and multiplayer.get_peers().is_empty()

func screen_point(p: Vector2, up := 0.0) -> Vector2:
	if wild and wild.visible: return wild.project(p, up)
	return get_canvas_transform() * (p - Vector2(0.0, up * Art.M * 0.64))

func pointer(height := 0.0) -> Vector2:
	if wild and wild.visible: return wild.pick(view.cursor(), height)
	return get_global_mouse_position()

## From the player to what the pointer is on. Seen from low down the ground behind an animal is far away, so the animal itself counts
func aim_at(height := 0.0) -> Vector2:
	if wild and wild.visible and view.depth() > 0.15:
		var under: Actor = mod.nature.creature(pointer())
		if under: return under.position - me.position
	return pointer(height) - me.position

func portrait() -> Texture2D:
	if not me or DisplayServer.get_name() == "headless": return null
	if not dressing:
		dressing = load("res://scripts/wild/portrait.gd").new()
		add_child(dressing)
		dressing.setup(self)
	return dressing.get_texture()

func down(code: Key) -> bool:
	return not hud.typing() and Input.is_physical_key_pressed(bindings.physical(code))

func move_axis() -> Vector2:
	if hud.typing(): return Vector2.ZERO
	var stick := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var keys := Vector2(float(down(KEY_D)) - float(down(KEY_A)), float(down(KEY_S)) - float(down(KEY_W)))
	return view.to_land((stick + keys).limit_length(1.0))      # forward is away from the camera

## The place in the middle of the view
func viewed() -> Vector2: return me.position + ahead

## Scouting from above, or the middle button is held over the world, and nothing else needs it
func looking_ahead() -> bool:
	return (Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or view.scouting and view.depth() <= 0.5) and not view.first and not me.dead and hud.open == "" and not hud.typing() and mod.build.placing == "" and mod.rivers.mode == ""

func _my_step(dt: float) -> void:
	view.step(dt)
	var way := move_axis() if not me.dead and can_move(me) else Vector2.ZERO
	if not mod.labour.step_in(way, dt): walk(way, down(KEY_SHIFT), dt)
	if not wild or not wild.visible: see_through(dt)

	var threat: Dictionary = mod.hunt.threat() if not me.dead and dark() > 0.1 else {}
	chase = lerpf(chase, dark() * threat.get("intensity", 0.0), 1.0 - exp(-dt * (3.5 if not threat.is_empty() else 1.4)))
	var goal := maxf(ZOOMS[0], minf(zoom, view.closest()) * (1.0 - 0.12 * chase))
	if zooming or absf(camera.zoom.x - goal) > .001:
		camera.zoom = camera.zoom.lerp(Vector2(goal, goal), 1.0 - exp(-9.0 * dt))
		zooming = absf(camera.zoom.x - goal) > 0.002
	var center := me.position + Vector2(0, -20)
	if wild and wild.visible: center = me.position + me.speed.limit_length(125) * 0.105
	var goal_ahead := Vector2.ZERO
	if looking_ahead():      # the view slides towards the pointer, to see further that way
		var half := get_viewport_rect().size * 0.5
		var to: Vector2 = view.to_land((view.cursor() - half) / half.y)
		var far := minf(1.0, to.length())      # halfway to the edge of the screen is a short look, the edge itself a long one
		goal_ahead = to.normalized() * SIGHT * far * far
	# no faster than the land there can be drawn
	ahead += ((goal_ahead - ahead) * (1.0 - exp(-dt * (5.0 if goal_ahead != Vector2.ZERO else 8.0)))).limit_length(dt * (1500.0 if goal_ahead != Vector2.ZERO else 3000.0))
	if ahead.length_squared() < 0.05: ahead = Vector2.ZERO
	center += ahead
	camera.position = center if center.distance_squared_to(camera.position) > 400.0 * 400.0 else camera.position.lerp(center, 1.0 - exp(-10.0 * dt))
	var r: Dictionary = {} if me.dead else mod.labour.focus(me)
	hint = r.get("say", "")
	hud.target = r

## Trees between you and the camera turn see-through, so you never lose yourself behind one
func see_through(dt: float) -> void:
	for id in island.near(me.position + Vector2(0, 150), 170.0):
		var t: Dictionary = island.things[id]
		if t.kind != "tree" or not spots.has(id) or not spots[id].art.visible: continue
		var tall := spots[id].art.texture.get_size() * spots[id].art.scale as Vector2      # giants hide more than saplings
		if t.pos.y > me.position.y + 4.0 and t.pos.y < me.position.y + tall.y * 0.92 and absf(t.pos.x - me.position.x) < tall.x * 0.42: faded[id] = 0.3
	for id: int in faded.keys():
		var art: Sprite2D = spots[id].art
		art.self_modulate.a = lerpf(art.self_modulate.a, 0.42 if faded[id] > 0.0 else 1.0, 1.0 - exp(-10.0 * dt))
		faded[id] -= dt
		if faded[id] < -0.6:
			art.self_modulate.a = 1.0
			faded.erase(id)

func walk(way: Vector2, run: bool, dt: float) -> void:
	mod.hands.walk(way, run, dt)

func move_by(delta: Vector2) -> void:
	me.position = mod.hands._slide(me, delta)
	me.goal = me.position

func swing_at(aim: Vector2) -> void:
	if not me.hand_action.is_empty() or hud.typing() or hud.open != "": return
	me.face(aim)
	mod.hunt.attack(aim)

func zoom_by(k: float) -> void: view.wheel(k)

func next_tool() -> void:
	var have := [""]
	for t: String in Items.ORDER.filter(func(k: String) -> bool: return Items.TOOLS.has(k)):
		if me.bag.get(t, 0) > 0: have.append(t)
	hold(have[(have.find(me.hold) + 1) % have.size()])

func hold(what: String) -> void:
	me.hold = what
	ask("hold", what)

func _unhandled_input(e: InputEvent) -> void:
	if not playing: return
	if e is InputEventMouseButton:
		if hud.typing(): return
		if e.button_index == MOUSE_BUTTON_RIGHT:      # held it turns the view, clicked it cancels
			if not view.button(e): return
			e = e.duplicate()
			e.pressed = true
		var aim := aim_at(0.55)
		for m: Module in mod.values():
			if m.mouse(e, aim): return
		if not e.pressed: return
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom_by(1.12)
			MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1.0 / 1.12)
			MOUSE_BUTTON_LEFT: if not me.dead: swing_at(aim)
	elif e is InputEventKey and e.pressed and not e.echo:
		var code := bindings.action(e.physical_keycode if e.physical_keycode else e.keycode)
		if hud.editing() and code != KEY_ESCAPE: return
		if hud.press(code): return
		if code == KEY_ESCAPE and hud.pause.visible:
			hud.toggle_pause()
			return
		if hud.editing(): return
		if hud.open != "" or code == KEY_NONE: return
		for m: Module in mod.values():
			if m.press(code): return
		match code:
			KEY_SPACE: if not me.dead: swing_at(me.ahead() * 30.0)
			KEY_Q: next_tool()
			KEY_P: view.next()
			KEY_EQUAL, KEY_KP_ADD: zoom_by(1.2)
			KEY_MINUS, KEY_KP_SUBTRACT: zoom_by(1.0 / 1.2)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9: hud.quick(code - KEY_1)
			KEY_ESCAPE: hud.toggle_pause()
