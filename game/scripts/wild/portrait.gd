extends SubViewport
## The studio and island use the animated mesh and materials owned by Figure.
## Mesh transforms may change on every frame, even when the equipment list is unchanged.
var main: Node2D
var model := Node3D.new()
var camera := Camera3D.new()

func setup(game: Node2D) -> void:
	main = game
	size = Vector2i(416, 560)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	msaa_3d = Viewport.MSAA_4X
	process_priority = 3
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.16
	camera.position = Vector3(0, 1.25, 5)
	camera.rotation.x = -0.065
	add_child(camera)
	for side: float in [-1.0, 1.0]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35, side * 42, 0)
		light.light_color = Color("fff0d5") if side < 0 else Color("d4eeff")
		light.light_energy = 1.58 if side < 0 else 0.63
		add_child(light)
	add_child(model)

func _process(_dt: float) -> void:
	if not main.me or not main.me.figure or main.hud.open == "": return
	copy(main.me.figure, model)
	var tall: bool = main.me.held_kind() in ["spear", "rod"]
	camera.size = 2.72 if tall else 2.16
	camera.position.y = 1.56 if tall else 1.25
	model.rotation.y = -.28

static func copy(figure: Figure, holder: Node3D) -> void:
	var count := figure.turn3.get_child_count()
	for i in maxi(holder.get_child_count(), count):
		var mesh: MeshInstance3D
		if i >= holder.get_child_count():
			mesh = MeshInstance3D.new()
			mesh.custom_aabb = AABB(Vector3(-4,-3,-4), Vector3(8,7,8))
			holder.add_child(mesh)
		else: mesh = holder.get_child(i)
		var original: MeshInstance3D = figure.turn3.get_child(i) if i < count else null
		mesh.visible = original != null and original.visible
		if not mesh.visible: continue
		if mesh.mesh != original.mesh: mesh.mesh = original.mesh
		if mesh.material_override != original.material_override: mesh.material_override = original.material_override
		mesh.transform = original.transform

static func display(a: Actor, holder: Node3D) -> void:
	var figure := a.figure
	figure.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	copy(figure, holder)
	for child: MeshInstance3D in holder.get_children():
		if not child.visible: continue
		var paint: ShaderMaterial = child.material_override
		paint.set_shader_parameter("outside", true)
		paint.set_shader_parameter("impact", a.flash)
	if not a.person(): return
	var state := hash(a.traits.get("wounds"))
	if figure.paint.get_meta("state", -1) == state: return
	figure.paint.set_meta("state", state)
	var fresh := Actor.parts_of(a.traits.get("wounds"))
	var marks := PackedFloat32Array()
	for part: String in ["head", "chest", "belly", "left_arm", "right_arm", "left_leg", "right_leg"]:
		marks.append(fresh.get(part, 0.0))
	figure.paint.set_shader_parameter("damage", marks)
