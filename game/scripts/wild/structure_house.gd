extends "res://scripts/wild/structure_mesh.gd"
## Quarters, carved furnishings, firelight and fieldcraft.
const KINDS := ["bed","table","bench","chair","rug","shelf","wardrobe","chest",
	"basket_store","woodpile","pile","sledge","cellar","banner","totem",
	"campfire","firepit","hearth","torch_stand","planted_torch","brazier",
	"lamp","snare","pit_trap","deadfall"]

func build(kind: String, data: Dictionary) -> void:
	match kind:
		"bed": _bed()
		"table","bench","chair": _furniture(kind)
		"chest": _chest(Vector3.ZERO)
		"wardrobe","shelf": _cabinet(kind == "wardrobe")
		"rug": _rug()
		"banner","totem": _landmark(kind == "banner")
		"cellar": _cellar()
		"basket_store":
			basket(Vector3.ZERO,.389,.662)
			lathe(Y*.661,[0.,.391,.048,.394,.116,.205],STRAW,REED,12)
			ring(Y*.786,.068,.021,BARK,Z,WOOD)
		"pile":
			split_wood(-X*.26,.772,3)
			basket(X*.218+Z*.062,.245,.324)
			for i in 5: pebble(Vector3(.218+r(-.14,.14),.347,r(-.086,.205)),.147,.151,.174)
			pot(Vector3(.164,0,-.314),.278,.37,BRICK,true)
		"woodpile":
			legs(Vector3.ZERO,1.56,1.13,.743)
			platform(Y*.094,1.66,.873,4)
			split_wood(Y*.136,.837,7)
			for s: float in BOTH:
				box(Vector3(.78*s,1.068,0),.099,.107,1.,OAK)
				tie(Vector3(.78*s,1.019,.369),.084)
			gable(Y*1.185,1.737,1.181,.392,ROCK,true)
		"sledge":
			for s: float in BOTH:
				var runner := Vector3(s*.403,.073,.701)
				log_rod(runner-Z*1.563,runner,.071,BARK)
				log_rod(runner,runner+Vector3(0,.172,.217),.072,BARK)
				tie(runner,.074,Z)
				cord(runner+Vector3(0,.184,.219),Vector3(0,.127,1.354))
				for j: float in BOTH:
					log_rod(Vector3(s*.395,0,.637*j),Vector3(s*.485,.554,.664*j),.044,OAK)
				box(Vector3(s*.437,.392,0),.056,.178,1.497,OAK)
			platform(Y*.169,1.021,1.478,7,PINE)
		"campfire","firepit","hearth","brazier": _fire(kind)
		"lamp","torch_stand","planted_torch": _light(kind)
		"snare","pit_trap","deadfall": _trap(kind,data.get("sprung",false))

func _furniture(kind: String) -> void:
	match kind:
		"table":      # a split trunk on stones
			for s: float in BOTH:
				for j in 3: masonry(Vector3(.52*s,.12+j*.21,0),.44-.04*j,.23,.56-.04*j)
			platform(Y*.75,1.61,.853,3,PINE,.13)
			pot(Vector3(.12,.82,-.14),.245,.27,CLAY)
			pebble(Vector3(-.42,.85,.1),.24,.08,.2,SLATE)
			basket(Vector3(.55,.81,.12),.15,.14)
		"bench":
			for s: float in BOTH: log_rod(Vector3(s*.52,0,0),Vector3(s*.52,.36,0),.17,BARK,FIREWOOD,.95,9)
			platform(Y*.415,1.53,.42,1,PINE,.16)
		"chair":      # a stump with a skin over it
			log_rod(Vector3.ZERO,Y*.42,.27,BARK,WOOD,.9,10)
			for i in 5: log_rod(radial(i*TAU/5.)*.2+Y*.09,radial(i*TAU/5.)*.37,.06,BARK,WOOD,.5,5)
			pelt(Y*.425,.74,.72,BLUE,.035)

func _bed() -> void:
	# A low frame of poles, a heap of dry reed, and skins
	for s: float in BOTH:
		log_rod(Vector3(-1.01,.13,.47*s),Vector3(1.01,.13,.47*s),.085,BARK,WOOD,.92)
		log_rod(Vector3(.93*s,.2,-.54),Vector3(.93*s,.2,.54),.07,OAK)
		for j: float in BOTH: tie(Vector3(.93*s,.17,.47*j),.1,X,3)
	for i in 26:
		var p := Vector3(r(-.8,.8),r(.13,.24),r(-.36,.36))
		log_rod(p-X*r(.12,.3),p+Vector3(r(.1,.3),r(-.02,.03),r(-.12,.12)),.035,vary(STRAW,.24),THATCH,.6,5)
	box(Y*.19,1.8,.12,.86,STRAW,THATCH,.05)
	pelt(Vector3(.18,.29,0),1.75,1.2,BLUE,.07)
	pelt(Vector3(.5,.36,.06),1.05,1.08,CEDAR,.05)
	log_rod(Vector3(-.74,.33,-.33),Vector3(-.74,.33,.33),.12,SAND,LINEN,.95,8)

func _rug() -> void:
	pelt(Y*.105,2.0,1.36,BLUE,.03)
	pelt(Y*.125,1.45,.95,BLUE.darkened(.22),.02)

func _chest(p: Vector3) -> void:
	# Bent bark on a frame of poles, laced shut
	for s: float in BOTH: log_rod(p+Vector3(-.55,.07,.24*s),p+Vector3(.55,.07,.24*s),.06,BARK)
	box(p+Y*.34,1.08,.44,.6,CEDAR,WOOD,.09)
	for i in 5:
		var a := (i+.5)*PI/5.
		box(p+Vector3(0,.55+.13*sin(a),.27*cos(a)),1.16,.07,.2,vary(OAK))
	for x: float in [-.36,0.,.36]:
		for s: float in BOTH:
			cord(p+Vector3(x-.05,.13,.315*s),p+Vector3(x+.05,.56,.315*s),.015)
			cord(p+Vector3(x+.05,.13,.315*s),p+Vector3(x-.05,.56,.315*s),.015)
	log_rod(p+Vector3(-.07,.55,.35),p+Vector3(.07,.55,.35),.022,BRASS,0,.7,6)

func _cabinet(closet: bool) -> void:
	if closet:      # clothes hang from a rail
		for s: float in BOTH:
			for j: float in BOTH: log_rod(Vector3(.58*s,0,.27*j),Vector3(.6*s,1.78,-.04*j),.045,BARK,WOOD,.85)
			tie(Vector3(.6*s,1.62,0),.09,X)
		log_rod(Vector3(-.78,1.64,0),Vector3(.78,1.64,0),.05,OAK)
		for i in 4:
			var x := (i-1.5)*.31
			var long := r(.75,1.1)
			for s: float in BOTH:
				beam(Vector3(x,1.68,.05*s),Vector3(x+r(-.03,.03),1.68-long,.13*s),.27,.035,vary(BLUE if i%2 else CEDAR),LINEN)
			for k in 5: cord(Vector3(x-.1+k*.05,1.69-long,.12),Vector3(x-.1+k*.05,1.6-long,.14),.011,SAND)
		basket(Vector3(-.2,0,0),.22,.3)
		return
	legs(Vector3.ZERO,1.09,1.8,.481)
	for i in 6:
		box(Vector3((i-2.5)*.187,.89,-.231),.184,1.625,.061,vary(BARK))
	for i in 4:
		var y := .174+i*.546
		box(Y*y,1.241 if i != 3 else 1.337,.086,.594 if i != 3 else .68,vary(PINE))
		if i == 3 or closet: continue
		for j in 3:
			var p := Vector3((j-1)*.309,y+.043,r(-.047,.041))
			if i == 0: basket(p,.147,.222)
			elif i == 1: pot(p,.235,r(.266,.432),vary(BRICK),true)
			else: pot(p,.19,r(.264,.338),vary(BLUE))
	if closet:
		for s: float in BOTH:
			box(Vector3(s*.54,.937,0),.092,1.573,.537,OAK)
			box(Vector3(s*.273,.974,.304),.526,1.553,.075,CEDAR)
			box(Vector3(s*.273,.973,.347),.386,1.398,.034,OAK)
			for y: float in [.44,1.51]:
				box(Vector3(.423*s,y,.378),.288,.063,.022,IRON,METAL)
				rivet(Vector3(.451*s,y,.394),Z,.025,BRASS)
			ring(Vector3(s*.111,.951,.394),.048,.013,BRASS)
	else:
		pot(Vector3(.365,1.86,0),.271,.244,BLUE)
		foliage(Vector3(.365,2.089,0),.272)

func _cellar() -> void:
	for s: float in BOTH:
		for i in 4:
			masonry(Vector3(s*.747,.135,(i-1.5)*.381),.239,.36,.375,SLATE)
			masonry(Vector3((i-1.5)*.316,.127,s*.63),.31,.339,.214)
	box(Y*.248,1.347,.164,1.247,ASH)
	for i in 7:
		box(Vector3((i-3)*.173,.32,0),.169,.116,1.24,vary(OAK))
	for s: float in BOTH:
		box(Vector3(0,.388,s*.387),1.181,.058,.079,IRON,METAL)
		for j: float in BOTH: rivet(Vector3(.525*j,.421,s*.387),Y,.027,BRASS)
	ring(Vector3(.458,.411,0),.077,.015,BRASS,Y)
	for i in 3: pebble(Vector3(-.668,.321,r(-.392,.32)),.232,.163,.256,Color("b0d9d6"),WATER)


func _landmark(flag: bool) -> void:
	masonry(Y*.091,.536,.253,.532)
	if flag:
		log_rod(Y*.153,Y*2.512,.07,BARK,WOOD,.738)
		log_rod(X*-.593+Y*2.279,X*.593+Y*2.279,.046,PINE)
		log_rod(Y*2.389,Y*2.648,.108,BRASS,METAL,.034)
		for i in 9:
			var x := (i-4)*.098
			var z := .081+.034*cos(i*1.42)
			var h := 1.141+absf(x)*.58
			var tint := SAND if i in [0,8] else RED
			box(Vector3(x,2.24-h*.5,z),.103,h,.063,tint,LINEN)
			if i%2 == 0: cord(Vector3(x,2.193,z),Vector3(x,2.306,0))
		for a: float in BOTH:
			for b: float in BOTH:
				beam(Vector3(a*.232,1.734,.165),Vector3(0,1.734+b*.316,.165),.061,.019,SAND,LINEN)
		box(Vector3(0,1.734,.166),.095,.2,.043,GOLD,LINEN)
	else:
		# Horned owl effigy with inlaid eyes and paired feather boards.
		lathe(Vector3.ZERO,[.141,.19,.32,.251,.512,.172,1.158,.263,1.435,.181,1.521,.278,1.932,.328,2.068,.11],CEDAR,WOOD,8)
		for y: float in [.334,.56,1.307,1.454]:
			tie(Y*y,.207 if y != .334 else .249,Y,3,SAND)
		for s: float in BOTH:
			log_rod(Vector3(.189*s,1.873,0),Vector3(.374*s,2.208,0),.102,OAK,WOOD,.038,6)
			for i in 4:
				var p := Vector3(s*(.208+.129*i),1.292+.061*i,0)
				beam(p+Y*.098,p-Y*(.528-.068*i)-X*.108*s,.099,.122,BLUE if i%2 else OAK)
			beam(Vector3(0,1.244,0),Vector3(.761*s,1.587,0),.141,.116,BARK)
			var eye := Vector3(.132*s,1.807,.246)
			log_rod(eye,eye+Z*.057,.121,SAND,0,1.,8)
			rivet(eye+Z*.068,Z,.069,ASH)
		log_rod(Vector3(0,1.748,.294),Vector3(0,1.56,.391),.077,BRASS,METAL,.03)

func _fire(kind: String) -> void:
	if kind == "brazier":
		lathe(Vector3.ZERO,[0.,.363,.109,.334,.164,.195,.534,.149,.593,.239,.718,.29,.949,.443],BRICK,STONE)
		for y: float in [.147,.534,.889]:
			var rad := .411 if y > .6 else .213
			log_rod(Y*y,Y*(y+.061),rad,IRON,METAL,1.13)
		for i in 9:
			var point := radial(i*TAU/9)
			log_rod(point*.384+Y*.848,point*.495+Y*1.106,.038,IRON,METAL,.27)
		log_rod(Y*.945,Y*.958,.396,ASH,0)
		for i in 14: pebble(radial(i*TAU/14)*.264+Y*.957,.133,.119,.138,ASH,0,5)
		return
	var hearth := kind == "hearth"
	var pit := kind == "firepit"
	var radius := .584 if pit else .464
	var centre := Z*.17 if hearth else Vector3.ZERO
	if hearth:
		for j in 5:
			for i in 4:
				masonry(Vector3((i-1.5)*.363,.134+j*.253,-.319),.361,.243,.341,ROCK)
			for s: float in BOTH:
				masonry(Vector3(.593*s,.134+j*.253,.123),.26,.241,.62)
		box(Vector3(0,1.261,.108),1.445,.303,.653,SLATE,STONE)
		box(Vector3(0,1.455,.089),1.595,.128,.993,OAK)
		pot(Vector3(.422,1.519,0),.299,.331,BLUE)
		box(Vector3(0,.093,.25),1.506,.17,.843,SLATE,STONE)
	else:
		for j in (2 if pit else 1):
			for i in 12:
				var p := radial(TAU*(i+.47*j)/12.)*radius+Y*(.088+j*.147)
				var w := radius*.56
				pebble(p,w,r(.178,.217),w,vary(ROCK))
	log_rod(centre,centre+Y*.079,radius*.939,ASH,0,1.,11)
	for i in 7:
		var p := centre+radial(TAU*i/7.)
		log_rod(centre+(p-centre)*radius*.798+Y*(.191 if pit or hearth else .117),centre+Y*(.314 if pit or hearth else .229),.071,vary(BARK),WOOD,.87)
	if pit:
		for i in 3:
			var foot := radial(TAU*i/3.)*.682
			log_rod(foot,-foot*.12+Y*1.274,.038,OAK)
		tie(Y*1.169,.076)
		cord(Y*1.137,Y*.788,.014,IRON)
		ring(Y*.718,.106,.013,CORD,Z,REED)
		lathe(Y*.438,[0.,.124,.085,.211,.203,.203,.231,.218],CLAY)
		log_rod(Y*.668,Y*.678,.175,ASH,0)

func _light(kind: String) -> void:
	var lamp := kind == "lamp"
	var planted := kind == "planted_torch"
	var h := 1.39 if lamp else 1.25 if planted else 1.68
	if not planted:
		masonry(Y*.079,.391,.231,.378,SLATE)
		for i in 3:
			log_rod(radial(TAU*i/3.)*.302,Y*.633,.047,OAK)
	log_rod(Y*-.1,Y*(h-.134),.051 if planted else .073,BARK,WOOD,.836)
	tie(Y*(h-.254),.064 if planted else .089)
	if lamp:      # a hollowed stone of fat with a wick
		for i in 3: log_rod(Y*(h-.2),Y*(h-.03)+radial(TAU*i/3.)*.17,.03,OAK)
		lathe(Y*h,[-.07,.12,-.01,.2,.06,.215,.065,.15],SLATE,STONE,9)
		log_rod(Y*(h+.03),Y*(h+.045),.15,SAND,0,1.,9)
	else:
		var rad := .089 if planted else .129
		log_rod(Y*(h-.219),Y*h,rad,BARK,WOOD,1.253)
		tie(Y*(h-.119),rad*1.107,Y,5,STRAW)
		log_rod(Y*(h-.052),Y*(h+.016),rad*1.263,ASH,0,.923)

func _trap(kind: String, sprung: bool) -> void:
	match kind:
		"pit_trap":
			log_rod(Y*.017,Y*.054,.776,ASH,0,1.,11)
			for i in 13:
				var p := radial(TAU*i/13.)*.731+Y*.031
				pebble(p,.432,.164,.303,DARK,0)
			if sprung:
				for i in 7:
					var p := radial(i*TAU/7.)*.451
					log_rod(p,p+Y*r(.196,.329),.069,PINE,WOOD,.03,5)
			else:
				for i in 11:
					box(Vector3((i-5)*.122,.099,r(-.067,.067)),.118,.057,1.42,vary(STRAW),REED)
				for i in 13: foliage(Vector3(r(-.58,.58),.112,r(-.48,.48)),.212,4,MOSS)
		"snare":
			log_rod(Vector3(-.53,0,0),Vector3(-.48,.813,0),.053,BARK,WOOD,.63)
			tie(Vector3(-.481,.739,0),.041)
			var pos := Vector3(.12,.353 if sprung else .063,0)
			cord(Vector3(-.481,.743,0),pos-X*.272)
			ring(pos,.272,.022,CORD,Z if sprung else Y,REED)
			for i in 3: pebble(Vector3(-.536,.05,r(-.14,.147)),.196,.131,.16)
		"deadfall":
			for s: float in BOTH:
				var p := Vector3(.359,0,.292*s)
				log_rod(p,p+Vector3(.079,.159 if sprung else .686,0),.043,OAK)
				tie(p+Y*.087,.057)
			var h := .24 if sprung else .53
			frame = Transform3D(Basis(Z,0. if sprung else .472),Y*h)
			masonry(Vector3.ZERO,1.372,.424,.779)
			for s: float in BOTH:
				box(Z*s*.359-Y*.187,1.465,.093,.093,BARK)
