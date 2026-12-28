extends Node2D
## A dormant prop only needs one of these after it has been touched.
## The Thing keeps its world position and owns the whole effect, even if a
## chunk unloads or the tree starts to grow back during a fall.

var rest_scale := Vector2.ONE
var tilt := Vector2.ZERO
var speed := Vector2.ZERO
var frequency := 0.0
var cut := Vector2.ZERO
var depth := 0.0
var radius := 0.0
var snow := 0
var crown: Sprite2D
var cast: Sprite2D
var shade: Sprite2D
var away := Vector2.ZERO
var height := 0.0
var duration := 0.0
var age := 0.0

func _ready() -> void: set_process(crown != null or frequency > 0.0 and radius == 0.0)

func kick(t: Thing, blow: Vector2, action: String, remaining: int) -> void:
	var force := blow.normalized()
	var extent := t.art.texture.get_height() * t.art.scale.y
	if t.kind == "tree":
		frequency = clampf(17.0 * sqrt(145.0 / extent), 10.0, 24.0)
		if action == "chop":
			cut = Vector2.UP * 16.0 - force * 5.0
			depth = clampf(1.0 - float(remaining) / Items.THINGS.tree.left, 0.0, 1.0)
			queue_redraw()
			speed += force * (0.6 + depth * 0.9) * frequency / 17.0
		else: speed -= force * 0.55
	elif action == "mine" or t.kind == "rock":
		frequency = 40.0
		speed += force * 1.25 + Vector2.DOWN * 1.3
	else:
		frequency = 21.0
		speed -= force * 5.0 + Vector2.DOWN * 1.7
	set_process(true)

func brush(force: Vector2, size: Vector2) -> void:
	rest_scale = size
	frequency = 18.0
	speed = Vector2(force.x * 6.8, force.y * 2.0 + force.length() * 2.7)
	set_process(true)

func stop(t: Thing) -> void:
	set_process(false)
	hide()
	t.art.rotation = 0.0
	t.shadow.rotation = 0.0

func _process(dt: float) -> void:
	var t := get_parent() as Thing
	if crown:
		_fall(t, dt)
		return
	# A damped spring with an exact time step. A second blow adds to any
	# momentum left in the crown, even when the frame rate is low.
	var loss := 0.45 * frequency
	var phase := frequency * dt
	var decay := exp(-loss * dt)
	var tangent := (speed + tilt * loss) / frequency
	var old := tilt
	tilt = (old * cos(phase) + tangent * sin(phase)) * decay
	speed = (tangent * cos(phase) - old * sin(phase)) * frequency * decay - tilt * loss
	if tilt.length() + speed.length() / frequency < 0.0006:
		tilt = Vector2.ZERO
		speed = Vector2.ZERO
		set_process(false)
	t.art.rotation = tilt.x
	t.art.scale.y = rest_scale.y * (1.0 - tilt.y)
	t.shadow.rotation = tilt.x * 0.55

## Keep some lateral movement in a head-on fall, so the crown never turns
## edge-on in the island's projection. The log uses this same bearing.
static func direction(blow: Vector2) -> Vector2:
	var d := blow.normalized()
	if absf(d.x) < 0.48: d.x = -0.48 if d.x < 0.0 else 0.48
	return d.normalized()

static func fall_time(giant: bool) -> float:
	# Contact coincides with the crash in fall.wav.
	return 1.35 if giant else 1.18

func fell(t: Thing, blow: Vector2) -> void:
	away = direction(blow)
	duration = fall_time(t._tree().begins_with("redwood"))
	crown = t.art.duplicate()
	cast = t.shadow.duplicate()
	shade = Sprite2D.new()
	shade.texture = crown.texture
	shade.offset = crown.offset
	Art.as_shadow(shade)
	shade.modulate.a = 0.0
	add_child(cast)
	add_child(shade)
	add_child(crown)
	rest_scale = crown.scale
	height = -crown.get_rect().position.y * rest_scale.y
	set_process(true)

func _fall(t: Thing, dt: float) -> void:
	var before := age
	age += dt
	var landed := age - duration
	# Linearised gravity torque about the cut. After the first contact the
	# branches give and rebound, losing energy on each bounce.
	var angle := 0.5 * sinh(asinh(PI) * minf(1.0, age / duration))
	if landed >= 0.0:
		if before < duration:
			t.landed.emit(t.position + away * height * 0.66, clampf(height / 130.0, 0.5, 1.8))
		angle = PI * 0.5 - 0.11 * exp(-8.0 * landed) * absf(sin(16.0 * landed))
	var horizontal := sin(angle)
	var axis := Vector2.UP * cos(angle) + away * horizontal
	crown.rotation = Vector2.UP.angle_to(axis)
	crown.scale = rest_scale * Vector2(1.0 - 0.12 * horizontal, clampf(axis.length(), 0.50, 1.24))
	# The tall sun-cast shadow yields to the tree's silhouette on the ground.
	# Keep the player's existing see-through alpha while the trunk is up.
	var fade := 1.0 - smoothstep(0.03, 0.66, landed)
	cast.modulate.a = 1.0 - horizontal
	shade.rotation = Vector2.UP.angle_to(away)
	shade.scale = rest_scale * Vector2(0.94, maxf(0.05, horizontal))
	shade.modulate.a = horizontal * 0.63 * fade
	crown.modulate.a = fade
	if horizontal > 0.82: crown.z_index = -1
	if fade <= 0.0:
		for piece: Sprite2D in [cast, shade, crown]: piece.queue_free()
		crown = null
		cast = null
		shade = null
		set_process(false)

func stump(r: float, cover: int) -> void:
	radius = r
	snow = cover
	if not crown: set_process(false)
	queue_redraw()

func _draw() -> void:
	if radius == 0.0:
		if depth > 0.0:
			# The cut widens into the trunk on the side facing the blade.
			var across := Vector2.RIGHT if cut.x <= 0.0 else Vector2.LEFT
			var end := cut + across * (3.0 + depth * 7.0)
			var edge := cut - across * 1.5
			var lip := Vector2.DOWN * (0.8 + depth * 2.2)
			draw_colored_polygon(PackedVector2Array([edge - lip, end, edge + lip]), Color("301e15d0"))
			draw_colored_polygon(PackedVector2Array([edge, end, edge + lip]), Color("d39c62e0"))
			draw_line(edge + lip, end, Color("edc68bb0"), 0.65, true)
		return
	# A cut cross-section with bark ridges and growth rings. It also renders
	# directly from zero stock on saved islands, with no animation to replay.
	draw_set_transform(Vector2(2, 1), 0.0, Vector2(1.45, 0.86))
	draw_circle(Vector2.ZERO, radius, Color(0.06, 0.05, 0.04, 0.34), true, -1, true)
	var top := Vector2.UP * radius * 0.94
	draw_set_transform(Vector2.ZERO)
	for i in 17:
		var u := i / 8.0 - 1.0
		var h := sqrt(1.0 - u * u)
		var base := Vector2(u * 1.15, h * 0.62 + 0.12 * sin(i * 17.0)) * radius
		var light := 0.68 + h * 0.29 - u * 0.24 + sin(i * 11.0) * 0.12
		draw_line(base, top + Vector2(u * radius * 0.94, 0), Color(0.41 * light, 0.29 * light, 0.20 * light), radius * 0.19, true)
	draw_set_transform(top, 0, Vector2(1.0, 0.68))
	for ring: Array in [[1.04, "503523"], [0.88, "e6bd87"], [0.64, "bc885a"], [0.54, "dba36d"], [0.27, "ba7e49"]]:
		draw_circle(Vector2.ZERO, radius * ring[0], Color(ring[1]), true, -1, true)
	draw_line(Vector2(0.95, -0.12) * radius, Vector2(0.34, 0.06) * radius, Color("80512f"), 0.7, true)
	if snow > 0: draw_circle(Vector2.ZERO, radius, Color(0.83, 0.88, 0.94, snow * 0.27), true, -1, true)
