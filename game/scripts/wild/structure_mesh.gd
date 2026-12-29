extends RefCounted
## Nobody here has metal fittings, sawn boards or cut blocks: timber is round or split with wedges, joints are lashed
## with rawhide, walls are wattle and daub or fieldstone, roofs are reed and bark.
## One indexed, flat-shaded surface per structure. Dimensions are in metres.
## alpha/10 tags the finish. UV.x runs along the grain on timbers and thatch.

const WOOD := 1
const STONE := 2
const REED := 3
const METAL := 4
const LINEN := 5
const WATER := 6
const THATCH := 7
const FIREWOOD := 8
const OAK := Color("8a6b4a")
const PINE := Color("a58c66")
const CEDAR := Color("6d5440")
const BARK := Color("54433a")
const DARK := Color("462f29")
const CORD := Color("b49b6e")
const DAUB := Color("8c7656")
const SAND := Color("c3ad86")
const GOLD := Color("b58d4e")
const STRAW := Color("a08d5c")
const BRICK := Color("8f7152")
const CLAY := Color("a5764f")
const ROCK := Color("857d71")
const SLATE := Color("635f58")
const ASH := Color("2c2627")
const IRON := Color("5b4434")
const STEEL := Color("6b6e6b")
const BRASS := Color("d5c7a6")
const RED := Color("8c4a32")
const BLUE := Color("86694b")
const GREEN := Color("66793c")
const MOSS := Color("727c3e")
const POOL := Color("55807c")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const CELL := 40.0/26.0
const RISE := 2.35
const BOTH := [-1.0, 1.0]

var rng := RandomNumberGenerator.new()
var frame := Transform3D.IDENTITY
var _positions := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
static var _finish: ShaderMaterial

func bake() -> ArrayMesh:
	if _finish == null:
		_finish = ShaderMaterial.new()
		_finish.shader = preload("res://art/structure.gdshader")
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _positions
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _tints
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _finish)
	return mesh

func r(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func vary(tint: Color, spread := .13) -> Color:
	var k := r(1-spread, 1+spread)
	return Color(tint.r*k,tint.g*k,tint.b*k).clamp()

# Faces are specified counterclockwise in model space and emitted clockwise.
func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, finish: int, anchor := Vector2.ZERO) -> void:
	var u := a.direction_to(b)
	var normal := u.cross(c-a).normalized()
	var v := normal.cross(u)
	var count := 3 if d == c else 4
	var i := _positions.size()
	var points := [a,b,c,d]
	tint.a = .1*finish
	var world_normal := frame.basis * normal
	for j in count:
		var p: Vector3 = points[j]
		var pos := frame * p
		_positions.append(pos)
		_normals.append(world_normal)
		_uv.append(Vector2((p-a).dot(u),(p-a).dot(v))+anchor)
		var shade := tint.darkened(.24*clampf(1.0 - pos.y*3.1,0,1))
		shade.a = tint.a
		_tints.append(shade)
	_indices.append(i)
	_indices.append(i+2)
	_indices.append(i+1)
	if count == 4:
		_indices.append(i)
		_indices.append(i+3)
		_indices.append(i+2)

# A bevelled rectangular profile or a sawn round, swept between two points.
func _beam(a: Vector3, b: Vector3, w: float, h: float, tint: Color, finish: int, sides: int, taper: float, bevel: float) -> void:
	if finish == METAL:      # rawhide where others would use iron, polished stone for blades, bone for fittings
		finish = STONE if tint == STEEL else 0 if tint == BRASS else REED
	var axis := a.direction_to(b)
	var u := (X if absf(axis.y) > .99 else Y.cross(axis).normalized())
	u = (u - axis*u.dot(axis)).normalized()
	var v := axis.cross(u)
	var profile: Array
	if sides == 0:
		var l := minf(bevel, .8*minf(w,h))
		profile = [Vector2(w,h-l),Vector2(w-l,h),Vector2(l-w,h),Vector2(-w,h-l),Vector2(-w,l-h),Vector2(l-w,-h),Vector2(w-l,-h),Vector2(w,l-h)] if l > 0 else [Vector2(w,h),Vector2(-w,h),Vector2(-w,-h),Vector2(w,-h)]
	else:
		for j in sides:
			var p := Vector2.from_angle(TAU*j/sides)
			profile.append(Vector2(p.x*w,p.y*h))
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for p: Vector2 in profile:
		var offset := u*p.x + v*p.y
		lo.append(a+offset)
		hi.append(b+offset*taper)
	var anchor := Vector2(r(0,8),r(0,8))
	var cap := tint.lerp(PINE, .57) if finish == WOOD or finish == FIREWOOD else tint
	for j in lo.size():
		var k := (j+1)%lo.size()
		face(lo[k],hi[k],hi[j],lo[j],vary(tint,.046),finish,anchor)
		anchor.y += lo[j].distance_to(lo[k])
		if j > 0 and k != 0:
			face(lo[0],lo[k],lo[j],lo[j],cap,finish)
			face(hi[0],hi[j],hi[k],hi[k],cap,finish)

func beam(a: Vector3, b: Vector3, w: float, h: float, tint := OAK, finish := WOOD, bevel := .012) -> void:
	if finish == WOOD and maxf(w,h) < minf(w,h)*1.75 and a.distance_to(b) > maxf(w,h)*1.6:      # a trunk, thinner at one end
		_beam(a,b,w*.53,h*.53,vary(tint,.09),finish,7,r(.86,.98),0.)
		return
	_beam(a,b,w*.5,h*.5,tint,finish,0,1.,bevel)

func box(p: Vector3, w: float, h: float, d: float, tint := OAK, finish := WOOD, bevel := .012) -> void:
	if h > maxf(w,d):
		beam(p-Y*h*.5,p+Y*h*.5,w,d,tint,finish,bevel)
	elif d > w:
		beam(p-Z*d*.5,p+Z*d*.5,w,h,tint,finish,bevel)
	else:
		beam(p-X*w*.5,p+X*w*.5,d,h,tint,finish,bevel)

func log_rod(a: Vector3, b: Vector3, radius: float, tint := BARK, finish := WOOD, taper := 1., sides := 8) -> void:
	_beam(a,b,radius,radius,tint,finish,sides,taper,0.)

func cord(a: Vector3, b: Vector3, radius := .016, tint := CORD) -> void:
	log_rod(a,b,radius,tint,REED,1.,5)

func tie(p: Vector3, radius: float, axis := Y, n := 3, tint := CORD) -> void:
	var step := minf(.032, .37*radius)
	for i in n:
		var a := p + axis * (i - n*.5) * step
		log_rod(a,a+axis*(step*.88),radius*r(1.04,1.12),vary(tint),REED,1.,8)

func ring(p: Vector3, radius: float, thick: float, tint := IRON, normal := Z, finish := METAL, sides := 12) -> void:
	var u := X if normal != X else Y
	var v := normal.cross(u)
	var prev := p + radius*u
	for j in range(1,sides+1):
		var angle := TAU*j/sides
		var pt := p + radius*(cos(angle)*u + sin(angle)*v)
		log_rod(prev,pt,thick,tint,finish,1.,5)
		prev = pt

func radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

# Turned pottery, stone and cloth. Profile pairs are height and radius.
func lathe(p: Vector3, profile: Array, tint: Color, finish := 0, sides := 10, scale_xz := Vector2.ONE, jitter := 0.) -> void:
	if finish == METAL: finish = STONE if tint == STEEL else 0
	var prev: Array[Vector3] = []
	var offset := Vector2(r(0,8),r(0,8))
	for j in range(0,profile.size(),2):
		var row: Array[Vector3] = []
		for i in sides:
			var dir := radial(-TAU*i/sides + .17)
			var stub := Vector3(dir.x*scale_xz.x,0,dir.z*scale_xz.y)
			row.append(p + Y * profile[j] + stub * profile[j+1] * r(1.-jitter,1.+jitter))
		if j:
			for i in sides:
				var k := (i+1)%sides
				face(prev[k],row[k],row[i],prev[i],vary(tint,.045),finish,offset)
				offset.y += prev[k].distance_to(prev[i])
		prev = row
		if j == 0 or j >= profile.size()-2:
			for i in range(1,sides-1):
				var a := i+1 if j == 0 else i
				var b := i if j == 0 else i+1
				face(row[0],row[a],row[b],row[b],tint,finish,offset)

func pebble(p: Vector3, w: float, h: float, d: float, tint := ROCK, finish := STONE, sides := 7) -> void:
	lathe(p,[-h*.5,.34,-h*.22,.51,h*.28,.47,h*.5,.31],vary(tint),finish,sides,Vector2(w,d),.16)

func masonry(p: Vector3, w: float, h: float, d: float, tint := ROCK, mossy := true) -> void:
	var saved := frame
	frame *= Transform3D(Basis(Y,r(-.05,.05))*Basis(Z,r(-.036,.036)),p)
	lathe(Vector3.ZERO,[-h*.53,.36,-h*.30,.55,h*.24,.56,h*.53,.36],vary(tint,.2),STONE,8,Vector2(w*1.06,d*1.06),.13)
	if mossy and rng.randf() < .2:
		pebble(Vector3(r(-.24,.24)*w,.36*h,.39*d),w*.6,h*.22,d*.28,MOSS,0,5)
	frame = saved


# Shared patterns in heavy carpentry, metalwork and joinery.
func platform(p: Vector3, w: float, d: float, count: int, tint := PINE, h := .085) -> void:
	for i in count:
		var z := d * ((i+.5)/count - .5)
		var from := p+Z*z+Y*r(-.008,.008)
		_beam(from-X*(w*.5+r(-.03,.03)),from+X*(w*.5+r(-.03,.03)),h*.56,d/count*.53,vary(tint,.16),WOOD,6,r(.92,1.),0.)

func legs(p: Vector3, w: float, h: float, d: float, thick := .1, tint := BARK) -> void:
	for i: float in BOTH:
		for j: float in BOTH:
			box(p+Vector3(i*w*.5,h*.5,j*d*.5),thick,h,thick,vary(tint))

func rivet(p: Vector3, axis := Z, rad := .025, tint := IRON) -> void:
	log_rod(p-axis*.008,p+axis*.024,rad,CORD if tint == BRASS else BARK,REED if tint == BRASS else WOOD,.74,5)      # a peg or a knot

## Poles woven between stakes and plastered with clay and straw. It has fallen off in places
func daub(x: float, y: float, w: float, h: float) -> void:
	if w <= .03 or h <= .03: return
	var n := maxi(2,roundi(w/.24))
	var bare := .0
	if w > .9 and h > .7: bare = r(.16,.3)      # rain has washed the foot of it out, and the woven poles show
	box(Vector3(x,y+bare*.5,0),w,h-bare,.13,DAUB,0,.03)
	for i in roundi(w*h*3.):      # patched with more clay
		for s: float in BOTH:
			var at := Vector3(x+r(-.3,.3)*w,y+bare*.5+r(-.4,.4)*(h-bare),s*.064)
			var saved := frame
			frame *= Transform3D(Basis(X,PI*.5*s),at)
			lathe(Vector3.ZERO,[-.004,minf(r(.14,.24),w*.3),.012,minf(r(.08,.13),w*.2)],vary(DAUB,.05),0,9,Vector2(1.,r(.6,.9)),.2)
			frame = saved
	if bare > 0.:
		for i in 7:
			for s: float in BOTH: pebble(Vector3(x+w*((i+r(.2,.8))/7.-.5),y-h*.5+bare+r(-.02,.04),s*.045),w*.15,r(.05,.13),.06,DAUB,0,6)
	for j in maxi(2,roundi(h/.1)):
		var at := y-h*.5+(j+.5)*h/maxi(2,roundi(h/.1))
		log_rod(Vector3(x-w*.5,at,.02 if j%2 else -.02),Vector3(x+w*.5,at+r(-.02,.02),-.02 if j%2 else .02),.024,vary(BARK,.2),WOOD,.9,5)
	for i in n+1:
		var at := x+w*(float(i)/n-.5)
		log_rod(Vector3(at,y-h*.5,0),Vector3(at,y+h*.5,0),.032,vary(OAK),WOOD,.9,5)

## A skin with its ragged outline, lying at p
func pelt(p: Vector3, w: float, d: float, tint := BLUE, high := .03) -> void:
	var rim: Array[Vector3] = []
	for i in 18:
		var a := i*TAU/18.
		var out := .40+.13*pow(absf(sin(a*2.)),2.)+r(-.025,.025)
		rim.append(p+Vector3(cos(a)*w*out*1.05,0,sin(a)*d*out*1.05))
	for i in 18:
		var a := rim[i]
		var b := rim[(i+1)%18]
		var ia := p.lerp(a,.6)+Y*high
		var ib := p.lerp(b,.6)+Y*high
		face(p+Y*high*1.2,ib,ia,ia,vary(tint,.07),LINEN)
		face(ia,ib,b,a,vary(tint.darkened(.12),.07),LINEN)

func bench(p: Vector3, w: float, h: float, d: float, count := 4, tint := PINE) -> void:
	legs(p,w-.24,h-.09,d-.21,.11)
	for s: float in BOTH:
		box(p+Vector3(s*(w*.5-.12),h-.14,0),.14,.113,d-.06,OAK)
		box(p+Vector3(0,h-.15,s*(d*.5-.112)),w-.27,.12,.08,OAK)
		for j: float in BOTH:
			rivet(p+Vector3(s*(w*.5-.12),h,j*(d*.5-.095)),Y)
	platform(p+Y*(h-.05),w,d,count,tint,.1)

func pot(p: Vector3, w: float, h: float, tint := CLAY, lid := false) -> void:
	var neck := w*.28
	lathe(p,[0.,w*.28,h*.26,w*.46,h*.60,w*.5,h*.85,neck,h*.94,neck,h,neck*1.18],tint)
	lathe(p,[h*.79,neck*1.235,h*.85,neck*1.04],SAND,LINEN)
	lathe(p,[h*.36,w*.49,h*.41,w*.5],tint.darkened(.34))
	log_rod(p+Y*h,p+Y*(h+.006),neck*.96,ASH,0)
	if lid:
		log_rod(p+Y*h,p+Y*(h+.055),neck,PINE,WOOD,.85)
		tie(p+Y*(h+.003),neck*1.12,Y,2)

func barrel(p: Vector3, radius: float, h: float, filled := false, tint := CLAY) -> void:
	pot(p,radius*2.06,h,CLAY)
	for i in 5: pebble(p+radial(i*TAU/5.)*radius*.8+Y*.05,.24,.17,.22)
	log_rod(p+Y*(h+.004),p+Y*(h+.012),radius*.52,POOL if filled else DARK,WATER if filled else 0,1.,12)

func basket(p: Vector3, radius: float, h: float, tint := STRAW) -> void:
	lathe(p,[0.,radius*.67,h*.75,radius,h,radius*.95],tint,REED,12)
	for i in 12:
		var edge := radial(i*TAU/12.)*radius
		cord(p+edge*.67,p+edge*.98+Y*h,.012,BARK)
	for i in 7:
		var t := i/7.
		var rad := radius * (.71+minf(t,.75)*.44)
		log_rod(p+Y*(h*t),p+Y*(h*t+.026),rad,vary(CORD),REED,1.,12)
	log_rod(p+Y*h,p+Y*(h+.004),radius*.88,BARK)
	ring(p+Y*h,radius*.965,.023,CORD,Y,REED)

func foliage(p: Vector3, height: float, count := 6, tint := GREEN) -> void:
	for i in count:
		var dir := radial(TAU*i/count + r(-.17,.17))
		var end := p + (dir*r(.32,.87) + Y*r(.53,1.))*height
		var spine := p.lerp(end,.55) + Y*(height*.18)
		var wing := dir.cross(Y) * (height*.19)
		var col := vary(tint,.22)
		for s: float in BOTH:
			var edge := spine + wing*s - Y*.065*height
			face(p,spine,edge,edge,col,0)
			face(spine,end,edge,edge,col,0)
			face(edge,spine,p,p,col,0)
			face(edge,end,spine,spine,col,0)

func split_wood(p: Vector3, w: float, count: int) -> void:
	for j in count:
		for i in count-j:
			var a := p + Vector3((i-(count-j-1)*.5)*.19,.104+j*.159,r(-.04,.04))
			var b := a + Z*(w*.5)
			log_rod(a-Z*(w*.5),b,.097,vary(BARK,.33),FIREWOOD,r(.91,1.06),7)
			log_rod(b,b+Z*.007,.06,vary(OAK),FIREWOOD,1.,7)

func stones(p: Vector3, radius: float, count: int, rows: int, h: float, tint := ROCK) -> void:
	var saved := frame
	for j in rows:
		for i in count:
			var angle := (i+j*.5)*TAU/count
			frame = saved * Transform3D(Basis(Y,-angle),p + radial(angle)*radius + Y*(j+.5)*h)
			masonry(Vector3.ZERO,h*1.12,h-.006,radius*TAU/count-.015,tint)
	frame = saved

# A pair of slanted roof panels. The ridge follows X.
func gable(p: Vector3, w: float, d: float, rise: float, tint := STRAW, slate := false) -> void:
	for s: float in BOTH:
		var end := p+Z*(s*d*.5)
		var top := p+Y*rise
		var n := maxi(5,roundi(w*5))
		for i in n:
			var x := X*w*((i+.5)/n-.5)
			var tip := end+x+Z*r(-.05,.05)
			beam(top+x,tip,w/n+.004,.108,vary(CEDAR if slate else tint),WOOD if slate else THATCH)
			if not slate:
				var a := tip + Vector3(r(-.05,.05),.065,0)
				log_rod(a,top+x+Y*.045,.034,vary(tint,.26),THATCH,.54,5)
		for side: float in BOTH:
			var offset := X*w*side*.5
			log_rod(top+offset,end+offset,.077,vary(BARK))
	log_rod(p+Y*(rise+.06)-X*(w*.5+.09),p+Y*(rise+.06)+X*(w*.5+.09),.088,OAK)
