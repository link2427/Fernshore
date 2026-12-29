extends RefCounted
## Adaptation belongs to one survivor. Only the host advances it. The private
## medical record is saved in full, while look() is the public, rounded subset.

const LIMBS := ["left_arm", "right_arm", "left_leg", "right_leg"]
const DAY := Body.DAY / Body.PACE

static func fresh() -> Dictionary:
	return {
		"left": false, "limbs": {"left_arm": 0.0, "right_arm": 0.0, "left_leg": 0.0, "right_leg": 0.0},
		"cold": 0.0, "heat": 0.0, "nerve": 0.0, "work": 0.0,
		"grime": 0.0, "mud": 0.0, "tan": 0.0, "hair": 0.0, "beard": 0.0,
		"blood": 0.0, "aftercare": 0.0,
		"sore": {"left_arm": 0.0, "right_arm": 0.0, "left_leg": 0.0, "right_leg": 0.0},
	}

static func arm(d: Dictionary) -> String:
	return "left_arm" if d.left else "right_arm"

static func legs(d: Dictionary) -> float:
	return (d.limbs.left_leg + d.limbs.right_leg) * 0.5

## Repeated exposure helps most at first. Gains cannot exceed one and taper
## off gently when that skill goes unused for many days.
static func adapt(old: float, training: float, dt: float) -> float:
	return clampf(old + (1.0 - old) * training - old * dt / (DAY * 14.0), 0.0, 1.0)

static func step(a: Actor, p: Dictionary, dt: float, sun: float, dirt: float, in_water: bool, two_hands: bool) -> void:
	var d: Dictionary = p.adapt
	var days := dt / DAY
	d.hair = minf(3.0, d.hair + days * 0.55)
	d.tan = clampf(d.tan + (sun * 0.95 - 0.08) * days, 0.0, 1.0)
	d.aftercare = maxf(0.0, d.aftercare - dt * (2.0 if p.sleep > 0 else 1.0))
	var clean: float = dt * (0.08 if in_water else p.wet * 0.0005)
	if a.traits.has("crawl"): dirt = 1.0
	d.mud = clampf(d.mud + dt * (0.007 * dirt if a.moving else 0.0) - clean - days * 0.18, 0.0, 1.0)
	# The hunting module owns the shorter-lived scent mask. Ordinary grime
	# stays visible even after the mask no longer conceals the player.
	if a.traits.get("mud", false) and not in_water: d.mud = 1.0
	d.blood = maxf(0.0, d.blood - clean - days * 0.5)
	var effort := a.body.pending_effort
	a.body.pending_effort = 0.0
	_mend(a, d, days, p.sleep > 0)
	if a.traits.has("down") or p.sleep > 0 or p.faint > 0.0: return
	var load := 1.0 if a.traits.has("carrying") or a.traits.has("hauling") else 0.0
	if a.main and a.moving: load = maxf(load, 0.7 * smoothstep(8.0, 45.0, a.main.mod.craft.load_of(a)))      # a heavy pack
	if load > 0.0 and a.moving: a.body.work = minf(100.0, a.body.work + 60.0 * load * days)
	var stride := (1.6 if a.running else 0.5 + load if a.moving else 0.0) * days
	d.grime = clampf(d.grime + 0.45 * stride + effort * 0.004 - clean, 0.0, 1.0)
	d.cold = adapt(d.cold, smoothstep(13.0, 0.0, p.feel) * days * 1.5, dt)
	d.heat = adapt(d.heat, smoothstep(29.0, 39.0, p.feel) * days * 1.5, dt)
	d.nerve = adapt(d.nerve, smoothstep(65.0, 25.0, p.calm) * days, dt)
	var fit := 1.0 if a.body.energy >= Body.HUNGRY and a.body.protein > 15.0 else 0.2
	d.work = adapt(d.work, (effort * 0.003 + load * days) * fit, dt)
	for limb: String in LIMBS:
		var n := stride
		if limb.ends_with("arm"):
			n = (effort * (0.004 if two_hands else 0.006 if limb == arm(d) else 0.001)) + load * days
		for w: Dictionary in p.wounds:
			if w.part == limb: n *= 1.0 - w.bad
		d.sore[limb] = minf(1.0, d.sore[limb] + n * (1.0 - 0.5 * d.limbs[limb]))      # trained muscle takes more
		d.limbs[limb] = adapt(d.limbs[limb], n * fit * 0.5, dt)

## Work leaves a muscle sore. With protein and energy it mends and comes back stronger, faster asleep.
## Without them it stays sore for days and weakens.
static func _mend(a: Actor, d: Dictionary, days: float, asleep: bool) -> void:
	var b := a.body
	var fed: bool = b.energy >= Body.HUNGRY and b.protein > 15.0 and b.water > 20.0
	for limb: String in LIMBS:
		var sore: float = d.sore[limb]
		var healed := minf(sore, days * ((1.8 if asleep else 0.9) if fed else 0.25))
		d.sore[limb] = sore - healed
		if fed:
			d.limbs[limb] = minf(1.0, d.limbs[limb] + (1.0 - d.limbs[limb]) * healed * 0.5)
			b.protein = maxf(0.0, b.protein - healed * 6.0)
			b.energy = maxf(0.0, b.energy - healed * 45.0)
		elif b.starving() or b.protein <= 15.0 or sore > 0.0:
			d.limbs[limb] = maxf(0.0, d.limbs[limb] - days * (0.30 if b.starving() else 0.12) * (1.0 + sore))

static func sore(d: Dictionary, limbs: Array) -> float:
	var n := 0.0
	for k: String in limbs: n += d.get("sore", {}).get(k, 0.0)
	return n / limbs.size()

static func look(a: Actor, p: Dictionary) -> Dictionary:
	var d: Dictionary = p.adapt
	var scars := []
	for mark: Array in p.marks:
		if not mark[0] in scars: scars.append(mark[0])
	return {
		"grime": snappedf(d.grime, 0.1), "tan": snappedf(d.tan, 0.1), "mud": snappedf(d.mud, 0.1),
		"hair": int(d.hair), "beard": int(d.beard), "left": d.left, "scars": scars,
		"tired": snappedf(smoothstep(55.0, 100.0, p.tired), 0.1),
		"hollow": snappedf(maxf(smoothstep(26.0, 17.0, a.body.muscle), smoothstep(Body.HUNGRY, 0.0, a.body.energy)), 0.1),
		"blood": snappedf(d.blood, 0.1),
	}
