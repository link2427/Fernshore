class_name Modules extends RefCounted
## Every module, in the order they run. Reach one with main.mod.<name>, such as main.mod.sky.

const LIST := ["rules", "objects", "sky", "rivers", "nature", "medical", "nutrition", "hunt", "hands", "tracks", "taming", "acoustics", "craft", "build", "food", "farm",
	"caves", "climb", "boats", "map", "fog", "story", "coop", "net", "fx", "sound", "sunlight", "contact", "atmosphere", "labour"]

static func make(main: Node2D) -> Dictionary:
	var all := {}
	for k: String in LIST:
		var m: Module = load("res://scripts/modules/%s.gd" % k).new()
		m.main = main
		m.key = k
		m.name = k.capitalize()
		main.add_child(m)
		all[k] = m
	return all
