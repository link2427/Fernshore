extends "res://tests/bot.gd"
# parts: field
## Run windowed too to read the stamp texture back from the graphics driver.

func field() -> void:
	await wait(0.3)
	main.host_game("Walker", 4242)
	main.set_process(false)
	var field_: Module = main.mod.contact
	var at: Vector2 = main.me.position
	field_.step(0.1)
	main.me.position = at + Vector2(16, 0)
	field_.step(0.1)
	check("one step dents the ground", field_.marks.size() == 1)
	var sled: int = main.mod.objects.add("sledge", at - Vector2(45, 0), {"done": true})
	main.me.traits.pull = sled
	field_.step(0.1)
	main.mod.objects.move(sled, at - Vector2(34, 0))
	field_.step(0.1)
	check("the sledge leaves ruts", field_.marks.size() == 2 and field_.marks.back()[3])
	main.mod.tracks._leave("longshade", at + Vector2(0, 85), 0.0, 1, 0.0, 2, 1.0, -365, 1)
	var saved: Variant = field_.save_world()
	field_.marks.clear()
	main.mod.tracks.clear()
	field_.load_world(saved)
	check("marks survive save and load", field_.marks.size() == 2)
	check("older tracks survive visually without affecting AI", field_.traces.size() == 1 and main.mod.tracks.all.is_empty())
	if DisplayServer.get_name() != "headless":
		await _inspect(field_, at)
	main.days += 1
	field_.step(0.1)
	check("old impressions fade", field_.marks.is_empty() and field_.traces.is_empty())
	print("[field] failures: ", fails)
	get_tree().quit()

func _inspect(field_: Module, at: Vector2) -> void:
	var spot := at + Vector2(50, 30)
	var now: float = main.mod.tracks.now()
	field_.marks.append([spot, Vector2.RIGHT, now, false, 0.8])
	field_.bent.append([spot, 12.0, field_.time])
	field_.waves.append([at - Vector2(85, 0), 52.0, 0.9, field_.time - 0.3])
	var path := (at / Memory.STEP).floor() * Memory.STEP + Vector2(3.5, 4.5) * Memory.STEP
	main.mod.sky.memory.put(path, Memory.TROD, 0.9)
	main.mod.sky.memory.show_fresh(main.scenery)
	field_.print_wait = 0.0
	field_.step(0.1)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = field_.view.get_texture().get_image()
	var ratio: Vector2 = Vector2(image.get_size()) / field_.region.size
	var sample := image.get_pixelv(Vector2i((spot - field_.region.position) * ratio))
	check("leaves bend and wet soil compresses", sample.r > 0.4 and sample.g > 0.3 and sample.b > 0.2, sample)
	check("still water is neutral", absf(sample.a - 0.5) < 0.01, sample.a)
	var wear := image.get_pixelv(Vector2i((path - field_.region.position) * ratio))
	check("old paths keep grass down without leaving fresh prints", wear.r > 0.45 and wear.g < 0.01, wear)
	var hoof: Vector2 = at + Vector2(0, 85) + Vector2.RIGHT.orthogonal() * Species.of("longshade").wide * 0.42
	var beast := image.get_pixelv(Vector2i((hoof - field_.region.position) * ratio))
	check("a large animal leaves a deep print", beast.g > 0.72, beast)
	var stain := image.get_pixelv(Vector2i((at + Vector2(0, 85) - field_.region.position) * ratio))
	check("blood soaks into soil", stain.b > stain.g + 0.15, stain)
	var centre := Vector2i((at - Vector2(85, 0) - field_.region.position) * ratio)
	var low := 1.0
	var high := 0.0
	for i in range(0, 52):
		var level := image.get_pixel(centre.x + i, centre.y).a
		low = minf(low, level)
		high = maxf(high, level)
	check("a wake has both peaks and troughs", low < 0.45 and high > 0.55, [low, high])
