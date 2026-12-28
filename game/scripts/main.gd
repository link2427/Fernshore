extends Node2D
## Runs a game. One player hosts: their computer decides everything except where the friend walks.
## Messages: a player asks the host with ask(), the host answers with tell() or tell_all().

const VERSION := "0.6"
const DAY := Body.DAY             # seconds in a full day and night
const WALK := 46.0             # units a second; 26 are a metre
const RUN := 104.0
const GRIP := 210.0            # how quickly players start, stop and change direction
const USE_WAIT := 0.45
const SAVE_EVERY := 60.0
const ZOOM := 2.3             # how close the camera starts; the wheel changes it
const ZOOMS := [1.35, 4.2]
const SEND := 1700.0          # how far away a friend is told about animals

var port := 24555
var island: Island
var world_seed := 0
var hosting := false
var playing := false
var joining := false
var clock := 0.30              # 0 is midnight, 0.5 is noon
var days := 1
var me: Actor
var my_name := "Player"
var actors := {}               # players have their network number, animals a negative one
var spots := {}                # drawings of the things on the ground, by id
var fires := {}
var next_fire := 1
var number := 0                # which saved island this is
var save_wait := SAVE_EVERY
var left_behind := {}          # what a friend had when they left, by name
var scenery: Scenery
var entities := Node2D.new()
var faded := {}
var tint := CanvasModulate.new()
var camera := Camera2D.new()
var hud: Hud
var animals: Animals
var nature: Nature
var rain := 0.0
var ground_near := []          # a friend is sent the soil around them
var soil_wait := 0.0
var lens := ColorRect.new()    # makes the finished picture look like a photograph
var zoom := ZOOM
var zooming := false
var wet := ColorRect.new()     # the rain on the screen
var send_wait := 0.0
var stat_wait := 0.0
var use_wait := 0.0
var target := {}               # what E would do now, from choices()
var second := {}               # what F would do
var hover := {}                # what the mouse points at
var errand := {}               # something clicked on, which you walk up to by yourself
var errand_time := 0.0
var mark := Node2D.new()       # the ring around the target

func _ready() -> void:
	for a in OS.get_cmdline_user_args():      # the test players never touch your own islands
		if a.begins_with("--bot="):
			Saves.dir = "user://test_islands"
			port = 24577
		if a.begins_with("--port="):      # lets several tests run side by side
			port = a.trim_prefix("--port=").to_int()
			Saves.dir = "user://test_islands/%d" % port
	scenery = Scenery.new(self)
	add_child(scenery)
	camera.zoom = Vector2.ONE * ZOOM
	entities.y_sort_enabled = true
	add_child(entities)
	mark.z_index = -4
	mark.draw.connect(_draw_mark)
	add_child(mark)
	add_child(tint)
	add_child(camera)
	var sky := CanvasLayer.new()
	sky.layer = 0
	add_child(sky)
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.material = ShaderMaterial.new()
	lens.material.shader = load("res://art/lens.gdshader")
	lens.material.set_shader_parameter("noise", load("res://art/noise.png"))
	lens.hide()
	sky.add_child(lens)
	wet.set_anchors_preset(Control.PRESET_FULL_RECT)
	wet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wet.material = ShaderMaterial.new()
	wet.material.shader = load("res://art/rain.gdshader")
	wet.hide()
	sky.add_child(wet)
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(func() -> void: ask("hello", [my_name, VERSION]))
	multiplayer.connection_failed.connect(func() -> void: stop("Could not reach that address. Is your friend hosting?"))
	multiplayer.server_disconnected.connect(func() -> void: stop("The host closed the game."))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot="):
			var bot: Node = load("res://tests/bot.gd").new()
			bot.set("part", a.trim_prefix("--bot="))
			bot.set("main", self)
			add_child(bot)

# ------------------------------------------------------------ starting and stopping
## Hosts a new island, or carries on with a saved one when given its number.
func host_game(who: String, fixed_seed := 0, saved := 0) -> void:
	var old := Saves.read(saved) if saved > 0 else {}
	if saved > 0 and old.is_empty():
		hud.show_menu("That island could not be read.")
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, 1) != OK:
		hud.show_menu("Could not host. Is another copy already hosting on this computer?")
		return
	multiplayer.multiplayer_peer = peer
	hosting = true
	my_name = who
	clock = 0.30
	days = 1
	next_fire = 1
	number = saved if saved > 0 else Saves.free_number()
	save_wait = SAVE_EVERY
	build(old.seed if saved > 0 else fixed_seed if fixed_seed != 0 else randi_range(1, 999999999), old.get("world", 1) if saved > 0 else 2)
	me = add_player(1, who)
	me.local = true
	nature = Nature.new(self)
	animals = Animals.new(self)
	if saved > 0: unpack(old)
	else: animals.fill()
	begin()
	save()

# ------------------------------------------------------------ saving (host)
func pack_player(a: Actor) -> Dictionary:
	return {"bag": a.bag.duplicate(), "hp": a.hp, "body": a.body.pack(), "at": a.position, "dead": a.dead, "hold": a.hold, "camp": a.camp}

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
		if a != me: friends[a.title] = pack_player(a)
	var ok := Saves.write(number, {"seed": world_seed, "world": 2 if island is World else 1, "clock": clock, "days": days, "things": things, "fires": burning,
		"next_fire": next_fire, "animals": beasts, "nature": nature.pack(), "away": animals.away, "visited": animals.visited.keys(), "host": pack_player(me), "friends": friends, "at": int(Time.get_unix_time_from_system())})
	if not ok: hud.note("The island could not be saved. Is the disk full?")
	return ok

func unpack(d: Dictionary) -> void:
	clock = d.clock
	days = d.days
	next_fire = d.next_fire
	if d.has("nature"): nature.unpack(d.nature)
	for t: Array in d.things:
		if t.size() < 4 and not island.things.has(t[0]): continue
		if t.size() > 3: island.changed[t[0]] = [t[1], t[2], t[3]]
		island.set_left(t[0], t[1], t[2])
	for f: Array in d.fires:
		_set_fire(f[0], f[1], f[2])
		fires[f[0]].set_meta("cold", f[3])
	for b: Array in d.animals: animals.put_back(b)
	animals.away = d.get("away", [])
	for v: Vector2i in d.get("visited", []): animals.visited[v] = true
	if not d.has("visited"):      # an island from before version 0.6 keeps the animals it has
		for x in range(-2, 3):
			for y in range(-2, 3): animals.visited[animals.region(d.host.at) + Vector2i(x, y)] = true
	left_behind = d.friends.duplicate(true)
	unpack_player(me, d.host)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: save()

func join_game(who: String, address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		hud.show_menu("That address does not look right.")
		return
	multiplayer.multiplayer_peer = peer
	my_name = who
	joining = true
	get_tree().create_timer(10.0).timeout.connect(func() -> void:
		if joining and multiplayer.multiplayer_peer == peer: stop("No answer from that address. Is your friend hosting?"))

## `sort` is 1 for the small islands of the first versions and 2 for the big world
func build(s: int, sort: int) -> void:
	world_seed = s
	island = World.new(s) if sort == 2 else Island.new(s)

func begin() -> void:
	playing = true
	joining = false
	camera.position = me.position
	scenery.fill(me.position)
	camera.make_current()
	camera.reset_smoothing()
	lens.show()
	hud.show_game()

func stop(why := "") -> void:
	save()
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
	nature = null
	rain = 0.0
	wet.hide()
	lens.hide()
	ground_near = []
	me = null
	target = {}
	second = {}
	hover = {}
	errand = {}
	mark.queue_redraw()
	tint.color = Color.WHITE
	hud.show_menu(why)

func add_player(id: int, who: String) -> Actor:
	var a := add_actor(id, "player", island.start + Vector2(0 if id == 1 else 34, 0))
	a.title = who
	a.body = Body.new()
	return a

func add_actor(id: int, kind: String, at: Vector2) -> Actor:
	var a := Actor.new()
	a.id = id
	a.kind = kind
	if kind == "player" and id != 1: a.coat = Color(0.62, 0.60, 0.56)
	a.position = at
	a.goal = at
	a.hp = Actor.FULL[kind]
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
	left_behind[a.title] = pack_player(a)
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
func moved(at: Vector2, turn: float, moving: bool, running: bool) -> void:
	if not hosting: return
	var a: Actor = actors.get(multiplayer.get_remote_sender_id())
	if a == null or a.dead or not at.is_finite() or not is_finite(turn): return
	a.goal = at.limit_length(island.edge)
	a.turn = wrapf(turn, -PI, PI)
	a.moving = moving
	a.running = running and moving

@rpc("authority", "call_remote", "unreliable_ordered")
func snapshot(time: float, day: int, size: int, packed: PackedByteArray, how_wet: float) -> void:
	if not playing or size <= 0 or size > 500000: return
	var got: Variant = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if not got is Array: return
	var list: Array = got
	rain = how_wet
	clock = time
	days = day
	var seen := {}
	for e: Array in list:
		var id: int = e[0]
		seen[id] = true
		var a: Actor = actors.get(id)
		if a == null: a = add_player(id, e[8]) if e[1] == "player" else add_actor(id, e[1], e[2])
		if not a.local:
			a.goal = e[2]
			a.turn = e[3]
			a.moving = e[4]
		a.dead = e[5]
		a.hold = e[6]
		a.hp = e[7]
		if a.body and not a.local:
			a.body.fat = e[9]
			a.body.muscle = e[10]
		if e[1] != "player":
			a.doing = e[9]
			a.size = e[10] / 200.0
			a.needs = e[11]
	for id: int in actors.keys():
		if not seen.has(id) and actors[id] != me: drop_actor(id)

## The host handles what a player wants to do. Nothing in `data` is trusted.
func _asked(from: int, what: String, data: Variant) -> void:
	if what == "hello":
		if data is Array and data.size() == 2 and data[0] is String and data[1] is String: _welcome(from, data[0], data[1])
		return
	var a: Actor = actors.get(from)
	if a == null or a.dead: return
	match what:
		"use": _use(a, data)
		"hit": if data is Vector2: _hit(a, data)
		"make": if data is String and Items.RECIPES.has(data): _make(a, data)
		"eat": if data is String and Items.FOOD.has(data): _eat(a, data)
		"hold": if data is String and (data == "" or Items.TOOLS.has(data) and a.bag.get(data, 0) > 0): a.hold = data

func _welcome(id: int, who: String, version: String) -> void:
	if actors.has(id): return
	if version != VERSION:
		message.rpc_id(id, "bye", "The host has version %s and you have %s. Use the same game folder." % [VERSION, version])
		return
	who = who.strip_edges().left(16)
	if who == "" or who == my_name: who = "Friend"
	var a := add_player(id, who)
	if left_behind.has(who):
		unpack_player(a, left_behind[who])
		left_behind.erase(who)
	else:      # somebody new starts beside the host, who may be far from the first beach by now
		a.position = island.slide(me.position, Vector2(34, 0))
		a.goal = a.position
	var changed := []
	for t: int in island.changed: changed.append([t, island.changed[t][0]])
	var burning := []
	for f: int in fires: burning.append([f, fires[f].position, fires[f].fuel])
	tell(id, "welcome", [world_seed, clock, days, a.position, changed, burning, who, 2 if island is World else 1, island.sown])
	tell_stats(a)
	tell_all("note", who + " has joined.")

## Something the host says has happened.
func _told(what: String, data: Variant) -> void:
	match what:
		"welcome":
			build(data[0], data[7])
			clock = data[1]
			days = data[2]
			my_name = data[6]
			me = add_player(multiplayer.get_unique_id(), my_name)
			me.local = true
			me.position = data[3]
			for id: int in data[8]: island.sow(id, data[8][id][0], data[8][id][1], data[8][id][2])
			for c: Array in data[4]: _set_left(c[0], c[1])
			for f: Array in data[5]: _set_fire(f[0], f[1], f[2])
			begin()
		"bye": stop(data)
		"note": hud.note(data)
		"got": hud.got(data[0], data[1])
		"left": _set_left(data[0], data[1])
		"fire": _set_fire(data[0], data[1], data[2])
		"sow":
			island.sow(data[0], data[1], data[2], data[3])
			island.set_left(data[0], 1, data[4])
			if scenery.shown.has(island.chunk_of(data[2])): scenery.waiting.append(data[0])
		"unsow":
			island.unsow(data)
			if spots.has(data):
				spots[data].queue_free()
				spots.erase(data)
				faded.erase(data)
		"soil": ground_near = data
		"stats":
			if me == null: return
			if not hosting: me.body.unpack(data[0])
			me.bag = data[1]
			hud.refresh()
		"swing": if actors.has(data): actors[data].swing = 1.0
		"hurt":
			if actors.has(data[0]): actors[data[0]].flash = 1.0
			hud.pop(data[1], str(data[2]), Color(1.0, 0.45, 0.35))
		"put": if me: me.position = data

func _set_left(id: int, n: int) -> void:
	island.set_left(id, n)
	if spots.has(id): spots[id].change(n)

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
	tell(a.id, "stats", [a.body.pack(), a.bag])

# ------------------------------------------------------------ what players do (host)
## Everything a player can do from where they stand. Both computers work it out the same way: one to show it, one to do it.
func choices(a: Actor, more := 0.0) -> Array:
	var list := []
	for b: Actor in actors.values():
		if b.kind != "player" and b.dead and b.position.distance_to(a.position) < 58.0 + more: list.append(_choice("meat", b.id, b.position, "Take meat", 0))
	for f: int in fires:
		if fires[f].position.distance_to(a.position) < 52.0 + more: list.append_array(at_fire(a, f))
	for id in island.near(a.position, 46.0 + more):
		var t: Dictionary = island.things[id]
		if t.left > 0 and t.pos.distance_to(a.position) < 46.0 + more: list.append(at_thing(a, id))
	if island.can_drink(a.position): list.append(_choice("drink", 0, a.position, "Drink", 3))
	return list

func _choice(what: String, id: int, at: Vector2, say: String, rank: int, note := "") -> Dictionary:
	return {"do": what, "id": id, "pos": at, "say": say, "rank": rank, "note": note}

func at_thing(a: Actor, id: int) -> Dictionary:
	var t: Dictionary = island.things[id]
	var note := "%d left" % t.left
	if t.kind != "tree": return _choice("gather", id, t.pos, Items.THINGS[t.kind].say, 2, note)
	if a.hold == "axe": return _choice("gather", id, t.pos, "Chop wood", 2, note)
	return _choice("gather", id, t.pos, "Gather sticks", 2, note + (", hold your axe for wood" if a.bag.get("axe", 0) > 0 else ""))

func at_fire(a: Actor, f: int) -> Array:
	var list := []
	var fuel: float = fires[f].fuel
	if fuel > 0.0 and a.bag.get("raw_meat", 0) > 0: list.append(_choice("cook", f, fires[f].position, "Cook meat", 1, "%d raw" % a.bag.raw_meat))
	if fuel < Items.FIRE_MAX - 30.0 and (a.bag.get("stick", 0) > 0 or a.bag.get("wood", 0) > 0):
		list.append(_choice("fuel", f, fires[f].position, ("Add " if fuel > 0.0 else "Light it with ") + ("wood" if a.bag.get("wood", 0) > 0 else "a stick"), 1, "%d%% full" % roundi(fuel / Items.FIRE_MAX * 100.0)))
	return list

## The most useful thing within reach
func in_reach(a: Actor) -> Dictionary:
	var best := {}
	for c: Dictionary in choices(a):
		if best.is_empty() or c.rank < best.rank or c.rank == best.rank and c.pos.distance_to(a.position) < best.pos.distance_to(a.position): best = c
	return best

func give(a: Actor, item: String, n := 1) -> void:
	a.bag[item] = a.bag.get(item, 0) + n
	if a.bag[item] <= 0: a.bag.erase(item)

func gained(a: Actor, item: String, n := 1) -> void:
	give(a, item, n)
	tell(a.id, "got", [item, n])

func _use(a: Actor, which: Variant = null) -> void:
	if a.busy > 0.0: return
	var r := {}
	if which is Array and which.size() == 2:      # a little further than shown, because they may have walked on since
		for c: Dictionary in choices(a, 14.0):
			if str(c.do) == str(which[0]) and str(c.id) == str(which[1]): r = c
	else: r = in_reach(a)
	if r.is_empty(): return
	a.busy = USE_WAIT - 0.08
	if r.do == "gather": a.body.effort(1.0 if island.things[r.id].kind in ["tree", "rock"] else 0.3)
	tell_all("swing", a.id)
	match r.do:
		"meat":
			var b: Actor = actors[r.id]
			gained(a, "raw_meat")
			b.meat -= 1
			if b.meat <= 0: animals.gone(b)
		"cook":
			give(a, "raw_meat", -1)
			gained(a, "cooked_meat")
		"fuel":
			var what := "wood" if a.bag.get("wood", 0) > 0 else "stick"
			give(a, what, -1)
			var f: Thing = fires[r.id]
			tell_all("fire", [r.id, f.position, minf(Items.FIRE_MAX, f.fuel + Items.FUEL[what])])
		"gather":
			var t: Dictionary = island.things[r.id]
			gained(a, Items.THINGS[t.kind].gives)
			if t.kind == "tree" and a.hold == "axe": gained(a, "wood")
			tell_all("left", [r.id, t.left - 1])
			if island.changed.has(r.id): island.changed[r.id][1] = Items.THINGS[t.kind].back / Items.THINGS[t.kind].left
		"drink": a.body.water = minf(100.0, a.body.water + 18.0)
	tell_stats(a)

func _hit(a: Actor, aim: Vector2) -> void:
	if a.busy > 0.0 or not aim.is_finite(): return
	a.busy = 0.5
	a.body.effort(1.0)
	tell_all("swing", a.id)
	var tool: Array = Items.TOOLS[a.hold]
	var best: Actor = null
	var near: float = tool[1]
	for b: Actor in actors.values():
		if b.kind == "player" or b.dead: continue
		var d := b.position - a.position
		if d.length() < near and (d.length() < 24.0 or absf(aim.angle_to(d)) < 1.1):
			near = d.length()
			best = b
	if best: animals.hurt(best, tool[0] * a.body.strength(), a)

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
	for k: String in Items.RECIPES[what]: give(a, k, -Items.RECIPES[what][k])
	if Items.TOOLS.has(what):
		give(a, what)
		a.hold = what
	tell(a.id, "note", "You made a %s." % Items.NAMES.get(what, what).to_lower())
	tell_stats(a)

func _eat(a: Actor, what: String) -> void:
	if a.busy > 0.0 or a.bag.get(what, 0) <= 0: return
	var v: Array = Items.FOOD[what]
	if not a.body.can_eat(v[3]):
		tell(a.id, "note", "Your stomach is full. Give it time to digest.")
		return
	a.busy = 0.3
	give(a, what, -1)
	a.body.eat(v[0], v[1], v[2], v[3])
	if v[4] < 0.0:
		tell(a.id, "note", "Raw meat hurts your stomach. Cook it at a campfire.")
		harm(a, -v[4])
	else: a.hp = minf(100.0, a.hp + v[4])
	tell_stats(a)

func harm(a: Actor, n: float, show := true) -> void:
	if a.dead: return
	a.hp = maxf(0.0, a.hp - n)
	if show: tell_all("hurt", [a.id, a.position, roundi(n)])
	if a.hp > 0.0: return
	a.dead = true
	a.moving = false
	a.back = 6.0
	for k: String in a.bag.keys():
		if not Items.TOOLS.has(k): a.bag.erase(k)
	tell_stats(a)
	tell_all("note", a.title + " died.")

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
	tell(a.id, "put", at)
	tell_stats(a)

# ------------------------------------------------------------ every frame
## Which way and how far to something, such as "Buddy 340 m north"
func way_to(what: String, p: Vector2) -> String:
	var d := p - me.position
	var m := d.length() / Art.M
	if m < 25.0: return ""
	var side: String = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]
	return "%s  %s %s" % [what, "%d m" % (roundi(m / 10.0) * 10) if m < 1000.0 else "%.1f km" % (m / 1000.0), side]

func ways() -> String:
	var list := []
	for a: Actor in players():
		if a != me: list.append(way_to(a.title, a.position))
	var near: Thing = null
	for f: Thing in fires.values():
		if near == null or f.position.distance_to(me.position) < near.position.distance_to(me.position): near = f
	list.append(way_to("Campfire", near.position) if near else way_to("First beach", island.start))
	return "\n".join(list.filter(func(t: String) -> bool: return t != ""))

func dark() -> float:
	return smoothstep(0.02, -0.30, -cos(clock * TAU))      # 0 by day, 1 at night

func _process(dt: float) -> void:
	if not playing: return
	clock += dt / DAY
	if clock >= 1.0:
		clock -= 1.0
		days += 1
	var d := dark()
	Thing.night = d
	scenery.look.set_shader_parameter("night", d)
	tint.color = Color.WHITE.lerp(Color(1.0, 0.78, 0.60), 4.0 * d * (1.0 - d) * 0.8).lerp(Color(0.17, 0.21, 0.36), d)
	if hosting: _host_step(dt)
	_colour_plants()
	var l: ShaderMaterial = lens.material
	l.set_shader_parameter("middle", camera.get_screen_center_position())
	l.set_shader_parameter("across", get_viewport_rect().size / camera.zoom)
	l.set_shader_parameter("night", d)
	l.set_shader_parameter("rain", rain)
	l.set_shader_parameter("low_sun", clampf(1.0 - absf(-cos(clock * TAU) - 0.12) / 0.45, 0.0, 1.0))
	wet.visible = rain > 0.01
	if wet.visible:
		wet.material.set_shader_parameter("rain", rain)
		wet.material.set_shader_parameter("night", d)
	_my_step(dt)
	scenery.step(me.position)
	send_wait -= dt
	if send_wait <= 0.0:
		send_wait = 0.06
		if hosting: _send_snapshot()
		elif not me.dead: moved.rpc_id(1, me.position, me.turn, me.moving, me.running)

func _send_snapshot() -> void:
	if multiplayer.get_peers().is_empty(): return
	for to: Actor in players():
		if to.id == 1: continue
		var list := []      # all players, but only the animals close enough to matter to this one
		for a: Actor in actors.values():
			if a.kind != "player" and a.position.distance_to(to.goal) > SEND: continue
			list.append([a.id, a.kind, a.position.snappedf(0.1), a.turn, a.moving, a.dead, a.hold, a.hp, a.title, a.body.fat if a.body else a.doing, a.body.muscle if a.body else int(a.size * 200.0), needs_of(a)])
		var raw := var_to_bytes(list)      # squeezed, so that it fits in one parcel even with a crowd around
		snapshot.rpc_id(to.id, clock, days, raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD), rain)

func needs_of(a: Actor) -> PackedByteArray:
	if a.kind == "player" or not hosting: return a.needs
	return PackedByteArray([int(a.mind.food), int(a.mind.water), int(a.mind.rest), int(a.mind.wind)])

## Water, food and grass of the soil at a spot, on either computer
func soil_at(p: Vector2) -> Array:
	var c := island.cell_of(p)
	if hosting: return nature.cell(c)
	if ground_near.is_empty(): return [0.5, 0.5, 0.5]
	var o: Vector2i = c - ground_near[0]
	if o.x < 0 or o.y < 0 or o.x >= Nature.SIDE or o.y >= Nature.SIDE: return [0.5, 0.5, 0.5]
	var i := (o.y * Nature.SIDE + o.x) * 3
	return [ground_near[1][i] / 255.0, ground_near[1][i + 1] / 255.0, ground_near[1][i + 2] / 255.0]

var look_next := 0
## Plants short of water turn brown. A few are looked at in every frame.
func _colour_plants() -> void:
	var ids := spots.keys()
	for i in mini(6, ids.size()):
		look_next = (look_next + 1) % ids.size()
		var t: Thing = spots[ids[look_next]]
		var d := snappedf(1.0 - smoothstep(0.04, 0.17, soil_at(t.position)[0]), 0.1)
		if d != t.dry:
			t.dry = d
			t.tint()

## The living animal under the mouse
func creature(at: Vector2) -> Actor:
	var best: Actor = null
	var near := 42.0
	for a: Actor in actors.values():
		if a.kind == "player" or a.dead: continue
		var d := at.distance_to(a.position + Vector2(0, -14))
		if d < near:
			near = d
			best = a
	return best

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
		b.step(dt, a.moving, a.running)
		if b.starving() or b.water <= 0.0: harm(a, dt * 1.0, false)
		elif b.energy > Body.HUNGRY and b.water > 30.0: a.hp = minf(100.0, a.hp + dt * (0.7 if b.protein > 0.0 else 0.25))
		if tick: tell_stats(a)
	if tick:
		for f: int in fires.keys():
			var left: float = fires[f].fuel - 0.3 * (1.0 + rain)      # rain eats at it
			# An empty fire can be lit again for two minutes, then it is gone
			if fires[f].fuel <= 0.0:
				fires[f].set_meta("cold", fires[f].get_meta("cold", 0.0) + 0.5)
				if fires[f].get_meta("cold") > 120.0: tell_all("fire", [f, Vector2.ZERO, -1.0])
			else:
				fires[f].set_meta("cold", 0.0)
				tell_all("fire", [f, fires[f].position, maxf(0.0, left)])
	nature.step(dt)
	rain = nature.rain
	animals.step(dt)
	soil_wait -= dt
	if soil_wait <= 0.0:
		soil_wait = 2.0
		for a: Actor in players():
			if a != me: tell(a.id, "soil", nature.around(a.position))
	save_wait -= dt
	if save_wait <= 0.0:
		save_wait = SAVE_EVERY
		save()
		island.forget(players().map(func(a: Actor) -> Vector2: return a.position))

func _my_step(dt: float) -> void:
	var way := Vector2.ZERO
	use_wait -= dt
	if not me.dead and not hud.typing():
		way = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		way += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	aim()
	if me.dead or hud.typing() or way.length() > 0.1: errand = {}
	elif Input.is_physical_key_pressed(KEY_E): use(target)
	elif Input.is_physical_key_pressed(KEY_F): use(second)
	elif not errand.is_empty(): way = _errand(dt)
	walk(way, Input.is_physical_key_pressed(KEY_SHIFT), dt)
	see_through(dt)
	if zooming:
		camera.zoom = camera.zoom.lerp(Vector2(zoom, zoom), 1.0 - exp(-9.0 * dt))
		zooming = absf(camera.zoom.x - zoom) > 0.002
	camera.position = camera.position.lerp(me.position + Vector2(0, -20), 1.0 - exp(-6.0 * dt))

func same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.do == b.do and a.id == b.id

func use(c: Dictionary) -> void:
	if use_wait > 0.0 or c.is_empty(): return
	use_wait = USE_WAIT
	if c.do != "drink": me.face(c.pos - me.position)
	ask("use", [c.do, c.id])

## Chooses what E and F do: what the mouse points at, or else what is close and in front of you
func aim() -> void:
	var was := target
	hover = {} if me.dead or hud.busy() else pointed(get_global_mouse_position())
	target = {}
	second = {}
	var list := [] if me.dead else choices(me)
	var best := INF
	for c: Dictionary in list:
		var d: Vector2 = c.pos - me.position
		var score: float = 60.0 if c.do == "drink" else d.length() - 16.0 * d.normalized().dot(me.ahead()) - float({"meat": 60.0, "cook": 60.0, "fuel": 8.0}.get(c.do, 0.0))
		if same(c, was): score -= 12.0      # does not jump back and forth
		if not hover.is_empty() and c.id == hover.id and c.do != "drink": score -= 500.0
		if score < best:
			best = score
			target = c
	for c: Dictionary in list:
		if same(c, target): continue
		if c.id == target.id and c.do != "drink": second = c
		elif c.do == "drink" and second.is_empty(): second = c
	mark.queue_redraw()

## The thing under the mouse, near or far
func pointed(at: Vector2) -> Dictionary:
	if at.distance_to(me.position) > 420.0: return {}
	var best := {}
	var near := 30.0
	for id in island.near(at + Vector2(0, 12), 40.0):
		var t: Dictionary = island.things[id]
		var d: float = at.distance_to(t.pos + Vector2(0, -12))
		if t.left > 0 and d < near:
			near = d
			best = at_thing(me, id)
	for f: int in fires:
		var d: float = at.distance_to(fires[f].position + Vector2(0, -8))
		if d < near:
			var can := at_fire(me, f)
			near = d
			best = can[0] if not can.is_empty() else {}
	for b: Actor in actors.values():
		var d := at.distance_to(b.position + Vector2(0, -8))
		if b.kind != "player" and b.dead and d < near + 8.0:
			near = d
			best = _choice("meat", b.id, b.position, "Take meat", 0)
	return best

## Walks up to what was clicked and uses it; keeps going while the button is held
func _errand(dt: float) -> Vector2:
	errand_time += dt
	for c: Dictionary in choices(me):
		if not same(c, errand): continue
		if use_wait <= 0.0:
			use(c)
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): errand = {}
		return Vector2.ZERO
	var gone: bool = errand.do == "gather" and (not island.things.has(errand.id) or island.things[errand.id].left <= 0)
	if gone or errand_time > 9.0 or errand_time > 0.8 and me.speed.length() < 6.0:
		errand = {}
		return Vector2.ZERO
	return (errand.pos - me.position).normalized()

func _draw_mark() -> void:
	if me == null or not playing or me.dead: return
	var c := errand if not errand.is_empty() else hover if not hover.is_empty() else target
	if c.is_empty() or c.do == "drink": return
	var near := same(c, target)
	var wide: float = {"meat": 34.0, "cook": 24.0, "fuel": 24.0}.get(c.do, 20.0) + sin(Time.get_ticks_msec() * 0.005) * 1.2
	mark.draw_set_transform(c.pos, 0.0, Vector2(1.0, 0.76))
	mark.draw_arc(Vector2.ZERO, wide, 0, TAU, 48, Color(0, 0, 0, 0.35), 4.0, true)
	mark.draw_arc(Vector2.ZERO, wide, 0, TAU, 48, Color(1.0, 0.86, 0.50, 0.95) if near else Color(1, 1, 1, 0.55), 2.0, true)

## Trees between you and the camera turn see-through, so you never lose yourself behind one
func see_through(dt: float) -> void:
	for id in island.near(me.position + Vector2(0, 62), 78.0):
		var t: Dictionary = island.things[id]
		if t.kind == "tree" and t.left > 0 and spots.has(id) and t.pos.y > me.position.y + 4.0 and absf(t.pos.x - me.position.x) < 46.0: faded[id] = 0.3
	for id: int in faded.keys():
		var art: Sprite2D = spots[id].art
		art.self_modulate.a = lerpf(art.self_modulate.a, 0.42 if faded[id] > 0.0 else 1.0, 1.0 - exp(-10.0 * dt))
		faded[id] -= dt
		if faded[id] < -0.6:
			art.self_modulate.a = 1.0
			faded.erase(id)

func walk(way: Vector2, run: bool, dt: float) -> void:
	me.moving = way.length() > 0.1 and not me.dead
	me.running = me.moving and run and not me.winded and me.body.water > 5.0
	var most := me.body.stamina()
	me.wind = clampf(me.wind + (-7.0 if me.running else 7.0 if me.moving else 14.0) * dt, 0.0, most)
	if me.wind <= 0.0: me.winded = true      # out of breath: walk until some is back
	elif me.wind > most * 0.25: me.winded = false
	var fast := (RUN if me.running else WALK) * me.body.speed()
	if island.ground(me.position) in [Island.SHALLOW, Island.RIVER]: fast *= 0.6
	dt = minf(dt, 0.05)
	var step := me.push(way.limit_length(1.0) * fast if me.moving else Vector2.ZERO, GRIP, dt) * dt
	if me.dead: me.speed = Vector2.ZERO
	if me.moving: me.face(way)
	if me.speed.length() < 0.5: return
	var before := me.position
	me.position = island.slide(before, step)
	me.goal = me.position
	if me.position.distance_to(before) < step.length() * 0.3: me.speed *= 0.5      # walked into something

func swing_at(aim: Vector2) -> void:
	me.face(aim)
	ask("hit", aim)

func next_tool(by := 1) -> void:
	var have := [""]
	for t: String in ["axe", "spear", "torch"]:
		if me.bag.get(t, 0) > 0: have.append(t)
	hold(have[posmod(have.find(me.hold) + by, have.size())])

func hold(what: String) -> void:
	me.hold = what
	ask("hold", what)

func zoom_by(k: float) -> void:
	zoom = clampf(zoom * k, ZOOMS[0], ZOOMS[1])
	zooming = true

## Eats a food, or takes a tool in hand or puts it away
func use_item(k: String) -> void:
	if me.dead: return
	if me.bag.get(k, 0) <= 0: hud.note("You have no %s." % Items.NAMES[k].to_lower())
	elif Items.FOOD.has(k): ask("eat", k)
	elif Items.TOOLS.has(k): hold("" if me.hold == k else k)

## A click hits when there is something to fight, and otherwise uses what the mouse points at
func clicked(at: Vector2) -> void:
	if me.dead: return
	var fight := false
	for a: Actor in actors.values():
		if a.kind == "player" or a.dead: continue
		if a.position.distance_to(at + Vector2(0, 10)) < 40.0 or a.kind == "duskrunner" and a.position.distance_to(me.position) < 110.0: fight = true
	var c := {} if fight else pointed(at)
	errand = c
	errand_time = 0.0
	if c.is_empty(): swing_at(at - me.position)

func _unhandled_input(e: InputEvent) -> void:
	if not playing: return
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: clicked(get_canvas_transform().affine_inverse() * e.position)
			MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1.0 / 1.12)
			MOUSE_BUTTON_WHEEL_UP: zoom_by(1.12)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode >= KEY_1 and e.physical_keycode < KEY_1 + Hud.SLOTS.size():
			use_item(Hud.SLOTS[e.physical_keycode - KEY_1])
			return
		match e.physical_keycode:
			KEY_SPACE: if not me.dead: swing_at(me.ahead() * 30.0)
			KEY_Q: next_tool()
			KEY_EQUAL, KEY_KP_ADD: zoom_by(1.2)
			KEY_MINUS, KEY_KP_SUBTRACT: zoom_by(1.0 / 1.2)
			KEY_C, KEY_TAB: hud.toggle_craft()
			KEY_B: hud.toggle_body()
			KEY_ESCAPE: hud.toggle_pause()
