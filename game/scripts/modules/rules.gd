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

## Host, before the island is made. mine: the sliders of "custom"
func choose(what: String, mine := {}) -> void:
	mode = what if MODES.has(what) else "standard"
	set_to = MODES[mode].duplicate()
	if mode != "custom": return
	for k: String in set_to:
		if mine.has(k): set_to[k] = bool(mine[k]) if k == "permadeath" else clampf(float(mine[k]), 0.0, 3.0)

func clear() -> void:
	choose("standard")

static func attack(how: Dictionary) -> bool:
	return how.get("kind", "") in BEASTS or how.get("by") != null

func hurt_player(_a: Actor, n: float, how: Dictionary) -> float:
	var kind: String = how.get("kind", "")
	# The down timer has already accounted for the initial damage.
	if kind == "too late": return n
	if attack(how): return n * set_to.danger
	return n * (set_to.hunger if kind in ["hunger", "thirst"] else set_to.injury)

func host_tick() -> void:
	for t: int in main.island.changed: if main.island.changed[t][0] <= 0 and not main.mod.nature.tends(t): main.island.changed[t][1] -= 0.5 * (set_to.growth - 1.0)

func save_world() -> Variant: return [mode, set_to]
func load_world(d: Variant) -> void:
	mode = d[0]
	set_to.merge(d[1], true)
func world_for(_a: Actor) -> Variant: return save_world()
func world_got(d: Variant) -> void: load_world(d)
