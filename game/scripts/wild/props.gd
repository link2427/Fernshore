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
	return host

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
			log_rod(-X*1.8+Y*.22, X*1.8+Y*.22,.23,BARK,WOOD,.9,12)
			for side: float in BOTH:
				log_rod(X*1.798*side+Y*.22,X*1.82*side+Y*.22,.188,PINE)
				log_rod(X*1.8*side+Y*.22,X*1.829*side+Y*.22,.11,OAK)
			for i in 10:
				var t := PI*i*.1
				var p := .216*Vector3(0,sin(t),cos(t))+Y*.22
				log_rod(-X*r(.8,1.75)+p,p+X*r(.45,1.68),r(.02,.034),vary(BARK,.36))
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
