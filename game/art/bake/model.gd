extends Node
## Turns the sculptures of sculpt.gdshader into 3D models for the game.
## 1  godot --path game res://art/bake/model.tscn -- person_fit duskrunner ...   (no names: all of them)
## 2  blender -b --factory-startup -P game/art/blender/creatures.py -- FOLDER person_fit ...   paints them, adds hair, fur and feathers
## 3  godot --path game res://art/bake/model.tscn -- pack person_fit ...
## FOLDER is the raw folder in the game's user folder; tools need only step 1.

const BUILDS := {"lean": [0.0, -0.55], "fit": [0.0, 0.0], "strong": [0.1, 0.95], "heavy": [1.15, 0.15]}
const TOOLS := ["axe", "spear", "torch"]
var view := SubViewport.new()
var rect := ColorRect.new()
var mat := ShaderMaterial.new()

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	mat.shader = load("res://art/bake/sculpt.gdshader")
	rect.material = mat
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(rect)
	add_child(view)
	var names := Array(OS.get_cmdline_user_args())
	if names.is_empty():
		for b: String in BUILDS: names.append("person_" + b)
		for t: String in TOOLS: names.append("tool_" + t)
		names.append_array(["fernback", "duskrunner"])
	DirAccess.make_dir_recursive_absolute("user://raw")
	if names[0] == "pack":
		for n: String in names.slice(1): pack(n)
		get_tree().quit()
		return
	for n: String in names:
		await make(n, 1.0)
		await make(n, 2.4)      # a simple one, for the shadow
	print("done")
	get_tree().quit()

## Distances to the surface in a box, x fastest, then y, then z
func volume(from: Vector3, step: float, n: Vector3i, only: int) -> PackedFloat32Array:
	var cols := maxi(1, mini(n.z, int(4096.0 / n.x)))
	cols = mini(cols, ceili(sqrt(float(n.z) * n.y / n.x)))
	var size := Vector2i(cols * n.x, ceili(float(n.z) / cols) * n.y)
	view.size = size
	rect.size = size
	for k: Array in [["layer", 3], ["only", only], ["vol_from", from], ["vol_step", step], ["vol_n", n], ["vol_cols", cols]]: mat.set_shader_parameter(k[0], k[1])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var im := view.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var raw := im.get_data()
	var out := PackedFloat32Array()
	out.resize(n.x * n.y * n.z)
	var i := 0
	for z in n.z:
		var ox := (z % cols) * n.x
		var oy := (z / cols) * n.y
		for y in n.y:
			var q := ((oy + y) * size.x + ox) * 3
			for x in n.x:
				out[i] = (raw[q] + (raw[q + 1] + raw[q + 2] / 255.0) / 255.0) / 255.0 - 0.5
				i += 1
				q += 3
	return out

## What the paint formulas give at every point of the model
func painted(verts: PackedVector3Array, uv: PackedVector2Array, layer: int) -> PackedByteArray:
	var wide := 256
	var high := ceili(verts.size() / float(wide))
	var im := Image.create(wide, high, false, Image.FORMAT_RGBAF)
	for i in verts.size(): im.set_pixel(i % wide, i / wide, Color(verts[i].x, verts[i].y, verts[i].z, uv[i].x))
	view.size = Vector2i(wide, high)
	rect.size = view.size
	mat.set_shader_parameter("points", ImageTexture.create_from_image(im))
	mat.set_shader_parameter("layer", layer)
	mat.set_shader_parameter("only", 0)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var out := view.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	return out.get_data()

func make(name: String, rough_by: float) -> void:
	var kind := "person" if name.begins_with("person") or name.begins_with("tool") else name
	var rest := Pose.rest(kind)
	var tool := TOOLS.find(name.trim_prefix("tool_")) + 1 if name.begins_with("tool") else 0
	if tool > 0:      # held upright, with the hand at the origin
		rest.j[6] = Vector3.ZERO
		rest.j[11] = Vector3.UP
	var b: Array = BUILDS.get(name.trim_prefix("person_"), [0.0, 0.0])
	for k: Array in [["kind", ["person", "fernback", "duskrunner"].find(kind)], ["j", rest.j], ["fat", b[0]], ["muscle", b[1]], ["tool", tool], ["yaw", 0.0], ["lie", 0.0]]: mat.set_shader_parameter(k[0], k[1])
	var box: Array = {"person": [Vector3(-0.95, -0.02, -0.5), Vector3(0.95, 1.95, 0.6)], "fernback": [Vector3(-0.65, -0.02, -1.85), Vector3(0.65, 1.55, 1.40)], "duskrunner": [Vector3(-0.50, -0.02, -1.70), Vector3(0.50, 1.65, 1.25)]}[kind]
	if tool > 0: box = [Vector3(-0.3, -0.75, -0.3), Vector3(0.3, 1.2, 0.3)]
	var parts: Array = [[10, 0.008], [11, 0.007], [12, 0.006], [13, 0.007]] if tool > 0 else {
		"person": [[1, 0.013], [2, 0.013], [3, 0.011], [4, 0.012], [5, 0.010], [6, 0.004], [7, 0.010], [8, 0.0055]],
		"fernback": [[20, 0.018], [21, 0.013], [22, 0.010], [6, 0.005]],
		"duskrunner": [[30, 0.0125], [31, 0.008], [32, 0.004], [33, 0.004], [34, 0.008]]}[kind]
	const COARSE := 0.03
	var cn := Vector3i(((box[1] - box[0]) / COARSE).ceil()) + Vector3i.ONE
	var whole := await volume(box[0], COARSE, cn, 0)
	var bones := Pose.bones(kind, rest)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var which := PackedFloat32Array()
	var much := PackedFloat32Array()
	var index := PackedInt32Array()
	for part: Array in parts:
		var rough := await volume(box[0], COARSE, cn, part[0])
		var lo := Vector3i.ONE * 9999
		var hi := -Vector3i.ONE
		var i := 0
		for z in cn.z:
			for y in cn.y:
				for x in cn.x:
					if rough[i] < 0.032:
						lo = Vector3i(mini(lo.x, x), mini(lo.y, y), mini(lo.z, z))
						hi = Vector3i(maxi(hi.x, x), maxi(hi.y, y), maxi(hi.z, z))
					i += 1
		if hi.x < 0: continue
		var from: Vector3 = box[0] + Vector3(lo - Vector3i.ONE) * COARSE
		var to: Vector3 = box[0] + Vector3(hi + Vector3i.ONE) * COARSE
		var step: float = part[1] * rough_by
		var n := Vector3i(((to - from) / step).ceil()) + Vector3i.ONE
		var d := await volume(from, step, n, part[0])
		var iso := (0.0015 if rough_by < 2.0 else 0.006) if part[0] in [31, 32, 34, 10] else 0.0      # thin parts a touch thicker, so none get lost
		_surface(d, n, from, step, iso, verts, norms, index)
		for v in range(uv.size(), verts.size()):
			# how open it is: compares the room around it with what a flat surface would have
			var shut := 0.0
			for r: float in [0.04, 0.09, 0.16, 0.26]: shut += clampf(1.0 - _at(whole, cn, (verts[v] + norms[v] * r - box[0]) / COARSE) / r, 0.0, 1.0) * 0.25
			uv.append(Vector2(part[0], clampf(1.0 - shut * 1.25, 0.10, 1.0)))
			_weigh(kind, tool, part[0], bones, verts[v], which, much)
	var c := await painted(verts, uv, 4)
	var relief := await painted(verts, uv, 5)
	var gloss := await painted(verts, uv, 6)
	var colours := PackedColorArray()
	for i in verts.size():
		colours.append(Color8(c[i * 3], c[i * 3 + 1], c[i * 3 + 2], gloss[i * 3]))
		if uv[i].x in [20.0, 30.0]: norms[i] = (norms[i] - (Vector3(relief[i * 3], relief[i * 3 + 1], relief[i * 3 + 2]) / 255.0 - Vector3.ONE * 0.5) * 0.55).normalized()
	if tool == 0 and rough_by < 2.0:
		var f := FileAccess.open("user://raw/%s.in" % name, FileAccess.WRITE)
		f.store_32(verts.size())
		f.store_32(index.size())
		var g := PackedFloat32Array()
		for c4 in colours: g.append(c4.a)
		for data: Variant in [verts.to_byte_array(), norms.to_byte_array(), uv.to_byte_array(), g.to_byte_array(), which.to_byte_array(), much.to_byte_array(), index.to_byte_array()]: f.store_buffer(data)
		print(name, "  points ", verts.size())
		return
	_store(name + ("" if rough_by < 2.0 else "_simple"), verts, norms, uv, PackedVector2Array(), colours, which, much, index)

## Takes what Blender made of a sculpture
func pack(name: String) -> void:
	var f := FileAccess.open("user://raw/%s.out" % name, FileAccess.READ)
	var n := f.get_32()
	var many := f.get_32()
	var get := func(per: int) -> PackedFloat32Array: return f.get_buffer(n * per * 4).to_float32_array()
	var three := func(d: PackedFloat32Array) -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in n: out.append(Vector3(d[i * 3], d[i * 3 + 1], d[i * 3 + 2]))
		return out
	var two := func(d: PackedFloat32Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in n: out.append(Vector2(d[i * 2], d[i * 2 + 1]))
		return out
	var verts: PackedVector3Array = three.call(get.call(3))
	var norms: PackedVector3Array = three.call(get.call(3))
	var uv: PackedVector2Array = two.call(get.call(2))
	var uv2: PackedVector2Array = two.call(get.call(2))
	var c: PackedFloat32Array = get.call(4)
	var colours := PackedColorArray()
	for i in n: colours.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
	var which: PackedFloat32Array = get.call(4)
	var much: PackedFloat32Array = get.call(4)
	_store(name, verts, norms, uv, uv2, colours, which, much, f.get_buffer(many * 4).to_int32_array())

func _store(name: String, verts: PackedVector3Array, norms: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, colours: PackedColorArray, which: PackedFloat32Array, much: PackedFloat32Array, index: PackedInt32Array) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	if not uv2.is_empty(): a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = colours
	a[Mesh.ARRAY_CUSTOM0] = which
	a[Mesh.ARRAY_CUSTOM1] = much
	a[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	mesh.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	ResourceSaver.save(mesh, "res://art/models/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	print(name, "  points ", verts.size(), "  triangles ", index.size() / 3)

func _at(d: PackedFloat32Array, n: Vector3i, p: Vector3) -> float:
	var c := Vector3i(p.round()).clamp(Vector3i.ZERO, n - Vector3i.ONE)
	return d[(c.z * n.y + c.y) * n.x + c.x]

func _weigh(kind: String, tool: int, part: int, bones: Array, p: Vector3, which: PackedFloat32Array, much: PackedFloat32Array) -> void:
	var head: int = {"person": 2, "fernback": 2, "duskrunner": 3}[kind]
	if tool > 0 or part in [3, 6, 32, 33]:
		which.append_array([0.0 if tool > 0 else float(head), 0.0, 0.0, 0.0])
		much.append_array([1.0, 0.0, 0.0, 0.0])
		return
	var list := []
	for i in bones.size():
		var a: Vector3 = bones[i][0]
		var d: Vector3 = bones[i][1] - a
		if kind == "duskrunner" and i == 4: d = Basis(Vector3.RIGHT, 0.42) * Vector3(0, -0.01, 0.27)      # the jaw reaches forward from its hinge
		if kind == "duskrunner" and i == 3: d = Vector3(0, 0.0, 0.29)
		if kind == "person" and i in [9, 12]: d = Vector3(0, -0.02, 0.11)
		var k := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0) if d.length() > 0.001 else 0.0
		list.append([(p - a - d * k).length() - bones[i][2], i])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var soft: float = 0.012 if kind == "duskrunner" and list[0][1] in [3, 4] else {"person": 0.028, "fernback": 0.05, "duskrunner": 0.030}[kind]
	var sum := 0.0
	var w := []
	for i in 4:
		var v := exp(-(list[i][0] - list[0][0]) / soft)
		if v < 0.02: v = 0.0
		w.append(v)
		sum += v
	for i in 4:
		which.append(float(list[i][1]))
		much.append(w[i] / sum)

## Surface nets: one point in every cell the surface passes through, joined to its neighbours
func _surface(d: PackedFloat32Array, n: Vector3i, from: Vector3, step: float, iso: float, verts: PackedVector3Array, norms: PackedVector3Array, index: PackedInt32Array) -> void:
	var nx := n.x
	var nxy := n.x * n.y
	var ids := PackedInt32Array()
	ids.resize(d.size())
	ids.fill(-1)
	var corner: Array[int] = [0, 1, nx, nx + 1, nxy, nxy + 1, nxy + nx, nxy + nx + 1]
	const EDGES: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7]
	var v: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0]
	for z in n.z - 1:
		for y in n.y - 1:
			var i := z * nxy + y * nx
			for x in n.x - 1:
				var c := i + x
				if absf(d[c]) > step * 3.0 + iso: continue
				var signs := 0
				for k in 8:
					v[k] = d[c + corner[k]] - iso
					if v[k] < 0.0: signs += 1
				if signs == 0 or signs == 8: continue
				var sum := Vector3.ZERO
				var many := 0
				for e in range(0, 24, 2):
					var a := EDGES[e]
					var b := EDGES[e + 1]
					if (v[a] < 0.0) == (v[b] < 0.0): continue
					var t := v[a] / (v[a] - v[b])
					sum += Vector3(a & 1, (a >> 1) & 1, a >> 2).lerp(Vector3(b & 1, (b >> 1) & 1, b >> 2), t)
					many += 1
				ids[c] = verts.size()
				verts.append(from + (Vector3(x, y, z) + sum / many) * step)
				norms.append(Vector3(v[1] + v[3] + v[5] + v[7] - v[0] - v[2] - v[4] - v[6], v[2] + v[3] + v[6] + v[7] - v[0] - v[1] - v[4] - v[5], v[4] + v[5] + v[6] + v[7] - v[0] - v[1] - v[2] - v[3]).normalized())
	for z in range(1, n.z - 1):
		for y in range(1, n.y - 1):
			for x in range(1, n.x - 1):
				var c := z * nxy + y * nx + x
				if ids[c] < 0: continue
				var inside := d[c] - iso < 0.0
				for ax in 3:
					var o: int = [1, nx, nxy][ax]
					if (d[c + o] - iso < 0.0) == inside: continue
					var u: int = [nx, nxy, 1][ax]
					var w: int = [nxy, 1, nx][ax]
					var q := [ids[c], ids[c - u], ids[c - u - w], ids[c - w]]
					if q.min() < 0: continue
					# Godot draws the side whose corners run clockwise
					if inside: index.append_array([q[0], q[2], q[1], q[0], q[3], q[2]])
					else: index.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
