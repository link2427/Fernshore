extends "res://tests/film.gd"
## One animal up close, to judge its body and skin: windowed, --bot=skin:close --kind=old_king --as=before

func close() -> void:
	var kind := "old_king"
	var tag := "now"
	var close_by := 2.4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kind="): kind = a.trim_prefix("--kind=")
		if a.begins_with("--near="): close_by = float(a.trim_prefix("--near="))
		if a.begins_with("--as="): tag = a.trim_prefix("--as=")
	ready_field()
	var spot := open_field()
	RenderingServer.frame_pre_draw.connect(clear_eyes)
	main.hud.game.hide()
	main.me.hide()
	main.animals.refill = 1e9
	main.me.dead = true
	main.me.back = 1e9
	look_at_place(spot, close_by)
	main.set_process(true)
	await wait(2.0)
	main.set_process(false)
	var n := 0
	var ways := [0.0, 0.7, 1.57, 2.5, -0.8, -1.57]
	if "--few" in OS.get_cmdline_user_args(): ways = [0.0, 0.7]
	for way: float in ways:
		var a := put(kind, spot, way)
		for i in 40:
			tick(a, Vector2.from_angle(way), Species.of(kind).walk * 1.3, 1.0 / 30.0)
			look_at_place(a.position, close_by)
			await get_tree().process_frame
		await shot("skin_%s_%s_%d" % [tag, kind, n])
		n += 1
		main.drop_actor(a.id)
	print("[skin] failures: 0")
	get_tree().quit()
