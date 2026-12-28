class_name Sound extends Module
## All sound. Everything is made in code; there are no sound files.

## name: "step", "chop", "stone", "hit", "roar", "call", "bite", "splash", "fire", "eat", "drink", "door", "bow", "thunder", "hammer", "click", "craft", "hurt", "growl"... An unknown name must be silent, not an error
func play(_name: String, _at := Vector2.INF, _pitch := 1.0, _loud := 1.0) -> void: pass

func everywhere(name: String, at: Vector2, pitch := 1.0, loud := 1.0) -> void: main.tell_all("sound", [name, at, pitch, loud])

func told(what: String, d: Variant) -> bool:
	if what != "sound": return false
	play(d[0], d[1], d[2], d[3])
	return true
