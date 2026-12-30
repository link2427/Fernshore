extends Node3D
## Reuse the particle atlas and motion settings for both versions of the island.
## Marks lie along the terrain gradient. Airborne fragments have a normal arc above it.
var scene: Node3D
var atlas: Texture2D
var fire := ShaderMaterial.new()
var flames: Array[MeshInstance3D] = []
var lights: Array[OmniLight3D] = []
var count := 0
var live := []
var free_pictures: Array[Sprite3D] = []
var lit := []
var landed := []               # drops of blood that reached the ground this frame
var rng := RandomNumberGenerator.new()

func setup(stage: Node3D) -> void:
	scene = stage
	atlas = scene.main.mod.fx.sheet
	fire.shader = preload("res://art/wild_fire.gdshader")
	fire.set_shader_parameter("grain", load("res://art/noise.png"))
	for i in 6:
		var light := OmniLight3D.new()
		light.light_color = Color("ff9941")
		light.omni_attenuation = 1.38
		light.visible = false
		add_child(light)
		lights.append(light)

func flame(p: Vector3, amount := 1.0) -> void:
	if count == flames.size():
		var f := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(.82, 1.04)
		f.mesh = quad
		f.material_override = fire
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		flames.append(f)
	var fire3 := flames[count]
	fire3.show()
	fire3.rotation = Vector3(-minf(0.54, scene.main.view.pitch), scene.main.view.yaw, 0.0)      # it stands up, turned to whoever looks
	var heat := amount * (1.0 + sin(scene.elapsed*16.0+p.z) * .046)
	fire3.scale = Vector3.ONE * heat
	fire3.position = p + Vector3.UP * heat * .35
	if count < 72: glow(p, heat)
	count += 1

func glow(p: Vector3, heat: float, color := Color("ff9941")) -> void:
	lit.append([p, heat, color])

func start(dt: float) -> void:
	count = 0
	lit.clear()
	fire.set_shader_parameter("tick", scene.elapsed)
	for i in range(live.size()-1, -1, -1):
		var o: Dictionary = live[i]
		o.age += dt * (1.0 + 9.0 * scene.main.mod.sky.rain if o.blood else 1.0)      # rain washes it away
		var n: Sprite3D = o.node
		var t: float = o.age / o.life
		if t >= 1.0 or i < live.size() - 800:
			live.remove_at(i)
			n.hide()
			free_pictures.append(n)
			continue
		if o.air:
			o.v.y -= o.gravity * dt
			n.position += o.v * dt
			o.v.x *= exp(-o.drag * dt)
			o.v.z *= exp(-o.drag * dt)
			if o.kind == "drops" and n.position.y < o.bottom and o.v.y < 0.0:      # it lands, and that is where the stain is
				landed.append([Vector2(n.position.x, n.position.z) * Art.M, Vector2(o.v.x, o.v.z), o.scale])
				o.age = o.life
				n.hide()
			elif n.position.y < o.bottom and o.v.y < 0.0:
				n.position.y = o.bottom
				o.v *= Vector3(.48,-.18,.48)
			o.roll += o.spin * dt
			n.rotation = Vector3(-scene.main.view.pitch, scene.main.view.yaw, o.roll)
		if o.blood:      # fresh and red, then dark, then a brown stain in the ground
			var dry := smoothstep(4.0, 110.0, o.age)
			n.modulate = Color(o.tint.r * lerpf(1.0, 0.42, dry), lerpf(o.tint.g, 0.035, dry), lerpf(o.tint.b, 0.022, dry), n.modulate.a)
			if o.soak > 0.0: n.pixel_size = o.scale * lerpf(0.22, 1.0, 1.0 - pow(1.0 - clampf(o.age / o.soak, 0.0, 1.0), 2.4))
		if o.grow != 1.0: n.pixel_size = o.scale * lerpf(1., o.grow, t)
		if t > o.hold: n.modulate.a = o.alpha * (1.0 - smoothstep(o.hold, 1., t))
	for l: Array in landed:
		if scene.main.mod.boats.water(l[0]): continue
		var along: Vector2 = l[1]
		spawn("blood", l[0], along.angle(), 1.0, Vector2.ZERO, rng.randf_range(1.6, 4.6) * (2.0 if rng.randf() < 0.12 else 1.0), Color(0.34, 0.013, 0.013, 0.88))
	landed.clear()
	for c: Vector2i in scene.main.mod.sky.flames:
		flame(scene.ground(scene.main.mod.sky.middle(c), .25), 2.95)

func finish() -> void:
	for i in range(count, flames.size()): flames[i].hide()
	if lit.size() > lights.size():
		var home: Vector3 = scene.ground(scene.main.me.position)
		lit.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(home) < b[0].distance_squared_to(home))
	for i in lights.size():
		var lamp := lights[i]
		lamp.visible = i < lit.size()
		if lamp.visible:
			var f: Array = lit[i]
			lamp.light_color = f[2]
			lamp.position = f[0] + Vector3.UP * .23
			lamp.omni_range = 3.3 + f[1] * 2.25
			lamp.light_energy = (.72 + scene.darkness * 2.0) * f[1]

func spawn(kind: String, at: Vector2, way: float, wide: float, fly: Vector2, size: float, c: Color) -> void:
	if not atlas: return
	var air := not Fx.MARKS.has(kind)
	var params: Array = Fx.BURSTS[kind] if air else Fx.MARKS[kind]
	var motion: Dictionary = params[6]
	var n: Sprite3D
	if free_pictures.is_empty():
		n = Sprite3D.new()
		n.texture = atlas
		n.hframes = 4
		n.vframes = 4
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	else:
		n = free_pictures.pop_back()
		n.show()
	n.frame = params[0]
	n.pixel_size = size * wide / (Art.M * float(atlas.get_width() / 4))
	n.modulate = c
	n.shaded = not params[5]
	var gravity: float = motion.get("gravity", 0.0) / Art.M
	var p: Vector3 = scene.ground(at, .027)
	var v := Vector3.ZERO
	var roll := 0.0
	if air:
		roll = rng.randf_range(-PI, PI)
		n.rotation = Vector3(-scene.main.view.pitch, scene.main.view.yaw, roll)
		var start: float = {"breath":1.5, "drops":.65, "chips":.65, "leaves":.72, "spark":.6, "ember":.36, "smoke":.34, "fly":.52}.get(kind, .042)
		p.y += start
		v = Vector3(fly.x/Art.M, rng.randf_range(.64,1.52) if gravity > 0 else rng.randf_range(.15,.4), fly.y/Art.M)
		if not params[5]: n.shaded = kind not in ["drops", "smoke", "breath"]
	else:
		var along := Vector2.from_angle(way) * maxf(2., size * .5)
		var x: Vector3 = (scene.ground(at + along) - scene.ground(at - along)).normalized()
		var z: Vector3 = (scene.ground(at + along.orthogonal()) - scene.ground(at - along.orthogonal())).normalized()
		n.basis = Basis(x, -z, z.cross(x).normalized()).orthonormalized()
	n.position = p
	live.append({"kind":kind,"blood":kind in ["blood","pool"],"tint":c,"soak":motion.get("soak",0.0),"node":n,"roll":roll,"age":0.0,"air":air,"bottom":scene.terrain.y_at(at)+.02,"v":v,
		"life":params[1], "alpha":c.a, "scale":n.pixel_size, "gravity":gravity,
		"drag":motion.get("drag", 1.), "grow":motion.get("grow",1.), "spin":motion.get("spin",.0)*rng.randf_range(-3,3), "hold":motion.get("hold",.0)})
