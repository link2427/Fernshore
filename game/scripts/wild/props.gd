extends "res://scripts/wild/structure_mesh.gd"
## Boats, equipment caches and the mouths of passages use the same timber and stone as settlements.
static var library := {}

static func make(kind: String) -> Node3D:
	if not library.has(kind):
		var artist := new()
		artist.rng.seed = kind.hash()
		artist._shape(kind)
		library[kind] = artist.bake()
	var host := Node3D.new()
	var object := MeshInstance3D.new()
	object.mesh = library[kind]
	host.add_child(object)
	if kind == "big_log":
		var mark: Node3D = make("saw_mark")
		mark.hide()
		host.add_child(mark)
	elif kind == "bone_chime":
		for i in BoneChime.LENGTHS.size():
			var pendant: Node3D = make("chime_bone")
			pendant.position = Vector3((i - 2) * 0.23, 2.13, 0.0)
			pendant.scale.y = BoneChime.LENGTHS[i]
			host.add_child(pendant)
	return host

## Reuse Timber's independent end springs so the saw kick, one-person drag
## and two-person carry all share the same timing on every peer.
static func sync_log(n: Node3D, o: Dictionary, scene: Node3D) -> void:
	n.visible = not scene.main.mod.coop.falling.has(o.id)
	if not n.visible: return
	var timber := scene.main.mod.objects.nodes.get(o.id) as Coop.Timber
	var lift := timber.height / Art.M if timber else Vector2.ZERO
	var tip := Vector2.from_angle(o.data.get("turn", 0.0)) * 33.0
	var left: Vector3 = scene.ground(o.pos - tip, lift.x)
	var right: Vector3 = scene.ground(o.pos + tip, lift.y)
	var axis := left.direction_to(right)
	var normal := axis.cross(Y).normalized()
	n.basis = Basis(axis, normal.cross(axis), normal)
	n.position = (left + right) * 0.5
	var cut := n.get_child(1) as Node3D
	cut.visible = is_finite(o.data.get("kerf", INF))
	if cut.visible:
		cut.position.x = clampf(o.data.kerf, -30.0, 30.0) / Art.M
		cut.scale.x = 0.75 + 0.18 * (8.0 - o.data.left)

static func sync_chime(n: Node3D, source: BoneChime, elapsed: float, wind: Vector2) -> void:
	for i in BoneChime.LENGTHS.size():
		var pendant := n.get_child(i + 1) as Node3D
		var breeze := sin(elapsed * 2.2 - i * 0.46) * 0.056
		pendant.rotation.x = wind.y * breeze
		pendant.rotation.z = wind.x * breeze - (source.bones[i].rotation if source and source.bones.size() > i else 0.0)

func _shape(kind: String) -> void:
	match kind:
		"raft":
			for i in 10:
				var z := Z * (i - 4.5) * .19
				log_rod(z - X * r(1.27,1.38),z + X * r(1.27,1.38),.104, vary(OAK))
				for side: float in BOTH: ring(z + X * side * .87, .11,.018,CORD,X,REED)
			for side: float in BOTH: beam(X * side * .87 - Z, X * side * .87 + Z, .14,.15,BARK)
		"canoe","ship","sailboat": _hull(kind)
		"big_log":
			var half := 33.0 / Art.M
			log_rod(-X*half+Y*.24, X*half+Y*.24,.25,BARK,WOOD,.94,14)
			for side: float in BOTH:
				var end := X * half * side + Y * .24
				for i in 5:
					var a := end + X * .003 * side * i
					log_rod(a,a+X*.003*side,.211-i*.039,PINE if i%2==0 else OAK,WOOD,1.,14)
			for i in 18:
				var t := PI*i/18.0
				var p := .236*Vector3(0,sin(t),cos(t))+Y*.24
				log_rod(-X*r(.56,1.24)+p,p+X*r(.45,1.24),r(.017,.032),vary(BARK,.36))
			for i in 5:
				var a := X*r(-.92,.92) + Y*.24
				var d := Vector3(.24,r(.23,.52),(-1.0 if i%2 else 1.0)).normalized()
				log_rod(a,a+d*r(.28,.39),.086,BARK,WOOD,.57)
		"saw_mark":
			for i in 9:
				var a := PI*(i+.5)/10.
				var b := PI*(i+1.5)/10.
				var p := Y*.24+.262*Vector3(0,sin(a),cos(a))
				var q := Y*.24+.262*Vector3(0,sin(b),cos(b))
				log_rod(p,q,.019,DARK,WOOD)
				log_rod(p+X*.019,q+X*.019,.011,SAND,WOOD)
		"bone_chime":
			for side: float in BOTH:
				var post := X*.71*side
				log_rod(post-Y*.08,post+Y*2.26,.063,BARK,WOOD,.7)
				for i in 4: ring(post+Y*(2.07+i*.035),.081,.017,CORD,Y,REED)
				for i in 4: pebble(post+radial(i*1.53)*.13,.21,.18,.2,SLATE)
			log_rod(Y*2.13-X*.87,Y*2.13+X*.87,.064,OAK)
		"chime_bone":
			log_rod(Vector3.ZERO,-Y*.34,.012,CORD,REED)
			log_rod(-Y*.32,-Y*1.12,.039,Color("e0d5b3"),STONE,.77)
			for h: float in [.32,1.11]:
				for side: float in BOTH: pebble(-Y*h+X*.031*side,.086,.109,.087,SAND)
			for i in 3: ring(-Y*(.39+i*.025),.042,.012,RED,Y,LINEN)
		"spear", "dart", "arrow":
			var length := 1.8 if kind == "spear" else .81
			var tip := X * length * .5 + Y * .074
			var tail := -X * length * .5 + Y * .074
			log_rod(tail, tip, .024 if kind == "spear" else .016, PINE, WOOD)
			log_rod(tip,tip+X*.16,.064,STEEL,METAL,.025,4)
			for i in 4: ring(tip-X*.015*i,.028,.009,CORD,X,REED)
			if kind != "spear":
				beam(tail,tail+X*.15,.028,.085,SAND,LINEN)
				beam(tail,tail+X*.049,.03,.09,RED,LINEN)
		"nest0", "nest1", "nest2", "nest3":
			for i in kind.right(1).to_int():
				pebble(radial(i*2.1)*.167,.24,.25,.21,SAND)
			for j in 3:
				for i in 16:
					var p := radial(i*PI/8.0)*r(.36,.49)+Y*(.045+j*.06)
					log_rod(p,p+radial(i*PI/8.0+1.9)*r(.26,.52),.029,vary(STRAW),REED,.36)
		"laid": pebble(Y*.015,.28,.29,.24,Color("dfdabe"),STONE,9)
		"castaway_grave":
			pebble(Vector3.ZERO,1.15,.25,1.85,ROCK)
			box(Y*.55-Z*.6,.84,1.26,.23,SLATE,STONE,.07)
			box(Y*.85-Z*.475,.45,.22,.03,SAND)
			foliage(X*.35-Z*.3,.55)
		"lore":
			box(Y*.11,.76,.16,.55,DARK)
			box(Y*.18,.62,.075,.48,SAND,LINEN)
			box(Y*.23,.70,.04,.5,CEDAR)
			box(Y*.26,.22,.026,.19,BRASS,METAL)
		"ledge_rope":
			for i in 5: ring(Y*(.05+i*.038),.3-i*.021,.04,CORD,Y,REED)
			log_rod(-Y*1.5+Z*.28,Y*.14+Z*.28,.036,CORD,REED)
		"meteorite":
			pebble(Vector3.ZERO,1.23,.76,1.11,ASH,METAL,9)
			for i in 9:
				pebble(radial(TAU*i/9.)*.39+Y*r(.12,.36),.36,.35,.33,vary(IRON,.35),METAL)
		"mouth","sink","exit":
			var mouth := kind == "mouth"
			var size := 1.62 if mouth else 1.12
			pebble(Y*.01,size*2.2,.12,size*1.74,Color("110e19"))
			for i in 18:
				var p := radial(TAU*i/18.)*size
				var h := (1.15-.89*p.z) if mouth else .39
				pebble(p-Y*.13,.94,maxf(.25,h),.85,vary(SLATE))
				if i%3 == 0: foliage(p*1.2,.33)
			if mouth:
				pebble(-Z*1.24+Y*1.35,3.6,.95,1.36,ROCK)
				pebble(-Z*.85,2.63,1.76,1.47,Color("19171b"))
			else:
				for side: float in BOTH: log_rod(Z*.4+X*.36*side, X*.36*side+Y*1.35, .058, OAK)
				for i in 5: beam(X*-.39 + Y*(i*.24+.12)+Z*(.36-i*.07), X*.39 + Y*(i*.24+.12)+Z*(.36-i*.07),.083,.08,PINE)
		_:
			for i in 9: pebble(radial(TAU*i/9.)*r(.14,.6),.75,r(.4,.86),.7,vary(ROCK))

func _hull(kind: String) -> void:
	var wide := .48 if kind == "canoe" else 1.05
	var length := 1.93 if kind == "canoe" else 2.66
	if kind == "ship":
		wide *= 1.84
		length *= 2.4
	for i in 14:
		var u := (i-7.) / 7.
		var v := (i-6.) / 7.
		var a := Vector3(length*u,.15*u*u,0)
		var b := Vector3(length*v,.15*v*v,0)
		var wa := maxf(.042, wide*(1.-pow(absf(u),2.6)))
		var wb := maxf(.042, wide*(1.-pow(absf(v),2.6)))
		for side: float in BOTH:
			for j in 3:
				var offset := .82 + j*.09
				var y := Y*(.008+j*.134)
				var s := a+y+Z*wa*side*offset
				var t := b+y+Z*wb*side*offset
				beam(s,t,.098,.144, vary(CEDAR if j==1 else OAK))
				if j == 2: log_rod(s+.09*Y,t+.09*Y,.046,SAND)
		box((a+b)*.5+Y*.056,length/7.,.096,wa+wb,vary(PINE))
		if i in [3,8,10]: box((a+b)*.5+Y*.212,.28,.085,(wa+wb)*.94,BARK)
	if kind == "canoe": return
	var height := 7.0 if kind == "ship" else 3.45
	log_rod(Y*.1,Y*height,.089,OAK,WOOD,.55)
	log_rod(Y*.87-X*1.86,Y*1.0+X*.24,.04,OAK)
	log_rod(Y*.98+X*.13,Y*(height-.15)-X*.02,.035,CORD)
	for i in 8:
		var t := i/8.0
		var k := (i+1)/8.0
		var a := Y*lerpf(.94,height-.17,t)
		var b := Y*lerpf(.94,height-.17,k)
		var c := a-X*(1.94*(1.-t))+Z*sin(t*PI)*.38
		var d := b-X*(1.94*(1.-k))+Z*sin(k*PI)*.38
		face(a,b,d,c,RED if i in [2,6] else SAND,LINEN)
		face(c,d,b,a,RED if i in [2,6] else SAND,LINEN)
	for side: float in BOTH: log_rod(X*side*length+Y*.45,Y*(height-.08),.016,CORD,REED)
