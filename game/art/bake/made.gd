extends Node
## Makes the pictures of items and buildings.
##   godot --path game res://art/bake/made.tscn -- icons            all (or: icons axe spear)
##   godot --path game res://art/bake/made.tscn -- buildings        all (or: buildings kiln)
##   godot --path game res://art/bake/made.tscn -- sheet            what there is, side by side, in user://icons.png and user://buildings.png

const PER_M := 60.0
var view := SubViewport.new()
var rect := ColorRect.new()
var mat := ShaderMaterial.new()

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	mat.shader = load("res://art/bake/made.gdshader")
	rect.material = mat
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(rect)
	add_child(view)
	var a := OS.get_cmdline_user_args()
	await call(a[0], a.slice(1))
	get_tree().quit()

func take(size: Vector2i, set_up: Dictionary) -> Image:
	view.size = size
	rect.size = size
	for k: String in set_up: mat.set_shader_parameter(k, set_up[k])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im := view.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im

func icons(only: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute("res://art/icons")
	var maker: RefCounted = load("res://art/bake/icons.gd").new()
	var list: Dictionary = maker.LIST
	for item: String in list:
		if not only.is_empty() and not item in only: continue
		var s := SculptKit.new()
		s.rng.seed = hash(item)
		var how: Array = list[item]
		maker.callv(how[0], [s] + how.slice(1))
		var elev: float = 0.62
		var r := s.bounds(elev)
		var wide := maxf(r.size.x, r.size.y) * 1.10
		s.set_on(mat)
		var mid := Vector2(0.5 - r.get_center().x / wide, 0.5 + r.get_center().y / wide)
		var im := await take(Vector2i(192, 192), {"layer": 0, "elev": elev, "cell": Vector2(wide, wide), "mid": mid, "grain": wide / 2.4, "ground": false})
		edge(im, 3).save_png("res://art/icons/%s.png" % item)
	print("icons ", list.size())

## Smaller, with a dark line around it so that it reads on any background
func edge(im: Image, by: int) -> Image:
	var s := im.get_size() / by
	im.fix_alpha_edges()
	im.resize(s.x, s.y, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(s.x, s.y, false, Image.FORMAT_RGBA8)
	for y in s.y:
		for x in s.x:
			var p := im.get_pixel(x, y)
			var most := 0.0
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < s.x and q.y < s.y: most = maxf(most, im.get_pixelv(q).a)
			var line := most * 0.75 * (1.0 - p.a)
			var a := p.a + line
			if a > 0.004: out.set_pixel(x, y, Color(p.r * p.a / a, p.g * p.a / a, p.b * p.a / a, minf(1.0, a)))
	return out

func buildings(only: PackedStringArray) -> void:
	var maker: RefCounted = load("res://art/bake/buildings.gd").new()
	var file := "res://art/build_sizes.json"
	var sizes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else {}
	for b: Array in maker.list():      # [file, function, ...arguments]
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return b[0].begins_with(o)): continue
		var s := SculptKit.new()
		s.rng.seed = hash(b[1])
		maker.callv(b[1], [s] + b.slice(2))
		s.set_on(mat)
		var r := s.bounds(0.87).grow(0.06)
		var tall := 0.0
		for i in s.a.size():
			if s.b[i].w >= 0.0: tall = maxf(tall, s.a[i].y + (s.b[i].y if int(s.a[i].w) in [1, 2] else 0.0))
		var info := []
		for l in 3:
			var q := r.grow(tall * 0.55 + 0.15) if l == 2 else r
			if l == 2: q = q.merge(Rect2(-q.end.x * 0.0, 0, 0.01, 0.01))
			var mid := Vector2(-q.position.x / q.size.x, q.end.y / q.size.y)
			var im := await take(Vector2i((q.size * PER_M * (1.0 if l != 2 else 0.4)).ceil()), {"layer": l, "elev": 0.87, "cell": q.size, "mid": mid, "grain": 1.0, "ground": true})
			if l == 0: im.fix_alpha_edges()
			im.save_png("res://art/build_%s%s.png" % [b[0], ["", "_n", "_shadow"][l]])
			if l != 1: info.append_array([snappedf(q.size.x, 0.001), snappedf(q.size.y, 0.001), snappedf(mid.x, 0.001), snappedf(mid.y, 0.001)])
		sizes[b[0]] = info
		print(b[0], " ", s.a.size())
	for k: String in Buildings.KINDS:      # small ones for the lists
		var look: Array = {"hut": [["wall_0", 0, 40], ["door_0", 0, 62], ["roof_one", 0, 0]], "longhouse": [["wall_0", 0, 62], ["door_0", 134, 62], ["roof_one", 0, 0], ["roof_one", 134, 0]], "roof": [["roof_one", 0, 0]]}.get(k, [[k + ("_0" if Buildings.KINDS[k].get("turns", 1) > 1 else ""), 0, 0]])
		var all := Image.create(400, 400, false, Image.FORMAT_RGBA8)
		for l: Array in look:
			var im := Image.load_from_file("res://art/build_%s.png" % l[0])
			im.convert(Image.FORMAT_RGBA8)
			all.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(l[1], l[2]) + Vector2i(20, 20))
		var used := all.get_used_rect()
		var side := maxi(used.size.x, used.size.y) + 8
		var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
		out.blit_rect(all, used, (Vector2i(side, side) - used.size) / 2)
		out.resize(192, 192, Image.INTERPOLATE_CUBIC)
		edge(out, 3).save_png("res://art/icons/%s.png" % k)
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(sizes, "", true))

func sheet(_a: PackedStringArray) -> void:
	for what: String in ["icons", "buildings"]:
		var names := []
		if what == "icons": names = load("res://art/bake/icons.gd").new().LIST.keys().map(func(k: String) -> String: return "icons/" + k)
		else: names = load("res://art/bake/buildings.gd").new().list().map(func(b: Array) -> String: return "build_" + b[0])
		var out := Image.create(1400, 1600, false, Image.FORMAT_RGBA8)
		out.fill(Color("26312f") if what == "icons" else Color(0.32, 0.38, 0.22))
		var x := 4
		var y := 4
		var tall := 0
		for n: String in names:
			if not FileAccess.file_exists("res://art/%s.png" % n): continue
			var im := Image.load_from_file("res://art/%s.png" % n)
			im.convert(Image.FORMAT_RGBA8)
			if what == "icons": im.resize(80, 80, Image.INTERPOLATE_CUBIC)
			if x + im.get_width() > 1396:
				x = 4
				y += tall + 6
				tall = 0
			out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
			x += im.get_width() + 6
			tall = maxi(tall, im.get_height())
		out.save_png("user://%s.png" % what)
	print(ProjectSettings.globalize_path("user://"))
