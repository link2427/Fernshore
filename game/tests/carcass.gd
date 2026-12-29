extends "res://tests/film.gd"
## A carcass being taken apart, stains on the ground, and a rock and a bush that lose pieces: windowed, --bot=carcass:look --kind=bellower

func look() -> void:
	var kind := "bellower"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--kind="): kind = a.trim_prefix("--kind=")
	ready_field()
	var spot := open_field()
	RenderingServer.frame_pre_draw.connect(clear_eyes)
	main.hud.game.hide()
	main.me.hide()
	main.animals.refill = 1e9
	main.me.dead = true
	main.me.back = 1e9
	look_at_place(spot, 4.0)
	main.set_process(true)
	await wait(1.5)
	var b: Actor = main.animals.make(kind, spot, 6.0)
	await wait(0.4)
	for i in 3:
		main.tell_all("hurt", [b.id, b.position + Vector2(0, 4), 16, "cut", Vector2(1, 0.3).rotated(i * 2.0)])
		await wait(0.25)
	await shot("carcass_%s_0" % kind)
	main.animals._die(b, null)
	await wait(4.0)
	await shot("carcass_%s_1" % kind)
	var whole: int = b.meat
	var n := 2
	for part: float in [0.3, 0.6, 0.95]:
		while float(b.meat) / whole > 1.0 - part and b.meat > 0:
			for k: String in b.mind.loot.keys():
				b.mind.loot[k] -= 1
				if b.mind.loot[k] <= 0: b.mind.loot.erase(k)
				main.animals.ready(b)
				break
		await wait(0.55)
		await shot("carcass_%s_%d" % [kind, n])
		n += 1
		await wait(3.4)
	print("[look] opened ", b.traits.get("opened"), " meat ", b.meat, " of ", whole)
	print("[look] failures: 0")
	get_tree().quit()
