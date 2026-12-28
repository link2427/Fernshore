extends SceneTree
## Headless input to bake.py, so catalogue IDs and inferred lengths match the game.

func _initialize() -> void:
	Species.register()
	var catalogue := {}
	for k: String in Species.ids:
		var s := Species.of(k)
		catalogue[k] = [s.taxon, s.base, s.clade, s.family, s.length_m]
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(catalogue))
	out.close()
	quit()
