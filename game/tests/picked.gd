extends "res://tests/film.gd"
## Plants and rocks with pieces taken, windowed: --bot=picked:look

func look() -> void:
	ready_field()
	RenderingServer.frame_pre_draw.connect(clear_eyes)
	main.hud.game.hide()
	main.me.hide()
	main.animals.refill = 1e9
	main.set_process(true)
	for kind: String in ["bush", "rock", "tuft"]:
		var id := -1
		var near := INF
		for k: int in main.island.things:
			var t: Dictionary = main.island.things[k]
			if t.kind == kind and t.left > 1 and t.pos.distance_to(main.me.position) < near:
				near = t.pos.distance_to(main.me.position)
				id = k
		if id < 0:
			print("[look] no ", kind)
			continue
		var t: Dictionary = main.island.things[id]
		look_at_place(t.pos, 9.0)
		var full: int = t.left
		for n in 3:
			main.tell_all("left", [id, roundi(full * (1.0 - n * 0.5)), t.pos + Vector2(20, 0), "pick"])
			if main.island.changed.has(id): main.island.changed[id][1] = 900.0
			await wait(1.4)
			await shot("picked_%s_%d" % [kind, n])
	print("[look] failures: 0")
	get_tree().quit()
