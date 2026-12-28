extends Node
## Turns the sculptures of figures.gdshader, beasts.gdshader and person.gdshader into 3D models for the game.
## 1  godot --path game res://art/bake/model.tscn -- person_fit duskrunner ...   (no names: all of them)
## 2  blender -b --factory-startup -P game/art/blender/creatures.py -- FOLDER person_fit ...   paints them, adds hair, fur and feathers
## 3  godot --path game res://art/bake/model.tscn -- pack person_fit ...
## FOLDER is the raw folder in the game's user folder; tools, hats, hair and packs need only step 1.

const BUILDS := {"lean": [0.0, -0.55], "fit": [0.0, 0.0], "strong": [0.1, 0.95], "heavy": [1.15, 0.15]}
const BEASTS := ["", "thornwall", "longshade", "tidejaw", "palecrest", "gloomfang", "skyrake", "nestrobber", "mirehorn", "bellower", "rotback", "ashstrider", "old_king"]      # KIND in beasts.gdshader
const STIFF := {      # number in person.gdshader, and the bone it sits on: -1 in the hand, 1 chest, 2 head
	"held_axe": [1, -1], "held_spear": [2, -1], "held_torch": [3, -1], "held_knife": [4, -1], "held_club": [5, -1], "held_hammer": [6, -1], "held_pick": [7, -1], "held_bow": [8, -1], "held_shovel": [9, -1],
	"held_rod": [10, -1], "held_hoe": [11, -1], "held_pot": [12, -1], "pack_basket": [20, 1], "pack_leather": [21, 1], "pack_quiver": [22, 1], "hair_tail": [30, 2], "hair_long": [31, 2], "hair_knot": [32, 2], "hair_curls": [33, 2],
	"hair_braids": [34, 2], "beard_short": [36, 2], "beard_long": [37, 2], "hat_straw": [40, 2], "hat_fur": [41, 2], "hat_helmet": [42, 2], "hat_leather": [43, 2], "hat_band": [44, 2],
}
const TINTED := [3.0, 7.0, 8.0, 11.0, 16.0]      # what takes the colour of what it is made of
var view := SubViewport.new()
var rect := ColorRect.new()
var mat := ShaderMaterial.new()

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	rect.material = mat
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(rect)
	add_child(view)
	var names := Array(OS.get_cmdline_user_args())
	if names.is_empty():
		for b: String in BUILDS: names.append("person_" + b)
		names.append_array(["fernback", "duskrunner", "wear_coat", "wear_armour"] + BEASTS.slice(1) + STIFF.keys())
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
func volume(from: Vector3, step: float, n: Vector3i, only: float) -> PackedFloat32Array:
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
	mat.set_shader_parameter("only", 0.0)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var out := view.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	return out.get_data()

## Jacob's shaders make pictures; this makes them give distances and paint instead, of one material at a time
func export_of(file: String, kind := 0) -> Shader:
	var code: String = (load("res://art/bake/%s.gdshader" % file) as Shader).code
	code = code.substr(0, code.find("void fragment()"))
	if kind > 0: code = code.replace("#define KIND 1\n", "#define KIND %d\n" % kind)
	code = code.replace("vec2 pick(vec2 a, vec2 b) {", """uniform float only = 0.0;
uniform vec3 vol_from; uniform float vol_step; uniform ivec3 vol_n; uniform int vol_cols;
uniform sampler2D points : filter_nearest;
vec2 pick(vec2 a, vec2 b) { if (only > 0.0) { bool x = abs(a.y - only) < 0.01, y = abs(b.y - only) < 0.01; if (x != y) return x ? a : b; }""")
	code = code.replace("r.x = smin(r.x, egg(e,", "if (only < 1.5) r.x = smin(r.x, egg(e,")
	var upper := RegEx.create_from_string("-open \\* 0\\.\\d+")      # the upper jaw stays; a bone moves the lower one
	code = upper.sub(code, "0.0", true)
	var grain := RegEx.create_from_string("0\\.00\\d+ \\* noise\\(p \\* [3-6]\\d\\.0\\)")      # finer than the points of the model: Blender does that
	code = grain.sub(code, "0.0", true).replace("0.010 * smoothstep(0.55, 0.1, length(c))", "0.006 * smoothstep(0.55, 0.1, length(c))").replace("0.006 * smoothstep(0.5, 0.15, length(c))", "0.0").replace("0.005 * smoothstep(0.5, 0.15, length(c))", "0.0")
	code += """
void fragment() {
	if (layer > 3) {
		vec4 o = texelFetch(points, ivec2(FRAGCOORD.xy), 0); float gl; vec3 c = paint(o.a, o.xyz, vec3(0.0, 1.0, 0.0), gl);
		COLOR = layer == 4 ? vec4(pow(clamp(c, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2)), 1.0) : layer == 6 ? vec4(vec3(gl), 1.0) : vec4(0.5);
	} else {
		ivec2 px = ivec2(FRAGCOORD.xy);
		ivec3 c = ivec3(px.x % vol_n.x, px.y % vol_n.y, (px.y / vol_n.y) * vol_cols + px.x / vol_n.x);
		vec2 r = map(vol_from + vec3(c) * vol_step);
		float d = only > 0.0 && abs(r.y - only) > 0.01 || only == 0.0 && r.y > 98.0 ? 1.0 : r.x;
		float v = clamp(d + 0.5, 0.0, 0.99999) * 255.0; float a = floor(v), b = fract(v) * 255.0; float e = floor(b), g = fract(b) * 255.0;
		COLOR = vec4(a / 255.0, e / 255.0, floor(g) / 255.0, 1.0);
	}
}
"""
	var s := Shader.new()
	s.code = code
	return s

func make(name: String, rough_by: float) -> void:
	var beast := BEASTS.find(name)
	var gear: Array = STIFF.get(name, [])
	var worn := name.begins_with("wear_")
	var kind := name if beast > 0 or name in ["fernback", "duskrunner"] else "person"
	var rest := Pose.rest(kind)
	var b: Array = BUILDS.get(name.trim_prefix("person_"), [0.0, 0.0])
	var box: Array
	var parts: Array
	mat = ShaderMaterial.new()
	rect.material = mat
	if beast > 0:
		mat.shader = export_of("beasts", beast)
		for k: Array in [["j", rest.j], ["open", rest.open], ["show", 0.0], ["yaw", 0.0], ["lie", 0.0]]: mat.set_shader_parameter(k[0], k[1])
		var lo := Vector3.ONE * 99.0
		var hi := -lo
		for bone: Array in Pose.bones(name, rest):
			for v: Vector3 in [bone[0], bone[1]]:
				lo = lo.min(v)
				hi = hi.max(v)
		box = [Vector3(lo.x - 0.5, -0.06, lo.z - 0.45), hi + Vector3(0.5, 0.62, 0.72)]
		var fine: float = 0.017 if name in ["thornwall", "mirehorn", "longshade", "old_king"] else 0.010 if name == "skyrake" else 0.0145
		parts = [[1.0, fine], [2.0, 0.0165 if name in ["thornwall", "mirehorn"] else 0.012], [3.0, 0.0085], [4.0, 0.0055], [5.0, 0.006], [6.0, 0.011]]
	elif worn or not gear.is_empty():
		mat.shader = export_of("person")
		for k: Array in [["j", rest.j], ["tx", Vector3.RIGHT], ["ty", Vector3.UP], ["tz", Vector3.BACK], ["hx", Vector3.RIGHT], ["hy", Vector3.UP], ["hz", Vector3.BACK], ["sx", Vector3.RIGHT], ["sy", Vector3.UP], ["sz", Vector3.BACK],
			["fat", 0.08], ["muscle", 0.12], ["thing", 0 if worn else gear[0]], ["part", 1 if name == "wear_coat" else 2 if worn else 0], ["yaw", 0.0]]: mat.set_shader_parameter(k[0], k[1])
		if worn:
			var j: PackedVector3Array = rest.j
			j[11] = Vector3.BACK
			j[12] = Vector3.BACK
			mat.set_shader_parameter("j", j)
			box = [Vector3(-0.95, -0.02, -0.5), Vector3(0.95, 1.95, 0.6)]
			parts = [[7.0, 0.013]] if name == "wear_coat" else [[8.0, 0.011]]
		else:
			box = [Vector3(-0.35, -0.75, -0.42), Vector3(0.35, 1.2, 0.42)]
			for m: float in [3.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 15.5, 16.0, 17.0]: parts.append([m, 0.0085 if m in [3.0, 16.0] or gear[0] in [20, 21, 40, 41] else 0.0062])
	else:
		mat.shader = load("res://art/bake/figures.gdshader")
		for k: Array in [["kind", ["person", "fernback", "duskrunner"].find(kind)], ["j", rest.j], ["fat", b[0]], ["muscle", b[1]], ["tool", 0], ["yaw", 0.0], ["lie", 0.0]]: mat.set_shader_parameter(k[0], k[1])
		box = {"person": [Vector3(-0.95, -0.02, -0.5), Vector3(0.95, 1.95, 0.6)], "fernback": [Vector3(-0.65, -0.02, -1.85), Vector3(0.65, 1.55, 1.40)], "duskrunner": [Vector3(-0.50, -0.02, -1.70), Vector3(0.50, 1.65, 1.25)]}[kind]
		parts = {
			"person": [[1, 0.013], [2, 0.013], [3, 0.011], [4, 0.012], [5, 0.010], [6, 0.004], [7, 0.010], [8, 0.0055]],
			"fernback": [[20, 0.018], [21, 0.013], [22, 0.010], [6, 0.005]],
			"duskrunner": [[30, 0.0125], [31, 0.008], [32, 0.004], [33, 0.004], [34, 0.008]]}[kind]
	var thin: Array = [2.0, 3.0, 4.0, 6.0] if beast > 0 else [3.0, 8.0, 10.0, 12.0, 14.0, 17.0] if worn or not gear.is_empty() else [31, 32, 34]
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
		var iso := (0.0015 if rough_by < 2.0 else 0.006) if part[0] in thin else 0.0      # thin parts a touch thicker, so none get lost
		_surface(d, n, from, step, iso, verts, norms, index)
		for v in range(uv.size(), verts.size()):
			# how open it is: compares the room around it with what a flat surface would have
			var shut := 0.0
			for r: float in [0.04, 0.09, 0.16, 0.26]: shut += clampf(1.0 - _at(whole, cn, (verts[v] + norms[v] * r - box[0]) / COARSE) / r, 0.0, 1.0) * 0.25
			uv.append(Vector2(part[0], clampf(1.0 - shut * 1.25, 0.10, 1.0)))
			if gear.is_empty(): _weigh(kind, part[0], bones, verts[v], which, much)
			else:
				which.append_array([maxf(0.0, gear[1]), 0.0, 0.0, 0.0])
				much.append_array([1.0, 0.0, 0.0, 0.0])
	var c := await painted(verts, uv, 4)
	var relief := await painted(verts, uv, 5)
	var gloss := await painted(verts, uv, 6)
	var colours := PackedColorArray()
	for i in verts.size():
		colours.append(Color8(c[i * 3], c[i * 3 + 1], c[i * 3 + 2], gloss[i * 3]))
		if uv[i].x in [20.0, 30.0]: norms[i] = (norms[i] - (Vector3(relief[i * 3], relief[i * 3 + 1], relief[i * 3 + 2]) / 255.0 - Vector3.ONE * 0.5) * 0.55).normalized()
	if not gear.is_empty() or worn:
		var shift: Vector3 = rest.j[gear[1]] if not worn and gear[1] > 0 else Vector3.ZERO
		for i in verts.size():
			verts[i] += shift
			uv[i].x = 2.0 if uv[i].x in TINTED else 1.0
	if (gear.is_empty() and name != "wear_armour") and rough_by < 2.0:
		var f := FileAccess.open("user://raw/%s.in" % name, FileAccess.WRITE)
		f.store_32(verts.size())
		f.store_32(index.size())
		var g := PackedFloat32Array()
		for c4 in colours: g.append(c4.a)
		for data: Variant in [verts.to_byte_array(), norms.to_byte_array(), uv.to_byte_array(), g.to_byte_array(), which.to_byte_array(), much.to_byte_array(), index.to_byte_array(), colours.to_byte_array()]: f.store_buffer(data)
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
	mesh.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	ResourceSaver.save(mesh, "res://art/models/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	print(name, "  points ", verts.size(), "  triangles ", index.size() / 3)

func _at(d: PackedFloat32Array, n: Vector3i, p: Vector3) -> float:
	var c := Vector3i(p.round()).clamp(Vector3i.ZERO, n - Vector3i.ONE)
	return d[(c.z * n.y + c.y) * n.x + c.x]

func _weigh(kind: String, part: float, bones: Array, p: Vector3, which: PackedFloat32Array, much: PackedFloat32Array) -> void:
	var head: int = {"person": 2, "fernback": 2, "duskrunner": 3}.get(kind, -1)
	var ours := Gait.knows(kind)
	if not ours and part in [3.0, 6.0, 32.0, 33.0]:
		which.append_array([float(head), 0.0, 0.0, 0.0])
		much.append_array([1.0, 0.0, 0.0, 0.0])
		return
	var legs := bones.size()
	if Gait.FOUR.has(kind): legs -= 12
	elif Gait.TWO.has(kind): legs -= 8
	var list := []
	for i in bones.size():
		if ours and i >= legs:
			if Gait.FOUR.has(kind) and part != 1.0 and p.y > 0.2: continue      # plates, horns and moss never move with the legs
			if Gait.TWO.has(kind) and kind != "old_king" and (absf(p.x) > 0.24 and p.y > 0.42 or part != 1.0 and p.y > bones[0][0].y - 0.1): continue      # nor do folded wings
		var a: Vector3 = bones[i][0]
		var d: Vector3 = bones[i][1] - a
		if bones[i].size() > 4: d = bones[i][3] * bones[i][4]
		if kind == "duskrunner" and i == 4: d = Basis(Vector3.RIGHT, 0.42) * Vector3(0, -0.01, 0.27)      # the jaw reaches forward from its hinge
		if kind == "duskrunner" and i == 3: d = Vector3(0, 0.0, 0.29)
		if kind == "person" and i in [9, 12]: d = Vector3(0, -0.02, 0.11)
		var k := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0) if d.length() > 0.001 else 0.0
		list.append([(p - a - d * k).length() - bones[i][2], i])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var mouth: bool = bones[list[0][1]].size() > 4
	var soft: float = (0.010 if mouth else 0.045) if ours else 0.012 if kind == "duskrunner" and list[0][1] in [3, 4] else {"person": 0.028, "fernback": 0.05, "duskrunner": 0.030}[kind]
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
