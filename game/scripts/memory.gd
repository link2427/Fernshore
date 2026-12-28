class_name Memory extends RefCounted
## What the land remembers: where people walked and what burned. One small picture for every chunk that has something to tell.

const SIDE := 50               # places along a chunk
const STEP := Island.CHUNK / SIDE
enum { TROD, BURN }

var pictures := {}             # chunk -> Image, red trodden, green burned
var shown := {}                # chunk -> texture on screen
var fresh := {}                # chunks whose texture has to be made again

func at(p: Vector2, what: int) -> float:
	var c := Vector2i((p / Island.CHUNK).floor())
	if not pictures.has(c): return 0.0
	var q := Vector2i(((p - Vector2(c) * Island.CHUNK) / STEP).floor()).clampi(0, SIDE - 1)
	return pictures[c].get_pixelv(q)[what]

func put(p: Vector2, what: int, n: float) -> void:
	var c := Vector2i((p / Island.CHUNK).floor())
	if not pictures.has(c):
		var i := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		i.fill(Color(0, 0, 0, 1))
		pictures[c] = i
	var q := Vector2i(((p - Vector2(c) * Island.CHUNK) / STEP).floor()).clampi(0, SIDE - 1)
	var was: Color = pictures[c].get_pixelv(q)
	was[what] = clampf(maxf(was[what], n), 0.0, 1.0)
	pictures[c].set_pixelv(q, was)
	fresh[c] = true

func burn(p: Vector2, wide: float) -> void:
	var r := int(wide / STEP)
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			var d := Vector2(x, y).length() / r
			if d <= 1.0: put(p + Vector2(x, y) * STEP, BURN, 1.0 - d * d * 0.7)

func picture(c: Vector2i, blank: Texture2D) -> Texture2D:
	if not pictures.has(c): return blank
	shown[c] = ImageTexture.create_from_image(pictures[c])
	return shown[c]

## Brings what changed to the screen
func show_fresh(scenery: Scenery) -> void:
	for c: Vector2i in fresh:
		if not pictures.has(c) or not scenery.shown.has(c): continue
		var ground: Sprite2D = scenery.shown[c].get_node("Ground")
		var t: Variant = ground.texture
		if not t is CanvasTexture: continue
		if shown.has(c) and t.specular_texture == shown[c]: shown[c].update(pictures[c])
		else:
			t.specular_texture = picture(c, null)
			if ground.has_meta("cover"): ground.get_meta("cover").specular_texture = t.specular_texture
	fresh.clear()
	for c: Vector2i in shown.keys():
		if not scenery.shown.has(c): shown.erase(c)

## A night passes: grass grows over paths, and slowly over ashes
func fade() -> void:
	for c: Vector2i in pictures.keys():
		var i: Image = pictures[c]
		var data := i.get_data()
		var any := false
		for k in range(0, data.size(), 4):
			if data[k] > 0 or data[k + 1] > 0:
				data[k] = maxi(0, int(data[k] * 0.94) - 3)
				data[k + 1] = maxi(0, int(data[k + 1] * 0.95) - 2)
				any = any or data[k] > 0 or data[k + 1] > 0
		if any: i.set_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, data)
		else: pictures.erase(c)
		fresh[c] = true

func pack() -> Dictionary:
	var d := {}
	for c: Vector2i in pictures: d[c] = pictures[c].get_data().compress(FileAccess.COMPRESSION_ZSTD)
	return d

func unpack(d: Dictionary) -> void:
	pictures.clear()
	for c: Vector2i in d:
		pictures[c] = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, d[c].decompress(SIDE * SIDE * 4, FileAccess.COMPRESSION_ZSTD))
		fresh[c] = true
