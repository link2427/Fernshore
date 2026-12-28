extends "res://tests/bot.gd"
# parts: meadow
## Run windowed to check that two instances in one draw batch bend independently.

func meadow() -> void:
	await wait(0.2)
	main.host_game("Forager", 42937)
	var island: World3 = main.island
	var chunk := island.chunk_of(island.start)
	var r := island.work(chunk)
	var base := _count(r.decor)
	var first := Scenery.Undergrowth.new().grow(chunk, r, island)
	var second := Scenery.Undergrowth.new().grow(chunk, r, island)
	check("the same plants grow after revisiting", first == second)
	check("colonies add plants to the original scatter", _count(first) > base, [base, _count(first)])
	var seen := {}
	var valid := true
	for batch: Array in first:
		valid = valid and not seen.has(batch[0]) and Art.has(batch[0]) and batch[1].size() % 12 == 0
		seen[batch[0]] = true
	check("one valid batch per picture", valid)
	await until(func() -> bool: return main.scenery.shown.has(chunk) and main.scenery.loading.is_empty())
	var drawn := 0
	if main.scenery.shown.has(chunk):
		for child: Node in main.scenery.shown[chunk].get_children():
			if child is MultiMeshInstance2D: drawn += child.multimesh.instance_count
	check("worker uploads the same number of plants", drawn == _count(first), drawn)
	if DisplayServer.get_name() != "headless":
		await _bend(false)
		await _bend(true)
	get_tree().quit()

func _count(batches: Array) -> int:
	var n := 0
	for batch: Array in batches: n += batch[1].size() / 12
	return n

func _bend(stand: bool) -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(256, 128)
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	var field := Image.create(256, 128, false, Image.FORMAT_RGBA8)
	field.fill(Color.BLACK)
	field.fill_rect(Rect2i(0, 0, 128, 128), Color.RED)
	var texture := ImageTexture.create_from_image(field)
	var source := Understory.dressed(0) if stand else Thing.dressed("blades", 0)
	var mat: ShaderMaterial = source.duplicate()
	mat.set_shader_parameter("fs_region", Vector4(0, 0, 256, 128))
	mat.set_shader_parameter("fs_contact", texture)
	var plants := MultiMesh.new()
	plants.transform_format = MultiMesh.TRANSFORM_2D
	plants.use_custom_data = stand
	plants.mesh = Understory.stand() if stand else main.scenery.quad("blades0")
	plants.instance_count = 2
	for i in 2:
		var size := Vector2.ONE if stand else Vector2(4, 4)
		plants.set_instance_transform_2d(i, Transform2D(0, size, 0, Vector2(64 + 128 * i, 68)))
		if stand:
			plants.set_instance_custom_data(i, Color(Understory.HORSETAIL + 0.025, Understory.QUILLWORT, 84.0, 1.0))
	var bed := MultiMeshInstance2D.new()
	bed.multimesh = plants
	bed.material = mat
	if stand:
		var cover := CanvasTexture.new()
		cover.diffuse_texture = load("res://art/understory.png")
		cover.normal_texture = load("res://art/understory_n.png")
		cover.specular_texture = main.scenery.blank
		bed.texture = cover
		bed.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		bed.texture = Art.picture("blades0")
	stage.add_child(bed)
	for foot in 2:
		for i in 3: await RenderingServer.frame_post_draw
		var image := stage.get_texture().get_image()
		var cover := [0, 0]
		for x in 256:
			for y in 128:
				if image.get_pixel(x, y).a > 0.05: cover[x / 128] += 1
		var kind := "understory" if stand else "grass"
		check("only the stepped-on %s bends" % kind, cover[foot] > 0 and cover[foot] * 2 < cover[1 - foot], cover)
		field.flip_x()
		texture.update(field)
	stage.queue_free()
