class_name BuiltFire extends Node2D
## The flame and light of something built that burns.

var burns := Callable()        # () -> bool
var flame: Sprite2D
var light: PointLight2D
var flick := randf() * 9.0

func setup(how: Array, is_burning: Callable) -> void:
	burns = is_burning
	position = Vector2(how[0], 0)
	flame = Art.flame(self, how[2], how[3])
	flame.position.y = how[1]
	light = Art.glow(self, 1.5 + how[2] * 0.03, Color(1.0, 0.62, 0.30), Vector2(0, how[1] - 6))

func _process(dt: float) -> void:
	flick += dt
	var on: bool = burns.call()
	flame.visible = on
	light.enabled = on
	if not on: return
	light.energy = lerpf(0.08, 1.2, Thing.night) * (1.0 + 0.07 * sin(flick * 13.0) + 0.05 * sin(flick * 23.0))
	flame.material.set_shader_parameter("strength", 0.8)
	flame.material.set_shader_parameter("night", Thing.night)
