class_name Rules extends Module
## The kind of game: chosen when an island is made, saved with it, the same for everybody.
## Others read main.mod.rules.set_to: danger, hunger, injury, weather, growth are factors (1 is normal), permadeath is yes or no.

const MODES := {
	"peaceful": {"danger": 0.0, "hunger": 0.5, "injury": 0.5, "weather": 0.5, "growth": 1.5, "permadeath": false},
	"standard": {"danger": 1.0, "hunger": 1.0, "injury": 1.0, "weather": 1.0, "growth": 1.0, "permadeath": false},
	"realistic": {"danger": 1.4, "hunger": 1.3, "injury": 1.5, "weather": 1.4, "growth": 0.7, "permadeath": false},
	"hardcore": {"danger": 1.5, "hunger": 1.3, "injury": 1.6, "weather": 1.5, "growth": 0.7, "permadeath": true},
	"custom": {"danger": 1.0, "hunger": 1.0, "injury": 1.0, "weather": 1.0, "growth": 1.0, "permadeath": false},
}
const BEASTS := ["bite", "claw", "charge", "kick", "tail", "gore"]

var mode := "standard"         # one of MODES; hardcore: death is for good
var set_to: Dictionary = MODES.standard.duplicate()
var had := {}                  # what every body held a moment ago

## Host, before the island is made. mine: the sliders of "custom"
func choose(what: String, mine := {}) -> void:
	mode = what if MODES.has(what) else "standard"
	set_to = MODES[mode].duplicate()
	if mode != "custom": return
	for k: String in set_to:
		if mine.has(k): set_to[k] = bool(mine[k]) if k == "permadeath" else clampf(float(mine[k]), 0.0, 3.0)

func clear() -> void:
	choose("standard")
	had.clear()

func hurt_player(_a: Actor, n: float, how: Dictionary) -> float:
	var kind: String = how.get("kind", "")
	if kind in BEASTS or how.get("by") != null: return n * set_to.danger
	return n * (set_to.hunger if kind in ["hunger", "thirst", ""] else set_to.injury)

func host_step(_dt: float) -> void:
	for a: Actor in main.players():      # hunger and thirst: gives back, or takes, part of what was just used up
		var now := [a.body.energy, a.body.water, a.body.protein]
		var was: Array = had.get(a.id, now)
		for i in 3:
			var used: float = was[i] - now[i]
			if used > 0.0 and used < 1.0: a.body.set(["energy", "water", "protein"][i], maxf(0.0, now[i] + used * (1.0 - set_to.hunger)))
		had[a.id] = [a.body.energy, a.body.water, a.body.protein]

func host_tick() -> void:
	for t: int in main.island.changed: if main.island.changed[t][0] <= 0 and not main.mod.nature.tends(t): main.island.changed[t][1] -= 0.5 * (set_to.growth - 1.0)

func save_world() -> Variant: return [mode, set_to]
func load_world(d: Variant) -> void:
	mode = d[0]
	set_to.merge(d[1], true)
func world_for(_a: Actor) -> Variant: return save_world()
func world_got(d: Variant) -> void: load_world(d)
