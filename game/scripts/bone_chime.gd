class_name BoneChime extends Node2D
## See art/bake/signals.gd for the five pendants and their lashed frame.

const LENGTHS := [0.78, 0.93, 1.12, 0.98, 0.82]
var bones: Array[Sprite2D] = []
var elapsed := 0.0

func _ready() -> void:
	set_process(false)
	_sprite("chime_post_shadow", Vector2(7, 7), 0.5, true)
	_sprite("chime_post", Vector2(2, 2), 0.94)
	for i in LENGTHS.size():
		var bone := _sprite("chime_bone", Vector2(0.4, 1.2 * LENGTHS[i]), 0.09)
		bone.position = Vector2((i - 2) * 0.23, -2.13 * cos(0.87)) * Art.M
		bones.append(bone)

func _sprite(file: String, metres: Vector2, anchor: float, shadow := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = Art.picture(file)
	var px := sprite.texture.get_size()
	sprite.scale = metres * Art.M / px
	sprite.offset.y = (0.5 - anchor) * px.y
	if shadow: Art.as_shadow(sprite)
	else: sprite.material = Thing.dressed("still", 0)
	add_child(sprite)
	return sprite

func ring() -> void:
	elapsed = 0.0
	set_process(true)

func _process(dt: float) -> void:
	elapsed += dt
	for i in bones.size():
		var phase := maxf(0.0, elapsed - i * 0.036)
		var amp := 0.40 * exp(-1.85 * phase)
		bones[i].rotation = amp * sin(phase * 14.0 / sqrt(LENGTHS[i])) if elapsed < 2.8 else 0.0
	if elapsed >= 2.8: set_process(false)
