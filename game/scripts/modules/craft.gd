class_name Craft extends Module
## Skills, materials, carrying weight, tool wear.

## Host: a player practised something. what: "chopping", "knapping", "hunting", "cooking", "healing", "building", "tracking", "farming", "climbing"...
func learn(_a: Actor, _what: String, _much := 1.0) -> void: pass
func skill(_a: Actor, _what: String) -> float: return 0.0      # 0 to 1. Works on the host, and on this computer for main.me
func load_of(_a: Actor) -> float: return 0.0                   # kilos carried
