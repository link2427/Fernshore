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
		var original: Node3D = figure.turn3.get_child(i) if i < count else null
		var item: Node3D
		if i < holder.get_child_count():
			item = holder.get_child(i)
			if original and (item is Sprite3D) != (original is Sprite3D):
				# Returning actors can recreate their tool and palm in a different order.
				holder.remove_child(item)
				item.queue_free()
				item = null
		if not item:
			item = Sprite3D.new() if original is Sprite3D else MeshInstance3D.new()
			if item is MeshInstance3D: item.custom_aabb = AABB(Vector3(-4,-3,-4), Vector3(8,7,8))
			holder.add_child(item)
			if i != item.get_index(): holder.move_child(item, i)
		item.visible = original != null and original.visible
		if not item.visible: continue
		if item is Sprite3D:
			item.billboard = original.billboard
			item.pixel_size = original.pixel_size
			item.texture = original.texture
		elif original is MeshInstance3D:
			if item.mesh != original.mesh: item.mesh = original.mesh
			if item.material_override != original.material_override: item.material_override = original.material_override
		item.transform = original.transform

static func display(a: Actor, holder: Node3D) -> void:
	var figure := a.figure
	figure.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	copy(figure, holder)
	for child: Node3D in holder.get_children():
		if not child.visible or not child is MeshInstance3D or not child.material_override is ShaderMaterial: continue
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
