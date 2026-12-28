extends TextureRect
## A single small isolated render target while the catalogue is open. Orbiting
## and changing material reuse the world renderer's cached meshes and shader.

const Kit := preload("res://scripts/wild/architecture.gd")
const RESOLUTION := Vector2i(592, 288)
var stage: SubViewport
var camera: Camera3D
var sample: Node3D
var bounds := AABB()
var selected := ""
var finish := -1
var yaw := 0.48
var pitch := 0.48
var dragging := false

func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_minimum_size.y = 140.0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Drag to rotate the model"
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	stage = SubViewport.new()
	stage.size = RESOLUTION
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_2X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("cedafa")
	camera.environment.ambient_light_energy = 0.57
	stage.add_child(camera)
	for key: bool in [true, false]:
		var light := DirectionalLight3D.new()
		light.light_energy = 1.0 if key else 0.38
		light.light_color = Color("ffefd0") if key else Color("ffe7be")
		light.rotation_degrees = Vector3(-52, -36, 0) if key else Vector3(-21, 137, 0)
		stage.add_child(light)
	texture = stage.get_texture()

func inspect(kind: String, paint: int) -> void:
	if kind == selected and paint == finish: return
	if stage == null:
		texture = UI.icon(kind)
		return
	if selected != kind:
		if sample:
			stage.remove_child(sample)
			sample.free()
		selected = kind
		sample = Kit.model(kind, 0, {"servings": 2, "reserve": 1.0, "wet": true})
		stage.add_child(sample)
		bounds = _bounds(sample)
		yaw = 0.48
		pitch = 0.48
	finish = paint
	Kit.style(sample, finish)
	_frame()

func _bounds(node: Node3D, parent := Transform3D.IDENTITY) -> AABB:
	var t := parent * node.transform
	if node is MeshInstance3D: return t * node.get_aabb()
	var box := AABB()
	for child: Node3D in node.get_children():
		var part := _bounds(child, t)
		box = box.merge(part) if box.has_volume() else part
	return box

func _frame() -> void:
	var center := bounds.get_center()
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.position = center + dir * 16.0
	camera.look_at(center)
	var span := camera.transform.affine_inverse() * bounds
	camera.size = maxf(span.size.x * RESOLUTION.y / RESOLUTION.x, span.size.y) * 1.05
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func _gui_input(e: InputEvent) -> void:
	if not sample: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		mouse_default_cursor_shape = Control.CURSOR_DRAG if dragging else Control.CURSOR_POINTING_HAND
		accept_event()
	elif e is InputEventMouseMotion and dragging:
		yaw -= e.relative.x * 0.013
		pitch = clampf(pitch + e.relative.y * 0.009, 0.04, 1.36)
		_frame()
		accept_event()
