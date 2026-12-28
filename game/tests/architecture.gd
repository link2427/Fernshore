extends SceneTree
## godot --headless --path game --script res://tests/architecture.gd
## To inspect a contact sheet, run with a display and add -- --gallery <png>.
## Add --export-previews to refresh the transparent construction thumbnails.
## Use --only <kind> to update just one, or --styles to inspect all paints.

const Kit := preload("res://scripts/wild/architecture.gd")
const Plans := preload("res://scripts/making/buildings.gd")
const Size := 256
const Columns := 9
var failures := 0
var samples := {}

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error(context)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var kinds := Plans.KINDS.keys()
	kinds.append_array(["campfire","planted_torch","pile"])
	var start := Time.get_ticks_msec()
	var triangles := 0
	for kind: String in kinds:
		if not Kit.supports(kind):
			_check(false, "Missing model for "+kind)
			continue
		var n := Kit.model(kind,0,{})
		var boxes := _bounds(n)
		_check(boxes.size.x > .01 and boxes.size.y > .005 and boxes.size.z > .01, "Empty mesh for "+kind)
		if not Plans.KINDS.get(kind,{}).has("parts"):
			var shape: MeshInstance3D = n.get_child(0)
			triangles += shape.mesh.surface_get_array_index_len(0)/3
			var other := Kit.model(kind,0,{})
			_check(other.get_child(0).mesh == shape.mesh, "Unshared mesh for "+kind)
			other.free()
		if "--export-previews" not in args:
			_check(ResourceLoader.exists("res://art/icons/"+_key(kind)+".png"),"Missing preview "+kind)
		n.free()
		samples[kind] = {"servings":2,"reserve":2.,"wet":true}
		if kind in ["tanning_rack","drying_rack","smokehouse"]: samples[kind] = {"q":[1]}
		if kind in ["plot","planter"]: samples[kind] = {"crop": "grain" if kind=="plot" else "squash","grow":1.}
	for kind: String in ["door","gate","wicket","snare","pit_trap","deadfall","plot","planter","roof","tile_roof",
		"drying_rack","tanning_rack","smokehouse","cistern","rain_barrel","channel","salt_lick","hayrack","feeding_trough","water_trough"]:
		if not Kit.supports(kind): continue
		var changed := Kit.model(kind,0,{"open":true,"sprung":true,"wet":true,"crop":"beans","grow":.67,"roof_depth":2,"q":[1],"reserve":1.,"servings":1})
		var initial := Kit.model(kind,0,{})
		_check(changed.get_child(0).mesh != initial.get_child(0).mesh, "Unchanged variant for "+kind)
		changed.free()
		initial.free()
	for kind: String in Kit.Civil.EDGES:
		for t in 2:
			var n := Kit.model(kind,t,{})
			var b := _bounds(n)
			var span := b.size.x if t == 0 else b.size.z
			var expected := 2. if t == 0 else Kit.MeshKit.CELL
			_check(absf(span-expected) < .13, "Bad span %s turn %d (%.2f)" % [kind,t,span])
			n.free()
	_check(Kit.STYLES.size() == Kit.FINISHES.size(),"Finish names out of sync")
	for paint in Kit.STYLES.size():
		var home := Kit.model("hut",paint%4,{"style":paint})
		var shape: MeshInstance3D = home.get_child(0).get_child(0)
		_check((shape.material_override != null) == (paint != 0),"Missing finish %d" % paint)
		Kit.style(home,0)
		_check(shape.material_override == null,"Resetting paint")
		home.free()
	print("Structures checked %d, triangles %d, generated in %d ms, failures %d" % [samples.size(),triangles,Time.get_ticks_msec()-start,failures])
	if "--gallery" in args or "--export-previews" in args:
		await _gallery(args)
	quit(int(failures > 0))

func _key(kind: String) -> String:
	return kind if Plans.Catalog.EXTRA.has(kind) else "preview_"+kind

func _bounds(node: Node3D, parent := Transform3D.IDENTITY) -> AABB:
	var transform := parent * node.transform
	if node is MeshInstance3D: return transform*node.get_aabb()
	var bounds := AABB()
	for child: Node3D in node.get_children():
		var b := _bounds(child,transform)
		bounds = bounds.merge(b) if bounds.has_volume() else b
	return bounds

func _gallery(args: PackedStringArray) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(Size*2,Size*2)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cedafa")
	env.ambient_light_energy = .575
	camera.environment = env
	var light := DirectionalLight3D.new()
	light.light_energy = .94
	light.light_color = Color("ffefd0")
	light.rotation_degrees = Vector3(-52,-36,0)
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 30
	viewport.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.light_energy = .375
	rim.light_color = Color("ffe7be")
	rim.rotation_degrees = Vector3(-21,137,0)
	viewport.add_child(rim)
	var items := []
	if "--styles" in args:
		for paint in Kit.STYLES.size():
			for kind: String in ["hut","granary","chest","wall","door","bed","watchtower","well","workbench"]:
				items.append([kind,{"style":paint}])
	else:
		for kind: String in samples:
			items.append([kind,samples[kind]])
	var image := Image.create_empty(Columns*Size,ceili(items.size()/float(Columns))*Size,false,Image.FORMAT_RGBA8)
	image.fill(Color("233738"))
	var i := 0
	for sample: Array in items:
		var kind: String = sample[0]
		var node := Kit.model(kind,0,sample[1])
		viewport.add_child(node)
		var b := _bounds(node)
		var center := b.get_center()
		camera.position = center + Vector3(.48,.63,1.).normalized()*16.
		camera.look_at(center)
		var projected := camera.transform.affine_inverse()*b
		camera.size = maxf(projected.size.x,projected.size.y)*1.054
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var icon := viewport.get_texture().get_image()
		icon.resize(Size,Size,Image.INTERPOLATE_LANCZOS)
		icon.convert(Image.FORMAT_RGBA8)
		icon.fix_alpha_edges()
		image.blend_rect(icon,Rect2i(0,0,Size,Size),Vector2i((i%Columns)*Size,(i/Columns)*Size))
		if "--export-previews" in args and "--styles" not in args and ("--only" not in args or args[args.find("--only")+1]==kind):
			var key := _key(kind)
			_check(icon.save_png("res://art/icons/"+key+".png") == OK,"Could not write "+key)
		node.free()
		i += 1
	if "--gallery" in args:
		_check(image.save_png(args[args.find("--gallery")+1]) == OK,"Could not save gallery")
	viewport.free()
