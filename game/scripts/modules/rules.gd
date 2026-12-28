class_name Rules extends Module
## The kind of game: chosen when an island is made, saved with it, the same for everybody.

var mode := "standard"         # "peaceful", "standard", "realistic", "hardcore" (death is for good), "custom"
var set_to := {"danger": 1.0, "hunger": 1.0, "injury": 1.0, "weather": 1.0, "growth": 1.0, "permadeath": false}

func save_world() -> Variant: return [mode, set_to]
func load_world(d: Variant) -> void:
	mode = d[0]
	set_to.merge(d[1], true)
func world_for(_a: Actor) -> Variant: return save_world()
func world_got(d: Variant) -> void: load_world(d)
