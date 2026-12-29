extends RefCounted
## Shared by the host's contact test and each peer's weapon trail.
## Active from 35% to 62% of the motion. A thrust extends along its line,
## a swung blade sweeps a fan, and a heavy overhead lands on a narrow line.

const OPEN := 0.35
const CLOSE := 0.62

static func opening(style: String) -> float:
	# A straight point only becomes dangerous as the arm extends.
	return 0.45 if style in ["thrust", "jab", "punch"] else OPEN

static func family(item: String) -> String:
	var tags: Array = Items.DATA.get(item, {}).get("tags", [])
	for key: String in ["shield", "spear", "knife", "axe", "club", "hammer", "blade", "sword"]:
		if key in item or tags.has(key):
			match key:
				"hammer": return "club"
				"sword": return "blade"
			return key
	return "fist" if item == "" else "tool"

static func shield(a: Actor) -> bool:
	return family(a.hold) == "shield" or family(a.traits.get("offhand", "")) == "shield"

# Reach and damage start at the catalogue values. Arc is half the total angle.
static func move_for(a: Actor, mode: String) -> Dictionary:
	var tool: Array = Items.TOOLS.get(a.hold, Items.TOOLS[""])
	var move := {"item": a.hold, "style": "punch", "long": 0.34, "arc": 0.0, "radius": 8.0,
		"reach": tool[1], "damage": tool[0], "sound": "club_hit", "kind": "blunt",
		"force": 12.0, "stun": 0.0, "cost": 6.0, "count": 1, "heavy": mode == "heavy"}
	var heavy := mode == "heavy"
	match family(a.hold):
		"spear":
			if mode == "throw":
				move.merge({"style": "throw", "long": 0.58, "cost": 16.0, "damage": tool[0] * 2.15}, true)
			elif heavy:
				move.merge({"style": "sweep", "arc": 1.42, "long": 0.68, "cost": 18.0, "force": 32.0,
					"count": 4, "sound": "cut", "kind": "blade", "damage": tool[0] * 0.91, "reach": tool[1] * 0.91}, true)
			else:
				move.merge({"style": "thrust", "long": 0.39, "cost": 8.0, "sound": "impale",
					"kind": "pierce", "force": 17.0, "damage": tool[0] * 1.06}, true)
		"knife":
			move.merge({"style": "jab" if heavy else "cut", "long": 0.42 if heavy else 0.255, "arc": 0.0 if heavy else 0.88,
				"sound": "impale" if heavy else "cut", "kind": "pierce" if heavy else "blade", "force": 6.0,
				"damage": tool[0] * (1.38 if heavy else 0.91), "cost": 11.0 if heavy else 4.5}, true)
		"club", "tool", "fist", "axe", "blade":
			var group := family(a.hold)
			var edge := group in ["axe", "blade"]
			var weight := group == "club"
			if heavy:
				move.merge({"style": "chop" if edge else "smash", "long": 0.73 if edge or weight else 0.52,
					"arc": 0.18, "cost": 18.0 if edge or weight else 11.0, "radius": 10.0,
					"force": 56.0 if weight else 35.0, "stun": 1.12 if weight else 0.35,
					"damage": tool[0] * (2.35 if edge else 1.72)}, true)
			elif group != "fist":
				move.merge({"style": "cut" if edge else "sweep", "arc": 0.97, "long": 0.46,
					"count": 2, "cost": 8.0, "force": 27.0 if weight else 16.0, "stun": 0.46 if weight else 0.0}, true)
			if edge:
				move.kind = "blade"
				move.sound = "cleave" if heavy else "cut"
	if mode == "bash" or family(a.hold) == "shield":
		move.merge({"style": "bash", "long": 0.47, "cost": 14.0, "force": 68.0, "stun": 0.76,
			"radius": 15.0, "arc": 0.36, "count": 2, "damage": 8.0, "reach": 37.0,
			"kind": "blunt", "sound": "shield"}, true)
	return move

static func tip(way: Vector2, reach: float, arc: float, t: float) -> Vector2:
	if arc == 0.0: return way * reach * lerpf(0.18, 1.0, 1.0 - pow(1.0 - t, 2))
	return way.rotated(lerpf(-arc, arc, t)) * reach

static func eligible(a: Actor, b: Actor) -> bool:
	if b.dead or b.kind == "player": return false
	if a == null: return true
	if b.id == a.traits.get("ride", 0) or b.mind.get("tame", {}).get("rider", 0) == a.id: return false
	return a.character_id.is_empty() or b.mind.get("tame", {}).get("owner", "") != a.character_id

## Both the rendered arrow and its host-side contact use the same height.
## A raised shot crests over the cursor and descends if the quarry moves.
static func shot_height(s: Dictionary) -> float:
	var t := clampf(1.0 - s.left / s.duration, 0.0, 1.0)
	if s.loft.x <= 0.0: return 1.16 * (1.0 - t) + sin(t * PI) * 0.74
	var q := clampf((s.duration - s.left) / s.loft.y, 0.0, 1.0)
	var peak: float = s.loft.x + 0.55
	if q < 1.0: return lerpf(1.16, peak, 1.0 - pow(1.0 - q, 2.0))
	return peak * clampf(s.left / maxf(s.duration - s.loft.y, 0.01), 0.0, 1.0)

## Earliest fraction along a swept segment that enters an oriented animal
## silhouette. Transform to a unit circle before solving for contact.
static func contact(b: Actor, start: Vector2, end: Vector2, radius: float) -> float:
	var spec := Species.of(b.kind)
	var scale: float = b.traits.get("size", 1.0)
	var axes := Vector2(spec.pic[0] * Art.M * 0.36, spec.wide) * scale + Vector2.ONE * radius
	var p := (start - b.position).rotated(-b.aim) / axes
	var q := (end - start).rotated(-b.aim) / axes
	var c := p.length_squared() - 1.0
	if c <= 0.0: return 0.0
	var v := q.length_squared()
	var proj := p.dot(q)
	var disc := proj * proj - v * c
	if v <= 0.0 or disc < 0.0: return INF
	var time := (-proj - sqrt(disc)) / v
	return time if time >= 0.0 and time <= 1.0 else INF

## Aimed strikes may reach a precise part, but only as far from where the point goes in as the animal is thick. A slash hits the side it crosses.
static func location(b: Actor, cursor: Vector2, point: Vector2, precise: bool) -> Vector2:
	var delta := point + (cursor - point).limit_length(Species.of(b.kind).wide * b.traits.get("size", 1.0) + 14.0) - b.position
	if precise and delta.length() < Species.of(b.kind).pic[0] * Art.M * 0.57: return delta
	return point - b.position
