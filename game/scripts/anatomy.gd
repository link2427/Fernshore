extends RefCounted
## What lies under the skin, and what a point or an edge reaches there. Depths are in centimetres.
## Along the body: 1 is the snout, 0 the middle, -1 the tip of the tail, as in Animals.part_at.
const SAYS := {"heart": "Heart", "lung": "Lung", "vessel": "Artery", "gut": "Gut", "brain": "Skull", "bone": "Bone"}

## How much one wound means to it. A hole that empties a small animal is a scratch to a giant
static func heft(a: Actor) -> float: return Species.of(a.kind).mass * pow(a.traits.get("size", 1.0), 3.0)
static func grave(a: Actor) -> float: return clampf(pow(2.5 / heft(a), 0.6), 0.15, 1.0)
static func tender(a: Actor) -> float: return clampf(pow(3.2 / heft(a), 0.72), 0.15, 1.0)

## How far it goes in, before armour
static func depth(how: Dictionary, by: Actor) -> float:
	var weapon: String = how.get("weapon", "")
	var heavy: bool = how.get("heavy", false)
	match how.get("kind", ""):
		"spear": return 36.0
		"arrow": return 21.0
		"brace": return 30.0
		"trap": return 9.0
		"pierce": return 14.0 if weapon == "knife" else 25.0
		"blade": return (15.0 if heavy else 6.0) if weapon == "axe" else 9.0 if heavy else 3.5
	if by == null or by.kind == "player": return 0.0
	var s := Species.of(by.kind)
	var big: float = pow(s.mass, 1.0 / 3.0) * by.traits.get("size", 1.0)
	match how.get("kind", ""):      # teeth, claws and horns
		"bite": return 3.6 * big
		"claw": return 2.2 * big
		"charge": return 5.0 * big if s.get("wound", "") == "puncture" else 0.0
	return 0.0

## {"what": "" skin, "muscle", "bone" or an organ, "bad": 0 to 1, "bleed": how freely the flesh around it bleeds}
static func reach(a: Actor, part: String, along: float, deep: float, rng: RandomNumberGenerator) -> Dictionary:
	var big: float = pow(Species.of(a.kind).mass, 1.0 / 3.0) * a.traits.get("size", 1.0)
	var hide := 0.6 * big
	var flesh := 3.2 * big
	if deep <= hide: return {"what": "", "bad": 0.0, "bleed": 0.3}
	var got := {"what": "muscle", "bad": 0.0, "bleed": clampf(0.6 + (deep - hide) / flesh * 0.5, 0.6, 1.4)}
	var throat := part == "head" and along < 0.70
	var bone: float = 0.62 if part in ["head", "eye"] and not throat else 0.30 if part == "leg" or along > 0.12 and part == "body" else 0.12
	if part == "eye": bone = 0.15
	if rng.randf() < bone:      # a rib, the skull, the shin
		deep *= 0.38
		got.what = "bone"
	var roll := rng.randf()
	var what := ""
	var at := flesh
	match part:
		"head", "eye":
			if throat:
				what = "vessel" if roll < 0.55 else "lung"
				at = flesh * 0.55
			else:
				what = "brain"
				at = flesh * 0.9
		"leg", "tail":
			if roll < (0.26 if part == "leg" else 0.14): what = "vessel"
			at = flesh * 0.45
		"body":
			if along > 0.12:
				what = "heart" if along < 0.42 and roll < 0.34 else "lung"
				if what == "heart": at = flesh * 2.0
			elif along > -0.12: what = "vessel" if roll < 0.30 else "gut"      # the liver bleeds like an artery
			else: what = "gut"
	at += hide
	if what == "heart" and deep <= at:
		what = "lung"
		at = flesh + hide
	if what != "" and deep > at:
		got.what = what
		got.bad = clampf(0.22 + (deep - at) / at * 0.9, 0.22, 1.0)
		if part in ["leg", "tail"]: got.bad *= 0.5
		if what != "brain" or grave(a) < 0.7: got.bad *= grave(a)
	return got
