class_name SculptKit extends RefCounted
## A thing put together from simple shapes, for made.gdshader. Metres; x right, y up, z towards the viewer.

enum { PLAIN, WOOD, STRAW, ROCK, CLOTH, METAL, SOFT, BARK, GLASS, FUR, ROPE, EARTH, WEAVE }
const BARKY := Color(0.17, 0.105, 0.06)
const PALE := Color(0.42, 0.28, 0.155)
const DARK := Color(0.105, 0.065, 0.04)
const THATCH := Color(0.42, 0.32, 0.15)
const STONE := Color(0.30, 0.29, 0.27)
const BONE := Color(0.66, 0.59, 0.44)
const HIDE := Color(0.36, 0.23, 0.13)
const LEATHER := Color(0.25, 0.125, 0.06)
const CORD := Color(0.40, 0.31, 0.17)
const FIRED := Color(0.42, 0.175, 0.085)
const WETCLAY := Color(0.27, 0.19, 0.14)
const COPPER := Color(0.52, 0.22, 0.10)
const IRON := Color(0.20, 0.21, 0.23)
const LEAF := Color(0.13, 0.22, 0.05)
const SOIL := Color(0.105, 0.065, 0.038)

var a := PackedVector4Array()
var b := PackedVector4Array()
var c := PackedVector4Array()
var d := PackedVector4Array()
var e := PackedVector4Array()
var rng := RandomNumberGenerator.new()
var at := Transform3D()              # everything added from now on is moved by this

func _put(shape: int, p: Vector3, q: Vector3, k: float, ra: float, rb: float, pat: int, gloss: float, turn: Vector4, col: Color, glow: float) -> SculptKit:
	a.append(Vector4(p.x, p.y, p.z, shape))
	b.append(Vector4(q.x, q.y, q.z, k))
	c.append(Vector4(ra, rb, pat, gloss))
	d.append(turn)
	e.append(Vector4(col.r, col.g, col.b, glow))
	return self

const GLOSS := [0.08, 0.10, 0.05, 0.10, 0.04, 0.9, 0.2, 0.04, 1.0, 0.05, 0.05, 0.03, 0.06]
func _gloss(pat: int) -> float: return GLOSS[pat]
func _up(v: Vector3) -> Vector4:
	v = at.basis * v
	return Vector4(v.x, v.y, v.z, 0)
func _turn(yaw: float, pitch: float, roll: float) -> Vector4:
	var q := (at.basis.orthonormalized() * Basis.from_euler(Vector3(pitch, yaw, roll))).get_rotation_quaternion()
	return Vector4(q.x, q.y, q.z, q.w)

func rod(p: Vector3, q: Vector3, ra: float, rb: float, col: Color, pat := WOOD, k := 0.0) -> SculptKit: return _put(0, at * p, at * q + Vector3(0, 0.0001, 0), k, ra, rb, pat, _gloss(pat), _up(Vector3(0.1, 0.9, 0.3)), col, 0.0)
func tube(p: Vector3, q: Vector3, ra: float, rb: float, col: Color, pat := WOOD, k := 0.0) -> SculptKit: return _put(3, at * p, at * q, k, ra, rb, pat, _gloss(pat), _up(Vector3(0.1, 0.9, 0.3)), col, 0.0)
func egg(p: Vector3, r: Vector3, col: Color, pat := PLAIN, k := 0.0, yaw := 0.0, pitch := 0.0, roll := 0.0) -> SculptKit: return _put(2, at * p, r, k, 0, 0, pat, _gloss(pat), _turn(yaw, pitch, roll), col, 0.0)
func ball(p: Vector3, r: float, col: Color, pat := PLAIN, k := 0.0) -> SculptKit: return egg(p, Vector3(r, r, r), col, pat, k)
func box(p: Vector3, half: Vector3, col: Color, pat := WOOD, yaw := 0.0, pitch := 0.0, roll := 0.0, round := 0.02, k := 0.0) -> SculptKit: return _put(1, at * p, half, k, round, 0, pat, _gloss(pat), _turn(yaw, pitch, roll), col, 0.0)
func ring(p: Vector3, axis: Vector3, big: float, r: float, col: Color, pat := ROPE, k := 0.0) -> SculptKit: return _put(4, at * p, at.basis * axis, k, big, r, pat, _gloss(pat), Vector4(0, 1, 0, 0), col, 0.0)
func plank(p: Vector3, q: Vector3, wide: float, thick: float, col: Color, pat := WOOD, up := Vector3.UP, k := 0.0) -> SculptKit: return _put(5, at * p, at * q, k, wide, thick, pat, _gloss(pat), _up(up), col, 0.0)
func blade(p: Vector3, q: Vector3, wide: float, thick: float, col: Color, pat := PLAIN, up := Vector3(0, 0, 1), k := 0.0) -> SculptKit: return _put(6, at * p, at * q, k, wide, thick, pat, _gloss(pat), _up(up), col, 0.0)
## Turns the last shape into a hole; its colour shows on the inside
func cut() -> SculptKit:
	b[-1] = Vector4(b[-1].x, b[-1].y, b[-1].z, -1.0)
	return self
func glow(n: float) -> SculptKit:
	e[-1] = Vector4(e[-1].x, e[-1].y, e[-1].z, n)
	return self
func gloss(n: float) -> SculptKit:
	c[-1] = Vector4(c[-1].x, c[-1].y, c[-1].z, n)
	return self
func rnd(lo := -1.0, hi := 1.0) -> float: return rng.randf_range(lo, hi)
## A colour a little lighter or darker
func vary(col: Color, much := 0.2) -> Color:
	var n := 1.0 + rnd(-much, much)
	return Color(col.r * n, col.g * n, col.b * n)
func rope_round(p: Vector3, axis: Vector3, r: float, turns := 3, thick := 0.014, col := CORD) -> SculptKit:
	for i in turns: ring(p + axis.normalized() * (i - (turns - 1) * 0.5) * thick * 1.7, axis, r, thick, col)
	return self

func set_on(m: ShaderMaterial) -> void:
	if a.size() > 150: push_error("too many shapes: %d" % a.size())
	m.set_shader_parameter("count", a.size())
	for k: Array in [["pa", a], ["pb", b], ["pc", c], ["pd", d], ["pe", e]]:
		var full: PackedVector4Array = k[1].duplicate()
		full.resize(150)
		m.set_shader_parameter(k[0], full)

## The corners of what it covers on the picture, in metres
func bounds(elev: float) -> Rect2:
	var r := Rect2()
	var first := true
	for i in a.size():
		if b[i].w < 0.0: continue
		var pts := []
		var fat := maxf(c[i].x, c[i].y)
		var p := Vector3(a[i].x, a[i].y, a[i].z)
		var q := Vector3(b[i].x, b[i].y, b[i].z)
		match int(a[i].w):
			1, 2:
				var bs := Basis(Quaternion(d[i].x, d[i].y, d[i].z, d[i].w))
				fat = 0.0
				if int(a[i].w) == 1:
					for x: float in [-1, 1]:
						for y: float in [-1, 1]:
							for z: float in [-1, 1]: pts.append(p + bs * (q * Vector3(x, y, z)))
				else:
					var u := Vector3(0, cos(elev), -sin(elev))
					var ex := (bs.transposed() * Vector3.RIGHT * q).length()
					var ey := (bs.transposed() * u * q).length()
					for x: float in [-1, 1]:
						for y: float in [-1, 1]: pts.append(p + Vector3.RIGHT * ex * x + u * ey * y)
			4:
				pts = [p]
				fat = c[i].x + c[i].y
			5, 6:
				pts = [p, q]
				fat *= 0.75
			_: pts = [p, q]
		for v: Vector3 in pts:
			var s := Vector2(v.x, v.y * cos(elev) - v.z * sin(elev))
			var o := Rect2(s - Vector2(fat, fat), Vector2(fat, fat) * 2.0)
			r = o if first else r.merge(o)
			first = false
	return r
