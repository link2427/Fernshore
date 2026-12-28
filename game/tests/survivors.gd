extends "res://tests/bot.gd"
# parts: wardrobe, host+join
## Run windowed for full-body and portrait sheets of all twelve hairstyles and all four builds.

const LOOK := {"skin": 8, "face": 4, "eyes": 5, "brow": 3, "nose": 1, "lips": 2, "detail": 2, "height": 2, "frame": 3,
	"hair": 9, "whiskers": 2, "tone": 1, "outfit": 1, "cloth": 10, "trim": 7, "trousers": 9, "paint": 3, "dye": 1, "earrings": 1, "pendant": 3}

func wardrobe() -> void:
	check("all appearance keys survive", Survivor.clean(LOOK) == LOOK)
	check("old beard style loads", Survivor.complete({"beard": true}).whiskers == 1)
	check("reject invalid choices", Survivor.clean({"frame": -4, "eyes": 999, "tone": "red", "skin": [], "hp": 808}) == {"frame": 0, "eyes": 0})
	main.hud.menu.hide()
	var layer := CanvasLayer.new()
	layer.layer = 101
	add_child(layer)
	var backdrop := UI.card(UI.spacer(), "Well")
	backdrop.size = Vector2(1280, 720)
	layer.add_child(backdrop)
	var people: Array[Actor] = []
	for i in 8:
		var a := Actor.new()
		a.local = true
		a.portrait = true
		a.position = Vector2((i % 4 + 0.5) * 320, (i / 4 + 0.5) * 360)
		a.goal = a.position
		a.scale = Vector2.ONE * 6.4
		a.body = Body.new()
		if i % 4 == 1: a.body.muscle = 19.0
		if i % 4 == 2: a.body.muscle = 39.0
		if i % 4 == 3: a.body.fat = 21.0
		layer.add_child(a)
		people.append(a)
	for row in 2:
		for i in people.size():
			var a := people[i]
			var l := {}
			for k: String in Survivor.OPTIONS: l[k] = (i + row * 7) % Survivor.OPTIONS[k].size()
			l.whiskers = i % 6 if row == 0 else 0
			l.paint = 0 if row == 0 else i % 6
			l.eyes = (i * 3 + row) % 6
			l.trousers = (i + 5) % 12
			l.trim = (i + 7) % 12
			a.traits = {"look": l, "beard": 4}
			a.aim = PI * 0.5 - i % 4 * 0.19
			a.view = a.aim
			a.close_up = false
		await wait(0.25)
		var shapes := {}
		for a in people:
			var hair: String = Survivor.OPTIONS.hair[a.traits.look.hair]
			check("rig and shadow for " + hair, a.figure != null and a.figure.body.mesh != null and a.figure.body.mesh == a.figure.body_shadow.mesh)
			shapes[a.figure.body.mesh] = true
		check("different builds produce different geometry", shapes.size() == people.size())
		if DisplayServer.get_name() != "headless": await shot("survivor_body_%d" % row)
		for a in people: a.close_up = true
		await wait(0.25)
		if DisplayServer.get_name() != "headless": await shot("survivor_face_%d" % row)
	var player := people[0]
	var mesh := player.figure.body.mesh
	var tint: Variant = player.figure.paint.get_shader_parameter("cloth")
	player.traits.look.cloth = 2
	await wait(0.15)
	check("a colour change keeps the rig", player.figure.body.mesh == mesh and player.figure.paint.get_shader_parameter("cloth") != tint)
	player.body.fat = 27.0
	await wait(0.15)
	check("the same look changes with nutrition", player.figure.body.mesh != mesh and player.traits.look.cloth == 2)
	get_tree().quit()

func host() -> void:
	main.host_game("Portrait", 1653)
	calm()
	main.ask("fx_look", LOOK)
	var saved: Variant = main.mod.fx.save_player(main.me)
	main.ask("fx_look", {"skin": 3})
	main.mod.fx.load_player(main.me, saved)
	check("all choices and beard length load", main.me.looks() == LOOK and main.me.traits.get("beard", 0) == 4)
	check("friend came", await until(func() -> bool: return main.players().size() == 2, 25.0))
	check("friend's appearance arrives", await until(func() -> bool: return main.players()[1].looks() == LOOK))
	await wait(2.0)
	get_tree().quit()

func join() -> void:
	await wait(3.0)
	main.join_game("Artist", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	main.ask("fx_look", LOOK)
	check("late join sees every choice", await until(func() -> bool: return main.actors.has(1) and main.actors[1].looks() == LOOK))
	# A reliable message can precede the snapshot that creates a new player.
	main._told("traits", [997, {"look": LOOK}])
	var early: Actor = main.add_player(997, "Early")
	check("appearance can arrive before a player", early.looks() == LOOK)
	main.drop_actor(997)
	await wait(2.0)
	get_tree().quit()
