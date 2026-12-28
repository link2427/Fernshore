extends "res://scripts/wild/structure_mesh.gd"
## The modular kit. Origins on wall centres, roof eaves and floor centres.

const KINDS := [
	"floor","foundation","loft","wall","stone_wall","window","door",
	"pillar","beam","stairs","roof","tile_roof","awning","leanto",
	"palisade","gate","fence","wicket","railing","barricade","spikes",
	"bridge","boardwalk","dock","jetty","path","channel","drain","levee",
	"watchtower","chimney"
]
const EDGES := ["wall","stone_wall","window","door","palisade","gate","fence","wicket","beam","railing","levee","barricade"]
const PAVING := ["stairs","bridge","boardwalk","dock","jetty","channel","drain"]

func build(kind: String, sideways: bool, data: Dictionary) -> void:
	var w := CELL if sideways else 2.
	var d := 2. if sideways else CELL
	match kind:
		"floor","loft":
			var p := Y*(RISE if kind == "loft" else 0.)
			if kind == "floor":
				for corner: float in BOTH:
					for side: float in BOTH:
						box(X*corner*.79+Z*side*.61-Y*.32,.19,.69,.17,BARK)
			for s: float in BOTH:
				box(p+X*s*.77-Y*.04,.14,.112,CELL,BARK)
			platform(p+Y*.048,2.,CELL,7,PINE if kind == "floor" else CEDAR,.105)
			for j in range(0,7,2):
				for s: float in BOTH: rivet(p+Vector3(.77*s,.1,(j-3)*CELL/7),Y,.018)
		"wall","window","door","gate","wicket": _wall(kind,w,data.get("open",false))
		"pillar":
			masonry(Y*.105,.49,.29,.45)
			beam(Y*.1,Y*RISE,.24,.24,BARK)
			for s: float in BOTH:
				beam(Y*1.76,Y*2.28+X*s*.5,.13,.14,OAK)
				rivet(Y*1.9+Z*s*.12,Z*s)
			for y: float in [.31,1.65,2.21]:
				box(Y*y,.31,.092,.31,OAK)
				box(Y*(y+.055),.285,.035,.285,BRASS,METAL)
		"beam":
			box(Y*2.22,w,.26,.23,BARK)
			for s: float in BOTH:
				var foot := X*s*(w*.5-.082)
				box(foot+Y*1.067,.133,2.13,.145,OAK)
				masonry(foot+Y*.115,.192,.249,.206,ROCK,false)
				beam(foot+Y*1.742,Y*2.133+X*s*(w*.5-.488),.09,.117,BARK)
				var end := X*s*(w*.5-.16)+Y*2.22
				box(end,.075,.29,.26,IRON,METAL)
				rivet(end+Z*.13,Z,.031,BRASS)
		"stairs": _stairs(w,d)
		"stone_wall","foundation","levee","path": _stonework(kind,w)
		"roof","tile_roof": _roof(kind == "tile_roof",data.get("roof_row",0),data.get("roof_depth",1),data)
		"awning": _awning()
		"leanto": _leanto()
		"fence","railing","palisade","spikes","barricade": _barrier(kind,w)
		"bridge","boardwalk","dock","jetty": _pier(kind,w,d)
		"channel","drain":
			for j in 4:
				for s: float in BOTH:
					masonry(Vector3(.275*s,.047,d*((j+.5)/4.-.5)),.16,.165,d*.25-.01)
			var wet: bool = data.get("wet",false) or kind == "drain"
			box(Y*.042,.395,.04,d,POOL if wet else DARK,WATER if wet else 0)
			if kind == "drain":
				for j in 9:
					box(Vector3(0,.143,d*((j+.5)/9.-.5)),.76,.044,.104,vary(OAK))
			elif wet:
				for j in 5: box(Vector3(r(-.12,.12),.067,r(-.55,.55)),.027,.009,.22,Color("7cc9bb"),WATER)
		"watchtower": _tower()
		"chimney":
			for j in 12:
				var y := j*.235+.103
				var size := .48 if j > 1 and j < 11 else .59
				masonry(Y*y,size,.237,size,BRICK)
				if j > 1 and j < 11:
					for s: float in BOTH: masonry(Vector3(s*.112,y,.229),.214,.22,.067,vary(BRICK),false)
			box(Y*2.81,.398,.013,.398,ASH,0)
			for s: float in BOTH:
				box(Vector3(s*.195,2.922,0),.057,.25,.34,SLATE,STONE)
			masonry(Y*3.055,.62,.09,.62,SLATE,false)

func _wall(kind: String, w: float, open: bool) -> void:
	var gate := kind == "gate"
	var low := kind == "wicket"
	var is_door := gate or low or kind == "door"
	var window := kind == "window"
	var top := 1.13 if low else RISE
	var half_gap := minf(.64,w*.5-.155) if is_door else w*.24
	for s: float in BOTH:
		var x := s*(w*.5-.08)
		box(Vector3(x,top*.5,0),.16,top,.216,vary(BARK))
		if gate or low:
			tie(Vector3(x,top-.16,0),.121)
		else:
			box(Vector3(x,.19,0),.191,.15,.24,ROCK,STONE)
			rivet(Vector3(x,2.2,.111))
		if is_door or window:
			box(Vector3(s*(half_gap+.044),top*.5,0),.087,top-.02,.164,OAK)
	if gate:
		for s: float in BOTH:
			var base := X*s*(w*.5-.088)+Y*RISE
			log_rod(base,base+Y*.277,.111,PINE,WOOD,.04)
			tie(base-Y*.032,.126,Y,3,BARK)
	if not low:
		box(Y*2.255,w,.19,.22,BARK)
		box(Y*2.152,w,.048,.2,PINE)
	if not is_door:
		box(Y*.12,w,.2,.203,BARK)
	for i in (5 if low else 10):
		var y := .101+(i+.5)*.204
		if is_door or (window and i in [4,5,6,7]):
			var width := w*.5-half_gap-.11
			for s: float in BOTH:
				if width > 0.:
					box(Vector3(s*(half_gap+width*.5+.022),y,0),width,.201,.11,vary(OAK))
		else:
			box(Y*y,w-.184,.201,.114,vary(OAK))
	if window:
		for y: float in [.92,1.75]:
			box(Y*y,half_gap*2+.21,.102,.26,PINE)
		box(Y*1.33,.041,.84,.06,BARK)
		box(Y*1.39,half_gap*2,.047,.06,BARK)
		for s: float in BOTH:
			box(Vector3(s*(half_gap-.059),1.34,.068),.12,.77,.043,BLUE,LINEN)
			beam(Vector3(.06,.29,s*.088),Vector3(w*.5-.16,.87,s*.088),.064,.104,BARK)
	elif is_door:
		var saved := frame
		frame *= Transform3D(Basis(Y,-PI*.49 if open else 0.),X*(-half_gap))
		var door_h := .77 if low else 1.98
		var n := 5 if low else 7
		for i in n:
			var x := (i+.5)*2*half_gap/n
			if gate:
				log_rod(Vector3(x,.127,0),Vector3(x,2.1,0),half_gap/n,vary(CEDAR))
			else:
				box(Vector3(x,.128+door_h*.5,0),half_gap*2/n-(.057 if low else .007),door_h,.087,vary(PINE if low else CEDAR))
		for s: float in BOTH:
			beam(Vector3(.065,.27,.082*s),Vector3(half_gap*2-.065,door_h-.031,.082*s),.059,.106,BARK)
			for y: float in [.25,door_h-.018]:
				box(Vector3(half_gap,y,.098*s),2*half_gap,.103,.045,BARK if low else IRON,METAL if not low else WOOD)
				for x: float in [.091,half_gap*2-.091]:
					rivet(Vector3(x,y,.121*s),s*Z,.026,BRASS)
			ring(Vector3(half_gap*2-.16,door_h*.58,s*.094),.061,.016,BRASS)
		frame = saved
	else:
		for s: float in BOTH:
			beam(Vector3(.119,1.21,s*.076),Vector3(w*.5-.092,2.151,s*.076),.083,.16,BARK)
			beam(Vector3(-.119,1.21,s*.076),Vector3(-w*.5+.092,2.151,s*.076),.083,.16,BARK)
			box(Vector3(0,1.11,s*.082),w,.126,.087,BARK)

func _stonework(kind: String, w: float) -> void:
	if kind in ["foundation","path"]:
		var path := kind == "path"
		var h := .11 if path else .34
		var n := 3 if path else 4
		var m := 3 if path else 4
		for i in n:
			for j in m:
				var p := Vector3(2.*((i+.5)/n-.5),.09-h*.5,CELL*((j+.5)/m-.5))
				masonry(p,2./n-.016,h,CELL/m-.017,ROCK if path else SLATE)
		if not path:
			for s: float in BOTH:
				box(Vector3(s*.829,.122,0),.137,.092,CELL,OAK)
	else:
		var n := 9 if kind == "stone_wall" else 3
		var h := RISE/9.
		var depth := .27 if n == 9 else .53
		box(Y*h*n*.5,w-.074,h*n-.12,depth*.78,SLATE,STONE)
		for j in n:
			var count := 4+j%2
			for i in count:
				var x := w*((i+.5)/count-.5)
				var color := ROCK if j+1 != n else SLATE
				masonry(Vector3(x,(j+.5)*h,0),w/count-.01,h-.012,depth+r(-.041,.038),color)
		if n == 3:
			for i in 10:
				pebble(Vector3(w*((i+.5)*.1-.5),.76,r(-.13,.13)),.3,.16,.28,MOSS,0,5)

func _stairs(w: float, d: float) -> void:
	var span := minf(1.32,w-.2)
	for i in 10:
		var y := (i+1)*RISE*.1 + .054
		var z := d*(.5-(i+.5)*.1)
		box(Vector3(0,y,z),span,.091,d*.124,vary(PINE))
		box(Vector3(0,y-.11,z-.068),span-.082,.165,.059,vary(OAK))
	for s: float in BOTH:
		var low := Vector3(s*(span*.5-.05),.04,.48*d)
		var high := Vector3(low.x,RISE,-d*.49)
		beam(low,high,.138,.21,BARK)
		beam(low+Y*.93,high+Y*.93,.097,.098,PINE)
		for i in 4:
			var p := low.lerp(high,i/3.)
			beam(p,p+Y*.979,.078,.078,OAK)
			tie(p+Y*.85,.055,Y,2)

func _roof(tile: bool, row: int, depth: int, data: Dictionary) -> void:
	# Subdivide the middle panel for odd spans. Neighbour count sets the
	# continuous pitch, so a house of any depth gets one shared ridge.
	var pitch := minf(.67,2.72/maxf(CELL*depth,1.))
	for s: float in BOTH:
		var from_edge := row if s > 0 else depth-row-1
		var span := minf(1.,depth*.5-from_edge)
		if span <= 0.: continue
		var eave := from_edge == 0
		var start := Vector3(0,RISE+pitch*from_edge*CELL,-CELL*(.5-.5*s))
		var end := start + Vector3(0,pitch*CELL*span,-s*CELL*span)
		for side: float in BOTH:
			if data.get("roof_right" if side > 0 else "roof_left",false): continue
			var off := X*side*.931
			var n := ceili(span * 9)
			for k in n:
				var pt := start.lerp(end,(k+.5)/n)+off
				var bottom := Vector3(pt.x,RISE-.053,pt.z)
				beam(bottom,pt,.092,CELL*span/n-.003,vary(BARK if tile else OAK))
			beam(start+off,end+off,.122,.141,BARK)
			if is_equal_approx(from_edge+span,depth*.5) and s > 0:
				beam(Vector3(.986*side,RISE,end.z),end+X*.986*side,.121,.112,BARK)
		if eave: start += (start-end).normalized()*.19
		var count := maxi(2,roundi(span*5))
		for i in count:
			var edge := start.lerp(end,float(i)/count)
			var inner := start.lerp(end,(i+1.)/count)
			var width := 8 if tile else 10
			for j in width:
				var x := ((j+.5)/width-.5)*2.
				var ahead := Vector3(x,.062,s*(.062+r(-.029,.029)))
				var col := vary(BRICK if tile else STRAW,.15)
				var outer := edge+ahead
				beam(outer,inner+X*x,2./width-.003,.121,col,STONE if tile else THATCH)
				if not tile:
					var h := Vector3(r(-.06,.06),.064,0)
					log_rod(outer+h+Z*s*r(.02,.089),inner+X*x+h,.026,vary(STRAW,.25),THATCH,.55,5)
		for j in 3:
			var off := Vector3((j-1)*.94,-.073,0)
			beam(start+off,end+off,.116,.145,BARK)
		if eave:
			box(start-Y*.102,2.,.143,.145,BARK)
		if from_edge+span >= depth*.5 and s > 0:
			log_rod(end+Y*.097-X,end+Y*.097+X,.117,SLATE if tile else OAK,STONE if tile else WOOD)
			if not tile:
				for x: float in [-.82,.82]: tie(end+Y*.096+X*x,.116,X)

func _awning() -> void:
	for s: float in BOTH:
		box(Vector3(s*.89,1.06,.04),.088,2.12,.09,BARK)
		beam(Vector3(s*.89,2.052,0),Vector3(s*.89,2.38,-CELL),.083,.07,OAK)
	for i in 9:
		var tint := RED if i%2 == 0 else SAND
		var x := (i-4)*.224
		var p := Vector3(x,2.106,.094)
		beam(p,Vector3(x,2.26,-CELL*.56),.223,.047,tint,LINEN)
		beam(Vector3(x,2.26,-CELL*.56),Vector3(x,2.407,-CELL),.223,.047,tint,LINEN)
		box(p-Y*.076,.223,.161,.044,tint,LINEN)
		log_rod(p-Y*.14-Z*.024,p-Y*.14+Z*.021,.11,tint,LINEN,1.,8)
	box(Vector3(0,2.41,-CELL),2.08,.083,.093,OAK)


func _leanto() -> void:
	for s: float in BOTH:
		var p := Vector3(s*.93,.016,.42)
		var peak := Vector3(s*.96,1.57,.26)
		log_rod(p,peak,.075,BARK,WOOD,.86)
		log_rod(peak+Z*.19+Y*.2,Vector3(s*.92,.044,-.88),.069,OAK)
		tie(peak,.116,X)
		log_rod(peak+Y*.068,Vector3(s*1.12,.016,.98),.015,CORD,REED)
		log_rod(Vector3(s*1.12,.016,.98),Vector3(s*1.132,.19,1.04),.035,BARK)
	log_rod(Vector3(-1.13,1.514,.29),Vector3(1.13,1.514,.29),.091,OAK)
	for i in 13:
		var a := Vector3((i-6)*.167,1.77+r(-.05,.06),.337)
		var b := Vector3(a.x,.027,-.93)
		beam(a,b,.167,.096,vary(STRAW),THATCH)
		for j in 3:
			var offset := Vector3(r(-.077,.077),.039,-.063)
			log_rod(a+offset+Y*r(0,.09),b+offset,r(.02,.04),vary(STRAW,.26),THATCH,.7,5)
	for i in 3:
		var p := Vector3(0,1.739,.302).lerp(Vector3(0,0,-1.075),.2+i*.3)
		log_rod(p-X*1.131,p+X*1.131,.037,BARK)
	box(Y*.072,1.71,.105,.924,SAND,LINEN,.05)
	for s: float in BOTH:
		box(Vector3(.709*s,.128,0),.059,.015,.914,RED,LINEN)

func _barrier(kind: String, w: float) -> void:
	match kind:
		"fence","railing":
			var rail := kind == "railing"
			for s: float in BOTH:
				var p := X*s*(w*.5-.065)
				log_rod(p-Y*.074,p+Y*1.02,.084,BARK)
				if rail:
					box(p+Y*1.015,.18,.063,.178,OAK)
					rivet(p+Y*1.045,Y,.031,BRASS)
				else:
					for h: float in [.34,.81]: tie(p+Y*h,.105,Y,2)
			for y: float in [.33,.817]:
				box(Y*y+Z*.064,w,.113,.073,vary(OAK))
			if rail:
				for j in 8: box(Vector3(w*((j+.5)/8.-.5),.57,0),.06,.48,.053,PINE)
				box(Y*.98,w,.077,.131,OAK)
			else:
				beam(Vector3(-w*.45,.279,.122),Vector3(w*.46,.886,.122),.044,.087,PINE)
		"palisade":
			var n := roundi(w/.225)
			for j in n:
				var p := X*w*((j+.5)/n-.5)+Z*r(-.032,.032)
				var h := r(1.98,2.33)
				var radius := w/n*.525
				log_rod(p-Y*.128,p+Y*h,radius,vary(OAK,.24),WOOD,.963)
				log_rod(p+Y*h,p+Y*(h+.312),radius,PINE,WOOD,.023,6)
			for y: float in [.41,1.724]:
				log_rod(Y*y+Z*.123-X*w*.5,Y*y+Z*.123+X*w*.5,.071,BARK)
				for x: float in BOTH: tie(Vector3(.37*w*x,y,.123),.078,X)
		_:
			var barricade := kind == "barricade"
			for j in 6:
				var p := X*w*((j+.5)/6.-.5)
				for s: float in BOTH:
					var end := p + Vector3(.062,1.12 if barricade else .636,s*.373)
					var start := p - Z*s*.267
					log_rod(start,end,.078,vary(BARK),WOOD,.71)
					log_rod(end,end+(end-start)*.197,.059,PINE,WOOD,.038)
			log_rod(Vector3(-w*.5,.275,0),Vector3(w*.5,.275,0),.103,OAK)
			if barricade:
				for s: float in BOTH:
					box(Vector3(0,.708,.173*s),w,.176,.093,CEDAR)
					tie(Vector3(w*.28*s,.708,.173*s),.109,X)

func _pier(kind: String, w: float, d: float) -> void:
	var walkway := kind == "boardwalk"
	var dock := kind == "dock"
	var jetty := kind == "jetty"
	var span := w if dock else minf(w,1.35 if jetty or walkway else 1.56)
	var h := .05 if walkway else .143
	platform(Y*h,span,d,8,ROCK.lerp(PINE,.44) if dock or jetty else OAK)
	for s: float in BOTH:
		var x := (span*.5-.078)*s
		box(Vector3(x,h-.104,0),.113,.152,d,BARK)
		if walkway: continue
		var y := .441 if dock else .793
		var prev := Vector3(x,y,-d*.442)
		for j: float in BOTH:
			var post := Vector3(x,y,j*d*.442)
			log_rod(post-Y*(y+.69),post+Y*.124,.084,BARK)
			tie(post,.091,Y,3)
		if not dock:
			for j in 6:
				var pt := Vector3(x,y-.128*sin((j+1)*PI/6.),d*.884*((j+1)/6.-.5))
				cord(prev,pt,.029)
				prev = pt
		elif s > 0:
			for j in 3:
				ring(Vector3(.513,.2+j*.03,.29),.157+j*.014,.023,CORD,Y,REED)

	if jetty:
		# Set this apart from a bridge with a cradle, rod, float and tackle.
		var p := Vector3(.529,.356,-.413)
		var tip := p+Vector3(.298,1.202,-.846)
		log_rod(p-Y*.165,tip,.031,OAK,WOOD,.25,6)
		tie(p+Y*.12,.041,Y,4)
		cord(tip,tip-Y*1.098,.009)
		log_rod(tip-Y*1.012,tip-Y*1.127,.045,RED,LINEN,.44)
		basket(Vector3(.322,.188,-.168),.178,.214)

func _tower() -> void:
	legs(Vector3.ZERO,1.82,4.03,1.56,.171)
	for s: float in BOTH:
		for j: float in BOTH:
			beam(Vector3(.85*s,.194,.78*j),Vector3(-.85*s,2.103,.78*j),.124,.128,OAK)
			beam(Vector3(.91*s,.12,.73*j),Vector3(.91*s,2.103,-.73*j),.12,.125,OAK)
			box(Vector3(0,2.205,j*.769),2.1,.175,.22,BARK)
			box(Vector3(0,3.063,j*.803),1.84,.143,.085,OAK)
			box(Vector3(j*.935,3.063,0),.086,.14,1.67,OAK)
			tie(Vector3(.912*s,3.848,.78*j),.125)
	platform(Y*2.34,2.19,1.933,9)
	for s: float in BOTH:
		log_rod(Vector3(s*.279,0,1.467),Vector3(s*.281,2.713,.89),.039,OAK)
	for i in 9:
		box(Vector3(0,.232+i*.248,1.435-i*.054),.609,.055,.072,PINE)
	gable(Y*3.987,2.385,2.236,.757)
