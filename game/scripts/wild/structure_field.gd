extends "res://scripts/wild/structure_mesh.gd"
## Cultivation and domestic animals. Stage, crop and water are independent.
const KINDS := ["plot","planter","well","beehive","nest_box","fish_trap",
	"cistern","rain_barrel","feeding_trough","water_trough","hayrack","salt_lick"]

func build(kind: String, data: Dictionary, stage: int) -> void:
	var stocked: bool = data.get("servings",0) > 0
	var filled: bool = data.get("reserve",0.) > 0.
	match kind:
		"plot","planter": _garden(kind == "planter",data,stage)
		"well","cistern": _well(kind == "well",filled)
		"rain_barrel":
			barrel(Y*.13,.416,.92,filled)
			for s: float in BOTH: box(Vector3(.205*s,.071,0),.138,.164,.714,BARK)
			log_rod(Z*.351+Y*.428,Z*.551+Y*.428,.036,BRASS,METAL)
			log_rod(Z*.551+Y*.389,Z*.551+Y*.437,.039,BRASS,METAL)
			box(Z*.499+Y*.49,.176,.044,.047,OAK)
			log_rod(Z*.495+Y*.428,Z*.495+Y*.49,.024,IRON,METAL)
		"beehive":
			bench(Vector3.ZERO,.92,.318,.843,4)
			lathe(Y*.319,[0.,.366,.43,.353,.603,.301,.739,.189,.809,.048],STRAW,REED,13)
			for j in 11:
				var rad := .379-(pow(maxf(j-5,0.)/6.,2)*.234)
				log_rod(Y*(.351+.067*j),Y*(.394+.067*j),rad,vary(CORD,.15),REED,1.,12)
			ring(Y*1.125,.074,.019,BARK,Z,REED)
			log_rod(Vector3(0,.451,.303),Vector3(0,.451,.39),.07,ASH,0)
			box(Vector3(0,.381,.411),.233,.036,.19,PINE)
		"nest_box":
			bench(Vector3.ZERO,.917,.424,.767)
			for s: float in BOTH:
				box(Vector3(s*.356,.664,0),.094,.503,.696,OAK)
			box(Vector3(0,.672,-.315),.722,.515,.058,BARK)
			box(Vector3(0,.474,.324),.768,.111,.062,PINE)
			gable(Y*.91,.939,.95,.264)
			for j in 13:
				var a := radial(j*TAU/13.)*.214
				var b := a.rotated(Y,1.47)
				log_rod(Y*.513+a+Z*.059,Y*.48+b+Z*.059,.018,vary(STRAW),REED)
			for j in 3:
				pebble(Vector3((j-1)*.114,.557,.141 if j%2 else .224),.118,.185,.126,SAND,0)
		"fish_trap": _fish_trap()
		"feeding_trough","water_trough","hayrack": _trough(kind,stocked)
		"salt_lick":
			masonry(Y*.119,.574,.316,.526)
			masonry(Y*.316,.484,.125,.449,SLATE)
			if stocked:
				pebble(Y*.431,.393,.22,.362,Color("efd6bc"),0)
				pebble(Vector3(.105,.533,.114),.18,.117,.132,Color("fff0dd"),0,5)
			else:
				box(Y*.381,.302,.01,.303,BARK,0)

func _well(open: bool, filled: bool) -> void:
	var radius := .587 if open else .722
	var h := .761 if open else 1.087
	stones(Vector3.ZERO,radius,12,4,h*.25,ROCK if open else BRICK)
	log_rod(Y*.027,Y*(h-.162),radius-.075,ASH,0,1.,12)
	if open or filled:
		log_rod(Y*(h-.164),Y*(h-.116),radius-.083,POOL,WATER,1.,12)
	if not open:
		for s: float in BOTH:
			ring(Y*(h*.5+s*.371),radius+.142,.042,IRON,Y,METAL,14)
		stones(Y*h,radius,12,1,.132,SLATE)
		return
	for s: float in BOTH:
		box(Vector3(s*.679,1.078,0),.117,2.2,.127,BARK)
		beam(Vector3(s*.674,1.733,0),Vector3(s*.388,2.117,0),.093,.117,OAK)
		tie(Vector3(s*.671,1.917,0),.086,Y)
	gable(Y*2.037,1.782,1.611,.473,BRICK,true)
	log_rod(Vector3(-.864,1.486,0),Vector3(.85,1.486,0),.073,PINE)
	tie(Y*1.486,.092,X,9)
	cord(Y*1.482+Z*.1,Y*.956+Z*.1)
	ring(Y*.861+Z*.1,.119,.013,IRON)
	barrel(Y*.569+Z*.1,.147,.257)
	box(Vector3(.861,1.343,0),.069,.316,.08,BARK)
	log_rod(Vector3(.858,1.224,0),Vector3(1.048,1.224,0),.032,PINE)

func _fish_trap() -> void:
	for i in 4:
		var t := i/3.
		var z := t*.921-.448
		var radius := lerpf(.261,.374,t)
		ring(Vector3(0,.303,z),radius,.026,CORD,Z,REED,12)
	for i in 19:
		var v := Vector3(cos(i*TAU/19.),sin(i*TAU/19.),0)
		var a := Y*.303+v*.261-Z*.446
		var b := Y*.303+v*.374+Z*.467
		cord(a,b,.022,vary(OAK))
		cord(b,Y*.303+v*.097+Z*.141,.013,vary(CORD))
		cord(a,Y*.303-Z*.446,.013,BARK)
	cord(Vector3(0,.61,-.219),Vector3(.49,.128,-.487))
	pebble(Vector3(.491,.134,-.487),.303,.263,.287)

func _trough(kind: String, stocked: bool) -> void:
	var rack := kind == "hayrack"
	var water := kind == "water_trough"
	var h := .914 if rack else .546
	var tint := ROCK if water else OAK
	legs(Vector3.ZERO,1.24,h,.402,.085,BARK)
	box(Y*.226,1.35,.087,.488,tint)
	for s: float in BOTH:
		box(Vector3(s*.623,h*.5+.105,0),.081,h-.147,.588,tint)
		if rack:
			box(Vector3(0,h,s*.341),1.338,.098,.083,PINE)
			for i in 8:
				beam(Vector3((i-3.5)*.164,.194,s*.197),Vector3((i-3.5)*.164,h,s*.342),.044,.051,vary(OAK))
		else:
			box(Vector3(0,.396,s*.246),1.317,.311,.075,tint,STONE if water else WOOD)
			box(Vector3(0,.544,s*.262),1.347,.058,.081,BLUE if water else PINE)
	if not stocked: return
	if water: box(Y*.449,1.189,.071,.423,POOL,WATER)
	elif rack:
		box(Y*.631,1.101,.726,.475,STRAW,REED,.056)
		for i in 32:
			var p := Vector3(r(-.48,.48),.399,r(-.172,.172))
			log_rod(p,p+Vector3(r(-.135,.135),r(.62,.831),r(-.166,.166)),.049,vary(STRAW,.22),REED,.417,5)
	else:
		for i in 10: pebble(Vector3((i-4.5)*.11,.451,r(-.054,.054)),.244,.217,.318,STRAW,REED,6)

func _garden(raised: bool, data: Dictionary, stage: int) -> void:
	var w := 1.38 if raised else 1.94
	var d := .727 if raised else 1.48
	var h := .447 if raised else .103
	var wet: bool = data.get("wet",false)
	var soil := Color("4c3529") if wet else Color("895a37")
	if raised:
		legs(Vector3.ZERO,w-.032,h+.061,d-.026,.09)
		for s: float in BOTH:
			for j in 3:
				var y := .14+j*.128
				box(Vector3(0,y,d*s*.5),w,.125,.057,vary(OAK))
				box(Vector3(w*s*.5,y,0),.062,.125,d,vary(CEDAR))
				rivet(Vector3((w*.5-.076)*s,y,d*.5+.029))
	box(Y*(h*.5),w-.048,h,d-.04,soil,0)
	var rows := 2 if raised else 3
	var cols := 3 if raised else 4
	for j in rows:
		var z := d*((j+.5)/rows-.5)
		box(Vector3(0,h+.004,z),w-.104,.078,d/rows*.741,vary(soil),0,.037)
		for i in cols:
			var base := Vector3(w*((i+.5)/cols-.5)+r(-.035,.035),h+.038,z+r(-.047,.047))
			if data.has("crop"): _crop(base,data.crop,stage)
			else:
				pebble(base,.13,.064,.093,soil.lightened(.11),0,5)
				if wet: pebble(base+X*.123,.083,.018,.149,POOL,WATER,5)

func _crop(p: Vector3, crop: String, stage: int) -> void:
	var g := float(stage)/3.
	var ready := stage == 3
	if crop == "grain" or crop == "flax":
		var flax := crop == "flax"
		for i in 4:
			var base := p+radial(TAU*i/4.)*.071
			var head := base+Vector3(r(-.077,.077),r(.645,.834)*g,r(-.06,.06))
			var tint := GOLD if ready and not flax else GREEN
			cord(base,head,.013,tint)
			if ready:
				if flax: pebble(head,.098,.063,.099,Color("a297ec"),0,5)
				else: log_rod(head-Y*.12,head+Y*.082,.046,vary(STRAW),REED,.49,5)
		foliage(p,.334*g,4,GREEN if flax or not ready else STRAW)
	elif crop == "beans":
		cord(p,p+Y*.833,.016,OAK)
		for i in stage:
			foliage(p+Y*(.077+i*.189),.219,5)
			if ready:
				var tip := p+Vector3(.081,.331+i*.194,.065)
				log_rod(tip,tip+Vector3(.031,-.16,0),.031,Color("b3b950"),0,.57,5)
	else:
		foliage(p,.368*g,7,MOSS if crop == "tuber" else GREEN)
		if not ready: return
		match crop:
			"squash":
				var center := p+Vector3(.106,.094,.081)
				for i in 5: pebble(center+radial(i*TAU/5.)*.059,.144,.192,.147,Color("e88921"),0,5)
				log_rod(center,center+Y*.149,.029,BARK,WOOD,.67)
			"tuber": pebble(p+X*.14,.151,.109,.158,Color("c28869"),0,6)
			"herb":
				for i in 3:
					var tip := p+Vector3(r(-.14,.14),r(.354,.474),r(-.14,.14))
					cord(p,tip,.012,GREEN)
					pebble(tip,.094,.072,.088,RED if i else SAND,0,5)
