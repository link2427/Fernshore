class_name View extends Node
## Where the player looks from. Hold the right button and drag to turn the view to any side and to any height.
## Hold it still for a moment to scout: from above the view slides to the pointer, from lower down one peers ahead.
## From above the picture is flat, like a map. Lower down the lens widens until the player stands in the land.
## Angles are in radians: yaw 0 looks north, pitch is how far down the camera looks.

const HOME := deg_to_rad(53.0)            # how the game has always been seen
const LOWEST := deg_to_rad(3.0)
const HIGHEST := deg_to_rad(89.0)
const UP := deg_to_rad(-75.0)              # only through your own eyes
const FLAT := deg_to_rad(50.0)             # from here on up there is no perspective
const WIDE := deg_to_rad(24.0)             # and from here on down all of it
const LENS := 54.0
const EYES := 72.0                         # field of view through your own eyes
const TURN := 0.0045                       # radians for each pixel
const STILL := 0.2                         # seconds; held longer than this without moving is scouting
const DRAG := 5.0                          # pixels; less is a click
const FAR := 74.0                          # metres of land kept ready when the horizon can be seen
const CLOSE := 8.0                         # the nearest zoom from a low angle
const KINDS := [                           # name, pitch, zoom
	["Overhead", 53.0, 2.3], ["Straight down", 88.0, 1.7], ["Low angle", 30.0, 2.7], ["Over the shoulder", 13.0, 6.2], ["Through your eyes", 4.0, 0.0]]

var main: Node2D
var yaw := 0.0
var pitch := HOME
var want_yaw := 0.0
var want_pitch := HOME
var first := false                         # through your own eyes
var kind := 0
var held := false                          # the right button is down over the world
var turning := false                       # and the mouse has moved
var moved := 0.0
var scouting := false                      # see fog.gd for what it shows
var held_for := 0.0
var peer := 0.0                            # 0 to 1, eyes narrowed
var from := Vector2.ZERO                   # where the mouse was when it began

func _init(game: Node2D) -> void:
	main = game
	name = "View"

func start() -> void:
	let_go()
	kind = clampi(int(Prefs.get_it("view")), 0, KINDS.size() - 1)
	want_yaw = 0.0
	_take(kind)
	yaw = want_yaw
	pitch = want_pitch
	main.camera.zoom = Vector2.ONE * minf(main.zoom, closest())

func _take(n: int) -> void:
	kind = n
	first = n == KINDS.size() - 1
	want_pitch = deg_to_rad(KINDS[n][1])
	if first: pitch = want_pitch
	else: main.zoom = KINDS[n][2]
	main.zooming = true

## The next way of looking. Overhead faces north again.
func next() -> void:
	_take((kind + 1) % KINDS.size())
	if kind == 0: want_yaw = roundf(yaw / TAU) * TAU
	Prefs.set_it("view", kind)
	main.hud.note(KINDS[kind][0])

# ------------------------------------------------------------ what it looks like
## 0 flat from above, 1 fully in the land
func depth() -> float: return 1.0 if first else 1.0 - smoothstep(WIDE, FLAT, pitch)

## The view the game was drawn for. Some small effects on the ground only fit this one
func plain() -> bool: return not first and absf(wrapf(yaw, -PI, PI)) < 0.002 and absf(pitch - HOME) < 0.01

func lens() -> float: return (EYES if first else lerpf(4.0, LENS, depth())) * (1.0 - 0.22 * peer * depth())

func closest() -> float: return lerpf(main.ZOOMS[1], CLOSE, 1.0 - smoothstep(WIDE, FLAT, want_pitch))

## A direction on the screen (right and down) as one in the land, and back
func to_land(way: Vector2) -> Vector2: return way.rotated(-yaw)
func to_screen(way: Vector2) -> Vector2: return way.rotated(yaw)
func forward() -> Vector2: return Vector2.UP.rotated(-yaw)

## How much land the small ground pictures (shade, prints, reflections) should cover, in units
func patch() -> Vector2:
	var size: Vector2 = main.get_viewport_rect().size
	if plain(): return size / main.camera.zoom
	return Vector2.ONE * snappedf(size.length() / minf(main.camera.zoom.x, main.ZOOM) * (1.0 + 0.5 * depth()), 64.0)

## How far from the middle land has to be ready, in units
func reach() -> Vector2:
	var size: Vector2 = main.get_viewport_rect().size
	if plain() or not main.wild: return size / main.camera.zoom * 0.5
	var half := size / minf(main.camera.zoom.x, main.ZOOM) * 0.5
	half.y *= maxf(1.0, sin(HOME) / maxf(0.2, sin(pitch)))
	var box := Vector2(absf(cos(yaw)) * half.x + absf(sin(yaw)) * half.y, absf(sin(yaw)) * half.x + absf(cos(yaw)) * half.y)
	return box.lerp(Vector2.ONE * (FAR * Art.M - Scenery.AHEAD.x), depth()) if depth() > 0.0 else box

# ------------------------------------------------------------ turning it
## Where the pointer is. While the view turns it stays where it was
func cursor() -> Vector2: return from if turning else get_viewport().get_mouse_position()

func able() -> bool: return main.playing and main.hud.open == "" and not main.hud.typing()

func let_go() -> void:
	if turning and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().warp_mouse(from)
	held = false
	scouting = false
	held_for = 0.0
	turning = false
	moved = 0.0

## True when the button was only clicked, so that a click can still cancel something
func button(e: InputEventMouseButton) -> bool:
	if e.pressed:
		held = able()
		turning = false
		moved = 0.0
		from = e.position
		return false
	var click := held and not turning and not scouting
	let_go()
	return click

func _input(e: InputEvent) -> void:
	if not held or not e is InputEventMouseMotion: return
	if scouting and depth() <= 0.5: return      # the pointer steers the view that slides
	moved += e.screen_relative.length() if e.screen_relative != Vector2.ZERO else e.relative.length()
	if not turning:
		if moved < DRAG: return
		turning = true
		if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	drag(e.screen_relative if e.screen_relative != Vector2.ZERO else e.relative)
	get_viewport().set_input_as_handled()

func drag(by: Vector2) -> void:
	var speed: float = TURN * Prefs.get_it("turn")
	want_yaw -= by.x * speed
	want_pitch = clampf(want_pitch + by.y * speed * (-1.0 if Prefs.get_it("invert") else 1.0), UP if first else LOWEST, HIGHEST)

## The wheel goes all the way in to your own eyes, and out again
func wheel(k: float) -> void:
	if first:
		if k < 1.0:
			first = false
			kind = 3
			want_pitch = maxf(want_pitch, deg_to_rad(KINDS[3][1]))
			main.zoom = CLOSE
			main.zooming = true
		return
	if k > 1.0 and want_pitch < WIDE and main.zoom >= CLOSE - 0.01:
		first = true
		kind = KINDS.size() - 1
		return
	main.zoom = clampf(minf(main.zoom, closest()) * k, main.ZOOMS[0], closest())
	main.zooming = true

func step(dt: float) -> void:
	if held and (not able() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)): let_go()
	if held:
		held_for += dt
		if held_for > STILL and main.mod.build.placing == "" and main.mod.rivers.mode == "" and not main.me.dead and (depth() > 0.5 or not turning): scouting = true
	peer = lerpf(peer, 1.0 if scouting else 0.0, 1.0 - exp(-5.0 * dt))
	var k := 1.0 - exp(-(26.0 if turning else 7.0) * dt)
	yaw = lerpf(yaw, want_yaw, k)
	pitch = lerpf(pitch, want_pitch, k)
	if absf(yaw - want_yaw) < 0.0004: yaw = want_yaw
	if absf(pitch - want_pitch) < 0.0004: pitch = want_pitch

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: let_go()
