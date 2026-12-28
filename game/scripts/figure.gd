class_name Figure extends Node2D
## The live 3D body of a person or animal. It is drawn afresh for every frame of the game, so it can face any way and
## be anywhere between two poses. One small hidden 3D view holds the body on the left and its shadow on the right.

const ELEV := 0.87             # how steeply the camera looks down, as in the pictures of plants and rocks
const CELL := {"player": [3.3, 0.76], "fernback": [4.7, 0.60], "duskrunner": [4.4, 0.62]}      # metres across, and how far down the feet are
const SHIFT := 0.40            # the shadow falls to the right
const ROLL := {"player": [0.95, 0.16], "fernback": [0.55, 0.30], "duskrunner": [0.55, 0.26]}      # lying down: middle of the body, and its height then

static var meshes := {}
static var rests := {}

var kind := "player"
var view := SubViewport.new()
var body := MeshInstance3D.new()
var body_shadow := MeshInstance3D.new()
var tool := MeshInstance3D.new()
var tool_shadow := MeshInstance3D.new()
var paint := ShaderMaterial.new()
var tool_paint := ShaderMaterial.new()
var dark := ShaderMaterial.new()
var tool_dark := ShaderMaterial.new()
var art := Sprite2D.new()
var shadow := Sprite2D.new()
var look := ShaderMaterial.new()
var soft := ShaderMaterial.new()
var tip := Vector2.ZERO        # where a held torch burns
var size := 0

func setup(k: String, coat: Color) -> void:
	kind = k
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 0
	add_child(view)
	var cell: float = CELL[kind][0]
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cell
	cam.near = 0.1
	cam.far = 30.0
	cam.rotation.x = -ELEV
	cam.position = Vector3(cell * 0.5, 0, 0) + Vector3(0, cos(ELEV), -sin(ELEV)) * (CELL[kind][1] - 0.5) * cell + Vector3(0, sin(ELEV), cos(ELEV)) * 12.0
	view.add_child(cam)
	paint.shader = load("res://art/figure3d.gdshader")
	paint.set_shader_parameter("cloth", Vector3(coat.r, coat.g, coat.b))
	dark.shader = load("res://art/figure_shadow.gdshader")
	var still := PackedVector4Array()
	for i in 20: still.append_array([Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)])
	for m: Array in [[tool_paint, paint.shader], [tool_dark, dark.shader]]:
		m[0].shader = m[1]
		m[0].set_shader_parameter("bones", still)
	for m: Array in [[body, paint], [body_shadow, dark], [tool, tool_paint], [tool_shadow, tool_dark]]:
		m[0].material_override = m[1]
		view.add_child(m[0])
	look.shader = load("res://art/figure.gdshader")
	soft.shader = load("res://art/shadow.gdshader")
	for s: Sprite2D in [shadow, art]:
		s.texture = view.get_texture()
		s.region_enabled = true
		s.centered = false
		add_child(s)
	art.material = look
	shadow.material = soft
	shadow.z_index = -5
	shadow.light_mask = 0
	resolution(2.0)

static func mesh(name: String) -> Mesh:
	if not meshes.has(name): meshes[name] = load("res://art/models/%s.res" % name)
	return meshes[name]

static func rest(k: String) -> Dictionary:
	if not rests.has(k):
		var p := Pose.rest(k)
		rests[k] = {"pose": p, "bones": Pose.bones(k, p)}
	return rests[k]

## Draws with as many dots as the screen shows, so it is sharp at any window size
func resolution(dots_per_unit: float) -> void:
	var cell: float = CELL[kind][0]
	var want := clampi(ceili(cell * Art.M * dots_per_unit * 1.15 / 16.0) * 16, 96, 960)
	if want == size: return
	size = want
	view.size = Vector2i(size * 2, size)
	var s := cell * Art.M / size
	for i in 2:
		var p: Sprite2D = [art, shadow][i]
		p.region_rect = Rect2(size * i, 0, size, size)
		p.scale = Vector2(s, s)
		p.offset = Vector2(-size * 0.5 - (0.0 if i == 0 else 0.0), -size * CELL[kind][1])
	shadow.position.x = SHIFT * Art.M

## heading: the way it faces on the ground. fall: 0 upright, 1 lying down
func pose(p: Dictionary, heading: float, lean: float, fall: float, skin: String, hold: String) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var m := Pose.moves(rest(kind).bones, Pose.bones(kind, p))
	paint.set_shader_parameter("bones", m)
	dark.set_shader_parameter("bones", m)
	var name := skin if kind == "player" else kind
	if body.mesh != mesh(name):
		body.mesh = mesh(name)
		body_shadow.mesh = mesh(name + "_simple")
		paint.set_shader_parameter("painted", true)
		paint.set_shader_parameter("skin", load("res://art/models/%s_skin.png" % name))
		paint.set_shader_parameter("relief", load("res://art/models/%s_relief.png" % name))
	var turn := Basis(Vector3.UP, PI / 2.0 - heading)
	var roll := Basis(Vector3.BACK, 1.45 * fall + lean)
	var mid: float = ROLL[kind][0] * fall
	var at := Transform3D(turn * roll, turn * (Vector3(0, ROLL[kind][1] * fall, 0) + roll * Vector3(0, -mid, 0) + Vector3(0, mid * (1.0 - fall), 0)))
	var aside := Vector3(CELL[kind][0] - SHIFT, 0, 0)
	body.transform = at
	body_shadow.transform = at.translated(aside)
	tool.visible = hold != ""
	tool_shadow.visible = tool.visible
	if hold == "": return
	var t := mesh("tool_" + hold)
	if tool.mesh != t:
		tool.mesh = t
		tool_shadow.mesh = mesh("tool_" + hold + "_simple")
	var d: Vector3 = p.j[11]
	var grip: Transform3D = at * Transform3D(_grip(d) * _grip(Vector3.UP).inverse(), p.j[6])
	tool.transform = grip
	tool_shadow.transform = grip.translated(aside)
	var end: Vector3 = at * (p.j[6] + d * 0.42)
	tip = Vector2(end.x, end.z * sin(ELEV) - end.y * cos(ELEV)) * Art.M

static func _grip(d: Vector3) -> Basis:
	var side := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	return Basis(side.cross(d).normalized(), d, side)
