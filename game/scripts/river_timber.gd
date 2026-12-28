extends "res://scripts/wild/structure_mesh.gd"
## Small river machines share the building kit's timber, metal and rope.
## The axle and moving leaf are independent meshes, pivoted in local space.

func generate(kind: String, width: float, count: int = 0) -> ArrayMesh:
	rng.seed = kind.hash()
	match kind:
		"dam": _dam(width)
		"sluice": _gate(width)
		"weir": _weir(width, count)
		"waterwheel": _mount(width)
		"runner": _runner()
		"leaf": _leaf(width)
		_: _marker(kind)
	return bake()

func _post(x: float, z: float, h: float, radius := 0.084) -> void:
	var foot := Vector3(x, -1.21, z)
	var cap := Vector3(x, h, z)
	log_rod(foot, cap, radius, vary(BARK))
	log_rod(cap, cap + Y * 0.016, radius * 0.94, PINE)
	tie(cap - Y * 0.09, radius)

func _dam(w: float) -> void:
	for i in 7:
		var row := Vector3(0, i * 0.147 - 0.32, 0.13 - 0.046*i)
		log_rod(row - X*w*0.5, row + X*w*0.5, 0.093, vary(CEDAR))
	for s: float in BOTH:
		var x := (w * 0.5 - 0.18) * s
		_post(x, 0.22, 0.88, 0.101)
		beam(Vector3(x, -0.23, 0.71), Vector3(x, 0.68, 0.22), 0.13, 0.12, OAK)
		tie(Vector3(x, 0.59, 0.22), 0.114)
		for i in 3: masonry(Vector3(x*i*0.5, 0.01, 0.46), w*0.21, 0.26, 0.30)
	platform(Y*0.70, w, 0.44, 4, PINE)

func _gate(w: float) -> void:
	for s: float in BOTH:
		var x := s*(w*0.5 - 0.15)
		_post(x, 0.11, 1.67)
		_post(x, -0.11, 1.67)
		for j in 3: masonry(Vector3(x,-0.15 + 0.22*j,0.0),0.34,0.22,0.64)
		beam(Vector3(x, 0.1, 0.48),Vector3(x, 1.04,0.11),0.105,0.10, OAK)
		beam(Vector3(x, 0.88, -0.17),Vector3(x * 0.43, 1.5,-0.17),0.105,0.12, PINE)
	box(Y * 1.52, w, 0.19, 0.42, CEDAR)
	log_rod(Y*1.35-X*w*0.48, Y*1.35+X*w*0.47, 0.065, IRON, METAL)
	for s: float in BOTH:
		tie(Vector3(s*w*0.20,1.35,0),0.088,X,5)
		cord(Vector3(s*w*0.2,1.34,0),Vector3(s*w*0.2,0.42,0))
	var winch := Vector3(w*0.31, 1.51, 0.25)
	ring(winch,0.19,0.023,BRASS)
	log_rod(winch-Z*0.10,winch+Z*0.05,0.051,IRON,METAL)
	for i in 6:
		var v := Vector2.from_angle(i * TAU/6)
		cord(winch, winch + Vector3(v.x,v.y,0)*0.24,0.016,IRON)

func _leaf(w: float) -> void:
	for j in 6: box(Y*(0.155*j - 0.41), w-0.26, 0.15, 0.137, vary(PINE))
	for s: float in BOTH:
		box(Vector3(s*w*0.21,0,0.09),0.092,0.92,0.072,CEDAR)
		for b: float in BOTH: rivet(Vector3(s*w*0.21,0.34*b,0.13),Z,0.028,BRASS)

func _mount(w: float) -> void:
	for s: float in BOTH:
		var x := s*(w*0.5 - 0.19)
		for side: float in BOTH:
			var foot := Vector3(x, -0.24, 0.47*side)
			log_rod(foot - Y*1.62,foot,0.10, OAK)
			masonry(foot+0.25*Y, 0.33, 0.37, 0.31)
			beam(foot, Vector3(x, 0.70, 0), 0.15, 0.15, BARK)
		box(Vector3(x,0.42,0),0.17,0.13,0.77,PINE)
		box(Vector3(x,0.69,0),0.24,0.22,0.23,IRON,METAL)
		ring(Vector3(x + s*0.125,0.69,0),0.084,0.023,BRASS,X)
	log_rod(Y*0.69-X*w*0.5,Y*0.69+X*w*0.5,0.078,IRON,METAL)

func _runner() -> void:
	log_rod(-X*0.41,X*0.41,0.149, CEDAR)
	for side: float in BOTH:
		var hub := X*side*0.327
		ring(hub,0.615,0.066,CEDAR,X,WOOD,20)
		ring(hub,0.698,0.027,IRON,X,METAL,20)
		ring(hub,0.157,0.024,BRASS,X,METAL)
		for i in 8:
			var angle := TAU*i/8
			beam(hub, hub + Vector3(0,cos(angle),sin(angle))*0.62,0.065,0.07,PINE)
	for i in 16:
		var saved := frame
		frame *= Transform3D(Basis(X,TAU*i/16),Vector3.ZERO)
		box(Y*0.72,0.68,0.185,0.052,vary(PINE))
		for side: float in BOTH: rivet(Vector3(side*0.26,0.71,0.029),Z,0.018,IRON)
		frame = saved

func _weir(w: float, catch_count: int) -> void:
	for side: float in BOTH:
		var start := Vector3(side*w*0.47,0.0,-0.33)
		var finish := Vector3(side*0.11,0,0.29)
		for i in 10:
			var p := start.lerp(finish,i/9.0)
			_post(p.x,p.z,0.53 if i % 3 == 0 else 0.39,0.041 if i%3 == 0 else 0.027)
		for j in 4: cord(start + Y * (0.08*j),finish+Y*(0.08*j),0.022,STRAW)
	var trap := Vector3(0,0.15,0.405)
	for j in 5: ring(trap + Y*(0.058*j-0.15),0.25,0.022,STRAW,Y,REED)
	for i in 10:
		var point := trap + radial(TAU*i/10)*0.24
		log_rod(point-Y*0.24,point+Y*0.13,0.024,OAK)
	for i in catch_count:
		var point := trap + Vector3((i-1)*0.098,0.12,-0.02)
		pebble(point,0.080,0.11,0.29,STEEL,METAL)
		box(point + Vector3(0,0.015,0.15),0.092,0.034,0.055,BRASS,METAL)

func _marker(kind: String) -> void:
	var width := 0.52 if kind == "ditch" else 1.05 if kind == "channel" else 1.88
	box(Y*0.025, width,0.04,CELL*0.94,POOL,WATER)
	for s: float in BOTH:
		box(X*s*0.95+Y*0.07,0.045,0.06,CELL,STRAW)
		box(Z*s*(CELL*0.5-0.025)+Y*0.07,1.96,0.06,0.045,STRAW)
		if kind == "remove": beam(Vector3(-0.74,0.12,s*0.50),Vector3(0.74,0.12,-s*0.50),0.10,0.08,BRICK)
