extends Node
## Makes the pictures of the caves and of what people left on the island.
##   godot --path game res://art/bake/cave_bake.tscn -- all      (or some names)

const ORES := {      # colour, how metallic
	"copper": [Vector3(0.10, 0.36, 0.27), 0.35], "iron": [Vector3(0.36, 0.13, 0.055), 0.25], "coal": [Vector3(0.016, 0.016, 0.02), 0.55],
	"flint": [Vector3(0.10, 0.11, 0.14), 0.6], "salt": [Vector3(0.78, 0.72, 0.68), 0.4], "clay": [Vector3(0.38, 0.17, 0.09), 0.0],
}
## name -> [kind, metres wide, where the ground point is, pixels wide, how many looks, more]
const LIST := {
	"stalagmite": [0, 2.0, 0.74, 150, 3], "crystal": [2, 2.0, 0.72, 150, 3], "glowcap": [3, 1.6, 0.66, 130, 3], "giantcap": [4, 3.4, 0.80, 230, 3],
	"icespike": [5, 2.0, 0.74, 150, 2], "bones": [6, 2.4, 0.60, 160, 3], "mouth": [7, 6.6, 0.66, 400, 1], "hole": [8, 4.0, 0.50, 260, 1], "steps": [9, 4.0, 0.50, 260, 1],
	"rubble": [10, 2.8, 0.62, 180, 2], "post": [11, 1.4, 0.68, 110, 1], "fish": [12, 1.6, 0.52, 110, 2], "camp": [13, 3.8, 0.62, 250, 1], "wreck": [14, 9.0, 0.60, 520, 1],
	"grave": [15, 2.8, 0.58, 180, 1], "sitter": [17, 2.0, 0.66, 150, 1], "painting": [18, 3.8, 0.66, 260, 2], "stub": [19, 1.4, 0.60, 90, 1], "spent": [20, 1.6, 0.60, 110, 1],
	"ship0": [16, 9.6, 0.76, 520, 1, 0.1], "ship1": [16, 9.6, 0.76, 520, 1, 0.3], "ship2": [16, 9.6, 0.76, 520, 1, 0.75], "ship3": [16, 9.6, 0.76, 520, 1, 1.0],
}
var view := SubViewport.new()
var rect := ColorRect.new()
var mat := ShaderMaterial.new()

func _ready() -> void:
	mat.shader = load("res://art/bake/cave.gdshader")
	rect.material = mat
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(rect)
	add_child(view)
	var want := OS.get_cmdline_user_args()
	for k: String in LIST:
		if not ("all" in want or k in want): continue
		var e: Array = LIST[k]
		for i: int in e[4]: await make("cave_" + k + (str(i) if e[4] > 1 else ""), e, {"seed": float(i) if k in ["bones", "painting"] else i * 1.7 + 0.4, "part": e[5] if e.size() > 5 else 1.0})
	for k: String in ORES:
		if not ("all" in want or "ore" in want): continue
		for i in 2: await make("cave_%s%d" % [k, i], [1, 2.0, 0.66, 150], {"seed": i * 1.9 + ORES.keys().find(k) * 0.77, "ore": ORES[k][0], "shine": ORES[k][1]})
	get_tree().quit()

func make(file: String, e: Array, more: Dictionary) -> void:
	for layer in 3:
		var size: int = e[3] if layer == 0 else e[3] / 2 if layer == 1 else e[3] / 3
		view.size = Vector2i(size, size)
		rect.size = view.size
		var p := {"kind": e[0], "layer": layer, "cell": e[1] * (1.0 if layer < 2 else 2.4 if e[0] == 4 else 1.6), "foot": e[2], "floor_at": -3.2 if e[0] in [8, 9] else -0.02, "yaw": 0.0}
		p.merge(more, true)
		for k: String in p: mat.set_shader_parameter(k, p[k])
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("res://art/" + file + ["", "_n", "_shadow"][layer] + ".png")
	print(file)
