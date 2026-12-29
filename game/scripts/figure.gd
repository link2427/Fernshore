class_name Figure extends Node
## The live 3D body of a person or animal, with what it wears and holds. It is drawn afresh for every frame of the game, so it
## can face any way and be anywhere between two poses. One small hidden 3D view holds the body on the left and its shadow on
## the right; two sprites of the actor show them.

const ELEV := 0.87             # how steeply the camera looks down, as in the pictures of plants and rocks
const SHIFT := 0.12            # the shadow falls to the right: part of the width
const PUFF := {"person_heavy": 0.050, "person_strong": 0.020}
const AnimalMotion := preload("res://scripts/animal_motion.gd")

static var meshes := {}
static var rests := {}
static var still := PackedVector4Array()

var kind := "player"
var rig := "player"
var camera := Camera3D.new()
var bounds := AABB()
var proportions := Vector3.ONE
var view := SubViewport.new()
var turn3 := Node3D.new()      # turns and lies down with everything on it
var aside := Node3D.new()
var body := MeshInstance3D.new()
var body_shadow := MeshInstance3D.new()
var arrow: MeshInstance3D
var palm: Sprite3D
var paint := ShaderMaterial.new()
var dark := ShaderMaterial.new()
var on := {}                   # what is worn or held: name -> [thing, its shadow, its paint]
var soft := ShaderMaterial.new()
var art: Sprite2D
var shadow: Sprite2D
var size := 0
var in_world := false
var cell := 3.3
var unit := 1.0                # metres in the game for a metre of the sculpture
var foot := 0.7
var at := Transform3D()
var motion: AnimalMotion
var muzzle := Vector3.ZERO      # mouth in sculpture units before turning the whole body
var head_bone := 2
var snout := Vector4.ZERO

func setup(k: String, look: ShaderMaterial, art_sprite: Sprite2D, shadow_sprite: Sprite2D, playing := false) -> void:
	kind = k
	in_world = playing
	art = art_sprite
	shadow = shadow_sprite
	foot = 0.72
	if k != "player":
		motion = AnimalMotion.new()
		var info := Species.of(k)
		rig = info.rig
		var model := DinoMesh.model(k)
		bounds = model.bounds
		# Species on one rig can have very different bill and snout lengths.
		head_bone = 2 if Gait.FOUR.has(rig) and not Gait.FOUR[rig].has("neck") else 3
		var face: Vector3 = rest(rig)[head_bone][0]
		var tip := minf(face.z + 0.48, bounds.end.z) if rig == "mirehorn" else bounds.end.z
		snout = Vector4(0, face.y - 0.035, tip, 1.0)
		proportions = model.proportions
		body.mesh = model.shape
		body_shadow.mesh = model.shadow
		unit = info.length_m / (bounds.size.z * proportions.z)
		var radius := maxf(maxf(-bounds.position.z, bounds.end.z) * proportions.z, bounds.size.x * proportions.x * 0.5)
		cell = maxf(radius * 2.42, bounds.size.y * proportions.y * 2.0)
		foot = 0.59
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 0
	add_child(view)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = cell
	camera.near = 0.1
	camera.far = 40.0
	elevation(ELEV)
	view.add_child(camera)
	if still.is_empty(): for i in 20: still.append_array([Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)])
	if k == "player":
		paint.shader = preload("res://art/survivor.gdshader")
	else:
		paint.shader = preload("res://art/dinosaur.gdshader")
		DinoMesh.colour(paint, k)
	dark.shader = load("res://art/figure_shadow.gdshader")
	dark.set_shader_parameter("cell", cell)
	body.material_override = paint
	body_shadow.material_override = dark
	turn3.add_child(body)
	aside.add_child(body_shadow)
	view.add_child(turn3)
	view.add_child(aside)
	soft.shader = load("res://art/shadow.gdshader")
	for mat: ShaderMaterial in [look, paint, dark, soft]: mat.set_shader_parameter("in_world", in_world)
	for s: Sprite2D in [shadow, art]:
		s.texture = view.get_texture()
		s.region_enabled = true
		s.centered = false
	art.material = look
	shadow.material = soft
	shadow.z_index = -5
	shadow.light_mask = 0
	resolution(2.0)

func elevation(angle: float) -> void:
	camera.rotation.x = -angle
	camera.position = Vector3(cell * 0.5, 0, 0) + Vector3(0, cos(angle), -sin(angle)) * (foot - 0.5) * cell + Vector3(0, sin(angle), cos(angle)) * 16.0

static func mesh(name: String) -> Mesh:
	if not meshes.has(name): meshes[name] = load("res://art/models/%s.res" % name)
	return meshes[name]

static func rest(k: String) -> Array:
	if not rests.has(k): rests[k] = Pose.bones(k, Pose.rest(k))
	return rests[k]

## Draws with as many dots as the screen shows, so it is sharp at any window size
func resolution(dots_per_unit: float) -> void:
	var wide := cell * unit * Art.M
	# Each texture includes a separate shadow. Limit the combined footprint
	# of a herd of very large animals while keeping full detail in the guide.
	var want := clampi(ceili(wide * dots_per_unit * 1.1 / 16.0) * 16, 64, 832 if in_world else 1200)
	if want == size: return
	size = want
	view.msaa_3d = Viewport.MSAA_2X if in_world and size > 608 else Viewport.MSAA_4X
	view.size = Vector2i(size * 2, size)
	for i in 2:
		var p: Sprite2D = [art, shadow][i]
		p.region_rect = Rect2(size * i, 0, size, size)
		p.scale = Vector2.ONE * wide / size
		p.offset = Vector2(-size * (0.5 if i == 0 else 0.5 - SHIFT), -size * foot)

## Puts something on, or changes it. place: "coat", "armour", "pack", "hat", "held"
func wear(place: String, name: String, tint := Color.WHITE) -> void:
	if name == "":
		if on.has(place): for i in 2: on[place][i].visible = false
		return
	if name.begins_with("held_") and not meshes.has(name):
		meshes[name] = preload("res://scripts/hands_gear.gd").new().make(name.trim_prefix("held_"))
		meshes[name + "_simple"] = meshes[name]
	if not on.has(place):
		var p := ShaderMaterial.new()
		p.shader = load("res://art/figure3d.gdshader")
		p.set_shader_parameter("in_world", in_world)
		p.set_shader_parameter("mode", 2)
		var d := dark
		if name.begins_with("held_"):
			d = ShaderMaterial.new()
			d.shader = dark.shader
			d.set_shader_parameter("in_world", in_world)
			d.set_shader_parameter("cell", cell)
			for m: ShaderMaterial in [p, d]: m.set_shader_parameter("bones", still)
		on[place] = [MeshInstance3D.new(), MeshInstance3D.new(), p, Color(0, 0, 0, 0)]
		on[place][0].material_override = p
		on[place][1].material_override = d
		turn3.add_child(on[place][0])
		aside.add_child(on[place][1])
	var o: Array = on[place]
	for i in 2: o[i].visible = true
	if o[0].mesh != mesh(name):
		o[0].mesh = mesh(name)
		o[1].mesh = mesh(name + "_simple")
		if name == "wear_coat":
			o[2].set_shader_parameter("painted", true)
			o[2].set_shader_parameter("skin", load("res://art/models/wear_coat_skin.png"))
			o[2].set_shader_parameter("relief", load("res://art/models/wear_coat_relief.png"))
	if o[3] != tint:
		o[3] = tint
		o[2].set_shader_parameter("cloth", Vector3(tint.r, tint.g, tint.b))

func shows(place: String) -> bool: return on.has(place) and on[place][0].visible

## Small items share the body's depth buffer, so a berry passes behind the
## cheek as the hand reaches the mouth. Tools have their own meshes instead.
func in_palm(item: String, hand: Vector3, width: float) -> void:
	if width < 0.01:
		if palm: palm.hide()
		return
	if not palm:
		palm = Sprite3D.new()
		palm.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		turn3.add_child(palm)
	palm.texture = UI.icon(item)
	palm.pixel_size = width / palm.texture.get_width()
	palm.position = hand + Vector3(0, 0.026, 0.027)
	palm.show()

## How the whole figure lies, for pose()
func lies(heading: float, lean: float, fall: float) -> Transform3D:
	var turn := Basis(Vector3.UP, PI / 2.0 - heading)
	var roll := Basis(Vector3.BACK, 1.45 * fall + lean)
	var down: Array = [0.95, 0.16] if kind == "player" else Gait.side(rig)
	var mid: float = down[0] * fall
	var way := Transform3D(turn * roll, turn * (Vector3(0, down[1] * fall, 0) + roll * Vector3(0, -mid, 0) + Vector3(0, mid * (1.0 - fall), 0)))
	return way.scaled_local(proportions)

## heading: the way it faces on the ground. fall: 0 upright, 1 lying on its side
func pose(p: Dictionary, heading: float, lean: float, fall: float) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if rig == "longshade": Quadrupeds.adjust(kind, p)
	var m := Pose.moves(rest(rig), Pose.bones(rig, p))
	if kind == "player":
		muzzle = p.j[2] + Basis(p.head as Quaternion) * Vector3(0, -0.04, 0.12)
	else:
		# Follow the same head transform as the visible mesh, including grazing.
		var row := head_bone * 3
		muzzle = Vector3(m[row].dot(snout), m[row + 1].dot(snout), m[row + 2].dot(snout))
	paint.set_shader_parameter("bones", m)
	dark.set_shader_parameter("bones", m)
	for k: String in on:
		if not on[k][0].visible: continue
		if k.begins_with("mark_"):
			var part := k.trim_prefix("mark_")
			var grip := Transform3D(Basis(p.head as Quaternion), p.j[2])
			if Actor.LEFT_FROM.has(part):
				var end: int = Actor.LEFT_FROM[part][1]
				var axis: Vector3 = (p.j[end - 1] - p.j[end]).normalized()
				grip = Transform3D(Basis(Quaternion(Vector3.UP, axis)), p.j[end - 1].lerp(p.j[end], 0.48))
			elif part != "head": grip = Transform3D(Basis(p.chest as Quaternion), p.j[0].lerp(p.j[1], 0.95 if part == "chest" else 0.36))
			for i in 2: on[k][i].transform = grip
		elif k not in ["held", "left", "parcel", "upper", "lower", "arrow"]: on[k][2].set_shader_parameter("bones", m)
	at = lies(heading, lean, fall)
	turn3.transform = at
	aside.transform = at.translated(Vector3(cell * (1.0 - SHIFT), 0, 0))
	for slot: String in ["held", "left", "parcel"]:
		if not shows(slot): continue
		var side := 4 if (slot == "left") != bool(p.get("mirror", false)) else 6
		var d: Vector3 = p.get("off_tool", Vector3.UP) if slot == "left" else p.tool
		var grip := Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), p.j[side])
		if slot == "held" and p.has("grip"): grip.basis = p.grip
		if slot == "parcel":
			grip = Transform3D(Basis.IDENTITY, (p.j[4] + p.j[6]) * 0.5)
		elif slot == "left" and p.get("shield", false):
			grip.basis = Basis(Vector3.UP, (1.0 if side == 6 else -1.0) * (0.08 if p.get("guard", false) else 0.84))
		for i in 2: on[slot][i].transform = grip
		if slot != "held": continue
		var draw: float = p.get("bow_pull", 0.0) if shows("upper") else 0.0
		for i in 2: on.held[i].material_override.set_shader_parameter("bow_pull", draw)
		if not shows("upper") or not p.has("limb"): continue
		var rest_nock := grip * Vector3(0, 0.0, -0.21)
		var nock := rest_nock.lerp(p.j[10 - side], smoothstep(0.0, 0.22, p.draw))
		for k: String in ["upper", "lower"]:
			# Match the limb deformation in bow.gdshaderinc.
			var span: float = p.limb * (1.0 - 0.1 * draw * draw)
			var tip := grip * Vector3(0, span if k == "upper" else -span, -0.21 - 0.13 * draw)
			var segment := tip - nock
			var string := Basis(Quaternion(Vector3.UP, segment.normalized())).scaled_local(Vector3(1, segment.length(), 1))
			for i in 2: on[k][i].transform = Transform3D(string, nock)
		if shows("arrow"):
			arrow = on.arrow[0]
			var across := grip * Vector3(-0.031 if side == 6 else 0.031, 0.043, 0)
			var shaft := Basis(Quaternion(Vector3.UP, nock.direction_to(across)))
			for i in 2: on.arrow[i].transform = Transform3D(shaft, nock)

static func _grip(d: Vector3) -> Basis:
	var side := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	return Basis(side.cross(d).normalized(), d, side)
