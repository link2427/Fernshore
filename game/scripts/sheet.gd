class_name Sheet extends RefCounted
## All frames of a person or animal in one picture, packed tightly. The .json beside it says where each frame is.
## Every direction has the same frames, in this order.

const DIRS := 16
const STAND := 0
const WALK := 1                # 16 frames: one full step with each foot
const RUN := 17                # 16 frames
const HIT := 33                # 8 frames
const DEAD := 41
const FRAMES := 42
const GAIT := 16
const HITS := 8

static var kept := {}

static func info(name: String) -> Dictionary:
	if not kept.has(name): kept[name] = JSON.parse_string(FileAccess.get_file_as_string("res://art/%s.json" % name))
	return kept[name]

## Shows one frame on a sprite. The sprite stands with its feet at its own position.
static func show(s: Sprite2D, name: String, dir: int, frame: int) -> void:
	var i := info(name)
	var t := Art.picture(name)
	if s.texture != t:
		s.texture = t
		s.centered = false
		s.region_enabled = true
		s.scale = Vector2.ONE * float(i.metres) * Art.M / float(i.cell)
	var r: Array = i.frames[dir * FRAMES + frame]
	s.region_rect = Rect2(r[0], r[1], r[2], r[3])
	s.offset = Vector2(r[4], r[5])
