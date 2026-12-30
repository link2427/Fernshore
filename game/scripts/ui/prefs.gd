class_name Prefs extends RefCounted
## What a player has set for this computer. Kept beside the islands. Read a value with Prefs.get_it("shake").

const USUAL := {"name": "", "address": "", "Sound": 0.5, "Music": 0.25, "Ambience": 0.35, "full": false, "vsync": true, "scale": 1.0, "shake": 1.0, "immersive": false, "guide": true, "view": 0, "turn": 1.0, "invert": false, "fog": true}
const BUSES := ["Sound", "Music", "Ambience"]
static var file := ConfigFile.new()
static var rescale := Callable()      # the hud listens for another size

static func load_all() -> void:
	file = ConfigFile.new()
	file.load(Saves.dir + "/settings.cfg")      # nothing there the first time, and that is fine

static func get_it(what: String) -> Variant: return file.get_value("player", what, USUAL[what])

static func set_it(what: String, value: Variant) -> void:
	store("player", what, value)
	apply(what)

static func store(group: String, key: String, value: Variant) -> void:
	file.set_value(group, key, value)
	DirAccess.make_dir_recursive_absolute(Saves.dir)
	file.save(Saves.dir + "/settings.cfg")

static func apply(only := "") -> void:
	for b: String in BUSES:
		if only not in ["", b]: continue
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			i = AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, b)
		var v: float = get_it(b)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)
	if only == "scale" and rescale.is_valid(): rescale.call(get_it("scale"))
	var w := (Engine.get_main_loop() as SceneTree).root
	if DisplayServer.get_name() == "headless" or OS.has_feature("editor") and Array(OS.get_cmdline_user_args()).any(func(t: String) -> bool: return t.begins_with("--bot=")): return      # a test never touches the window
	if only == "full" or only == "" and get_it("full"): w.mode = Window.MODE_FULLSCREEN if get_it("full") else Window.MODE_WINDOWED
	if only in ["", "vsync"]: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_it("vsync") else DisplayServer.VSYNC_DISABLED)
