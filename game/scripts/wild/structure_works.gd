extends "res://scripts/wild/structure_mesh.gd"
## Stations, hand tools, rigging and loaded process racks.
const KINDS := ["workbench","herb_table","knapping_stone","loom","tanning_rack",
	"drying_rack","smokehouse","jars","butcher_block","grain_mill","anvil",
	"oven","kiln","forge","bakery","smithy","shipyard"]

func build(kind: String, busy: bool) -> void:
	match kind:
		"workbench","herb_table": _shop(kind == "herb_table")
		"knapping_stone":
			pebble(Y*.179,.91,.485,.688,SLATE,STONE,9)
			masonry(Y*.473,.918,.182,.674,ROCK,false)
			pebble(Vector3(.156,.611,.018),.246,.167,.149,ASH,METAL)
			for i in 6:
				pebble(Vector3(r(.018,.346),.582,r(-.212,.194)),.09,.048,.079,SLATE,STONE,5)
			log_rod(Vector3(-.364,.614,.272),Vector3(-.204,.616,-.193),.036,OAK)
			pebble(Vector3(-.197,.644,-.178),.242,.207,.173,SLATE)
			tie(Vector3(-.211,.613,-.11),.055,Z)
		"loom": _loom()
		"tanning_rack","drying_rack","smokehouse": _rack(kind,busy)
		"jars":
			platform(Y*.063,1.445,.789,4,CEDAR)
			for i in 3:
				pot(Vector3((i-1)*.452,.102,.12 if i==1 else -.128),.464,.721 if i==1 else .592,BLUE if i==1 else BRICK,true)
		"butcher_block": _butcher()
		"grain_mill": _mill()
		"anvil": _anvil(Vector3.ZERO)
		"oven","bakery","kiln": _oven(kind)
		"forge","smithy": _forge(kind == "smithy")
		"shipyard": _shipyard()

func _mallet(p: Vector3) -> void:
	log_rod(p+Vector3(-.23,0,.097),p+Vector3(.192,0,-.091),.027,OAK)
	beam(p+Vector3(.14,0,-.197),p+Vector3(.239,0,.012),.089,.103,IRON,METAL)
	tie(p+Vector3(-.144,0,.054),.028,Vector3(.923,0,-.385),4)

func _shop(herbal: bool) -> void:
	bench(Vector3.ZERO,1.694,.832,.816)
	platform(Y*.193,1.43,.516,3,OAK)
	for s: float in BOTH:
		box(Vector3(.71*s,1.164,-.317),.078,.741,.087,BARK)
	box(Vector3(0,1.432,-.313),1.587,.073,.239,PINE)
	if herbal:
		# Herbariums have a high drying rail and a pestle.
		for i in 4:
			var p := Vector3((i-1.5)*.364,1.479,-.321)
			pot(p,.196,.223,CLAY if i%2 else BLUE)
			foliage(p+Y*.217,.259)
			if i < 2: continue
			cord(p-Y*.028,p-Y*.217)
			foliage(p-Y*.383,.211,6,MOSS)
		lathe(Vector3(-.359,.832,.122),[0.,.116,.102,.139,.19,.182],ROCK,STONE)
		log_rod(Vector3(-.359,1.014,.122),Vector3(-.359,1.031,.122),.147,DARK,0)
		log_rod(Vector3(-.359,1.014,.122),Vector3(-.51,1.259,.189),.048,SLATE,STONE)
		basket(Vector3(.361,.831,.087),.218,.216)
		for i in 6:
			var p := Vector3(.362+r(-.136,.136),1.073,r(.038,.207))
			pebble(p,.106,.094,.105,RED if i%2 else GOLD,0)
		pot(Vector3(.411,.237,.014),.327,.398,BRICK,true)
	else:
		box(Vector3(0,1.124,-.339),1.391,.328,.068,BARK)
		for i in 5:
			var p := Vector3((i-2)*.237,1.162,-.239)
			log_rod(p-Y*.169,p+Y*.143,.029,vary(PINE))
			box(p+Y*.086,.186 if i%2 else .091,.087,.059,STEEL,METAL)
			rivet(p+Y*.107+Z*.032,Z,.018,BRASS)
		for i in 3:
			var p := Vector3(-.561+.193*i,1.474,-.292)
			log_rod(p,p+Y*.141,.065,BARK)
			tie(p+Y*.072,.075,Y,4,RED if i%2 else CORD)
		_mallet(Vector3(.075,.885,.123))
		box(Vector3(-.604,.86,.148),.246,.103,.351,IRON,METAL)
		log_rod(Vector3(-.605,.832,.204),Vector3(-.605,.832,.512),.046,STEEL,METAL)
		log_rod(Vector3(-.737,.746,.513),Vector3(-.473,.927,.513),.022,IRON,METAL)
		split_wood(Vector3(.331,.236,0),.44,3)

func _loom() -> void:
	for s: float in BOTH:
		box(Vector3(.604*s,.882,-.03),.116,1.791,.111,OAK)
		box(Vector3(.604*s,.081,0),.19,.161,.938,BARK)
		beam(Vector3(.604*s,.111,.409),Vector3(.604*s,.677,0),.088,.103,OAK)
		tie(Vector3(.604*s,1.552,0),.088)
	for y: float in [.339,1.596]:
		log_rod(Vector3(-.798,y,.047),Vector3(.798,y,.047),.066,BARK)
	for i in 22:
		var x := (i-10.5)*.041
		cord(Vector3(x,.337,.102),Vector3(x,1.614,.101),.011,CORD if i%3 else RED)
	for i in 11:
		var tint := BLUE
		if i in [1,9]: tint = SAND
		if i in [3,7]: tint = RED
		box(Vector3(0,.431+i*.056,.109),.916,.055,.054,tint,LINEN)
	box(Vector3(0,1.139,.152),1.19,.066,.053,PINE)
	log_rod(Vector3(-.491,.354,.094),Vector3(.491,.354,.094),.098,BLUE,LINEN)
	for s: float in BOTH: tie(Vector3(.391*s,.354,.094),.093,X,2)

func _rack(kind: String, busy: bool) -> void:
	var smoke := kind == "smokehouse"
	var tanning := kind == "tanning_rack"
	var w := .63 if smoke else .887
	if smoke:
		legs(Vector3.ZERO,w*2,1.689,.916)
		for i in 8:
			var y := .132+i*.199
			box(Vector3(0,y,-.447),1.309,.19,.104,vary(BARK))
			for s: float in BOTH: box(Vector3(.619*s,y,0),.077,.19,1.005,vary(CEDAR))
		gable(Y*1.636,1.56,1.333,.417)
		log_rod(Vector3(-.326,1.768,-.141),Vector3(-.326,2.294,-.141),.122,SLATE,STONE)
		for i in 4: box(Vector3(.431,.211+i*.371,.456),.381,.368,.065,vary(OAK))
		stones(Vector3.ZERO,.29,8,1,.141)
		for i in 7: pebble(Y*.102+radial(i*TAU/7.)*.167,.133,.13,.163,ASH,0)
	else:
		for s: float in BOTH:
			for j: float in BOTH:
				log_rod(Vector3(w*s,.016,.434*j),Vector3(w*s,1.637,-.047*j),.059,vary(BARK),WOOD,.863)
			tie(Vector3(w*s,1.439,0),.115)
			box(Vector3(w*s,.326,0),.054,.064,.729,OAK)
	for y: float in ([.261,1.487] if tanning else [.797,1.487]):
		log_rod(Vector3(-w-.109,y,0),Vector3(w+.106,y,0),.059,OAK)
	if tanning:
		for s: float in BOTH:
			log_rod(Vector3(s*w,.238,0),Vector3(s*w,1.492,0),.042,OAK)
		# Pelt stretched from shaped quarters, with visible lacings to the frame.
		var outline := [Vector2(.21,.493),Vector2(.438,.297),Vector2(.667,.473),
			Vector2(.745,.341),Vector2(.516,.174),Vector2(.46,-.123),
			Vector2(.697,-.377),Vector2(.607,-.498),Vector2(.336,-.298),Vector2(.152,-.387)]
		var rim: Array[Vector3] = []
		for s: float in BOTH:
			for i in outline.size():
				var uv: Vector2 = outline[i if s > 0 else outline.size()-1-i]
				rim.append(Vector3(uv.x*s,.874+uv.y,.041))
		var center := Vector3(0,.874,.074)
		for i in rim.size():
			var a := rim[i]
			var b := rim[(i+1)%rim.size()]
			var anchor := Vector3(a.x,.874+.615*signf(a.y-.874),.038)
			if absf(a.x) > .455: anchor = Vector3(.874*signf(a.x),a.y,.018)
			cord(anchor,a if busy else anchor.lerp(a,.436))
			if busy:
				face(center,b,a,a,CLAY,LINEN)
				face(center,a,b,b,CEDAR,LINEN)
				cord(a,b,.014,PINE)
				rivet(a.lerp(center,.072),Z,.018,DARK)
	else:
		for j in 2:
			for i in 6:
				var x := (i-2.5)*w*.292
				var p := Vector3(x,.807+j*.683,.023)
				cord(p,p-Y*.168,.014)
				if not busy or i == j: continue
				lathe(p-Y*.491,[0.,.022,.091,.067,.261,.084,.392,.034],vary(RED if j else CEDAR),LINEN,6,Vector2(1.,.47))
				tie(p-Y*.131,.04,Y,2)

func _butcher() -> void:
	legs(Vector3.ZERO,.768,.662,.475,.138)
	box(Y*.702,1.054,.27,.769,OAK)
	for i in 7:
		box(Vector3((i-3)*.144,.859,0),.141,.056,.742,vary(PINE))
	for s: float in BOTH:
		box(Vector3(0,.653,s*.391),1.045,.064,.036,IRON,METAL)
		for j: float in BOTH: rivet(Vector3(.421*j,.658,.411*s),Z*s,.023,BRASS)
	box(Vector3(.074,.961,.054),.329,.183,.028,STEEL,METAL)
	box(Vector3(.075,.909,.055),.334,.03,.034,Color("d6d8ce"),METAL)
	log_rod(Vector3(.157,1.027,.056),Vector3(.418,1.237,.043),.033,BARK)
	pebble(Vector3(-.274,.964,-.092),.293,.168,.288,RED,0)

func _mill() -> void:
	bench(Vector3.ZERO,1.338,.587,.826)
	var center := Vector3(-.171,.587,0)
	log_rod(center,center+Y*.159,.389,ROCK,STONE,1.,14)
	log_rod(center+Y*.154,center+Y*.208,.362,SLATE,STONE,1.,14)
	log_rod(center+Y*.207,center+Y*.392,.386,ROCK,STONE,.928,14)
	log_rod(center+Y*.39,center+Y*.414,.08,ASH,0)
	log_rod(center+Y*.366,center+Y*.531,.048,BARK)
	box(center+Vector3(0,.467,0),.822,.089,.088,BARK)
	log_rod(center+Vector3(-.317,.476,0),center+Vector3(-.317,.719,0),.042,PINE)
	basket(Vector3(.408,.583,.067),.182,.238)
	pebble(Vector3(.407,.824,.069),.319,.083,.322,GOLD,REED)
	pot(Vector3(.368,0,.552),.296,.306,SAND)


func _anvil(p: Vector3) -> void:
	lathe(p,[0.,.34,.146,.294,.572,.277],BARK,WOOD,10)
	for h: float in [.146,.447]:
		log_rod(p+Y*h,p+Y*(h+.064),.3,IRON,METAL,1.,10)
	box(p+Y*.612,.517,.086,.357,IRON,METAL)
	box(p+Y*.721,.302,.17,.236,IRON,METAL)
	box(p+Y*.831,.581,.114,.31,IRON,METAL)
	box(p+Y*.904,.604,.053,.331,STEEL,METAL)
	log_rod(p+Vector3(.248,.829,0),p+Vector3(.597,.88,0),.117,IRON,METAL,.074)
	_mallet(p+Vector3(-.047,.973,0))

func _oven(kind: String) -> void:
	var kiln := kind == "kiln"
	var bakery := kind == "bakery"
	var y := .095 if kiln else .592
	if not kiln:
		for j in 3:
			for i in 3:
				masonry(Vector3((i-1)*.434,.09+j*.188,0),.427,.185,1.125,ROCK)
		box(Y*.589+Z*.079,1.421,.096,1.372,SLATE,STONE)
		lathe(Y*.587,[0.,.624,.316,.61,.47,.529,.636,.376,.709,.187],CLAY,0,14)
		lathe(Vector3(0,1.109,-.167),[0.,.142,.431,.126,.449,.163,.506,.166],BRICK,STONE)
		log_rod(Vector3(0,1.603,-.167),Vector3(0,1.623,-.167),.097,ASH,0)
	else:
		lathe(Vector3.ZERO,[0.,.707,.474,.651,.845,.579,1.289,.349,1.622,.209,1.677,.234],BRICK,0,14)
		for a in [[.49,.667],[.859,.588],[1.491,.289],[1.621,.268]]:
			log_rod(Y*a[0],Y*(a[0]+.075),a[1],ROCK,STONE,.967,14)
		log_rod(Y*1.693,Y*1.704,.18,ASH,0)
	# Vaulted mouth with individual wedge stones and recessed charcoal.
	var origin := Vector3(0,y+.075,.596 if not kiln else .68)
	log_rod(origin-Z*.146,origin+Z*.036,.247 if kiln else .274,ASH,0,1.,12)
	box(origin+Y*.036,.529,.19,.067,ASH,0)
	for i in 9:
		var angle := PI*i/8.
		var saved := frame
		frame = Transform3D(Basis(Z,angle),origin+Vector3(cos(angle)*.32,sin(angle)*.32,.016))
		box(Vector3.ZERO,.123,.111,.158,vary(BRICK if not kiln else ROCK),STONE)
		frame = saved
	for i in 3:
		var p := origin+Vector3((i-1)*.112,-.015,0)
		log_rod(p-Z*.159,p+Z*.096,.056,DARK,WOOD)
	if bakery:
		legs(Vector3.ZERO,2.19,1.885,1.04,.111)
		gable(Y*1.819,2.593,1.754,.495,BRICK,true)
		bench(X*.842, .61,.711,.829)
		for i in 3: pebble(Vector3(.826,.769,(i-1)*.212),.29,.138,.184,vary(STRAW),REED)
		basket(Vector3(-.787,.021,.414),.274,.421)
		for i in 3:
			log_rod(Vector3(-.826,.383,.311+i*.114),Vector3(-.804+r(-.1,.1),r(.712,.869),.299+i*.154),.084,STRAW,REED,.82)
		log_rod(Vector3(-.869,0,-.081),Vector3(-.833,1.05,.192),.036,OAK)
		box(Vector3(-.843,1.154,.217),.242,.284,.037,PINE)

func _forge(large: bool) -> void:
	for j in 3:
		for i in 3:
			masonry(Vector3((i-1)*.436,.111+j*.223,.061),.428,.217,1.11,SLATE)
	for i in 6:
		for j in 3:
			masonry(Vector3((j-1)*.42,.758+i*.211,-.439),.414,.202,.277,BRICK)
	box(Y*.692,1.408,.123,1.297,IRON,METAL)
	stones(Vector3(0,.735,.132),.463,12,1,.176,SLATE)
	for i in 19:
		var p := Vector3(0,.796,.119)+radial(i*TAU/19.)*r(.132,.367)
		pebble(p,.178,.157,.171,ASH,0,5)
	# Bellows with timber cheeks, leather pleats and a brass tuyere.
	for i in 6:
		var spread := sin(i*PI/5.)
		box(Vector3(-.778,.75+i*.064,.054),.599,.058,.534+.128*spread,BARK if i%2 else CEDAR,LINEN)
	for y: float in [.701,1.12]:
		box(Vector3(-.822,y,.069),.703,.069,.611,OAK)
		log_rod(Vector3(-1.,y,.071),Vector3(-1.414,y,.071),.049,BARK)
	log_rod(Vector3(-.661,.919,.124),Vector3(-.334,.887,.122),.084,BRASS,METAL,.571)
	if large:
		_anvil(Vector3(.927,0,.472))
		box(Vector3(0,1.893,-.172),1.46,.189,1.061,SLATE,STONE)
		lathe(Vector3(0,1.986,-.241),[0.,.556,.334,.276,.752,.243,.843,.319],BRICK,STONE,8)
		log_rod(Vector3(0,2.823,-.241),Vector3(0,2.839,-.241),.208,ASH,0)
		for s: float in BOTH: box(Vector3(s*.634,1.173,.31),.111,1.349,.121,IRON,METAL)

func _shipyard() -> void:
	platform(Y*.114,3.294,1.782,10,OAK)
	for s: float in BOTH:
		for j: float in BOTH:
			beam(Vector3(1.428*s,.16,.521*j),Vector3(1.421*s,1.847,0),.131,.116,BARK)
		box(Vector3(1.421*s,.527,0),.172,.124,1.41,OAK)
		tie(Vector3(1.423*s,1.77,0),.129,X)
	log_rod(Vector3(-1.679,1.816,0),Vector3(1.697,1.816,0),.095,OAK)
	for s: float in BOTH:
		tie(Vector3(s*.998,1.818,0),.122,X,4)
		for j: float in BOTH: cord(Vector3(s*.998,1.815,0),Vector3(s*.998,.851,j*.342),.021)
	for i in 9:
		var t := (i-4)*.25
		var p := Vector3(t*1.217,.414+.417*pow(t,2),0)
		var span := .074+.531*(1.-pow(t,2))
		for s: float in BOTH:
			beam(p,p+Vector3(0,.394,span*s),.067,.075,vary(PINE))
		if i == 8: continue
		var b := Vector3((t+.25)*1.217,.414+.417*pow(t+.25,2),0)
		beam(p,b,.094,.092,BARK)
		for j: float in BOTH:
			var offset := Vector3(0,.393,span*j)
			var end := Vector3(0,.393,(.074+.531*(1.-pow(t+.25,2)))*j)
			beam(p+offset,b+end,.114,.092,OAK)
			beam(p+offset*.49,b+end*.49,.117,.088,CEDAR)
	for i in 3:
		ring(Vector3(.839,.207+i*.043,.681),.201+i*.012,.027,CORD,Y,REED)
