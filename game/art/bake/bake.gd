extends Node
## Makes the noise picture the shaders use:  godot --path game res://art/bake/bake.tscn
## Plants, stones and ground are made in Blender (art/blender/), people and animals by model.gd and Blender together.

func _ready() -> void:
	var n := FastNoiseLite.new()
	n.frequency = 0.01
	n.fractal_octaves = 7
	n.get_seamless_image(512, 512).save_png("res://art/noise.png")
	get_tree().quit()
