extends Node
## Action identities use their default keys. Modules never need to know the player's layout.
const ACTIONS := {
	KEY_W: "Walk north", KEY_A: "Walk west", KEY_S: "Walk south", KEY_D: "Walk east",
	KEY_SHIFT: "Sprint / modifier", KEY_CTRL: "Crouch / dive", KEY_ALT: "Dodge",
	KEY_E: "Interact / hold to work", KEY_SPACE: "Attack", KEY_F: "Guard / brace", KEY_R: "Weapon special",
	KEY_G: "Off hand", KEY_B: "Handle / pass", KEY_Q: "Cycle tool", KEY_TAB: "Tool wheel",
	KEY_I: "Inventory", KEY_C: "Craft", KEY_V: "Build", KEY_U: "Fire", KEY_H: "Health",
	KEY_M: "Map", KEY_J: "Journal", KEY_T: "Animals", KEY_L: "Appearance", KEY_X: "Help", KEY_Z: "Rest",
	KEY_Y: "Riverworks", KEY_K: "Species catalogue", KEY_N: "Calls and signals",
	KEY_1: "Quick slot 1", KEY_2: "Quick slot 2", KEY_3: "Quick slot 3", KEY_4: "Quick slot 4",
	KEY_5: "Quick slot 5", KEY_6: "Quick slot 6", KEY_7: "Quick slot 7", KEY_8: "Quick slot 8", KEY_9: "Quick slot 9",
	KEY_MINUS: "Zoom out", KEY_EQUAL: "Zoom in", KEY_F1: "Field controls", KEY_F2: "Immersive view",
}
var main: Node2D
var keys := {}
var buttons := {}
var layer: ColorRect
var waiting := KEY_NONE
var help: Label

func setup(game: Node2D) -> void:
	main = game
	var saved: Variant = Prefs.file.get_value("controls", "keys", {})
	if saved is Dictionary:
		for code: Key in ACTIONS:
			if saved.get(code) is int and saved[code] != KEY_NONE and not keys.values().has(saved[code]): keys[code] = saved[code]
		# A previous build may have used a newly assigned key for another action.
		# Complete the permutation so both actions remain reachable.
		for code: Key in ACTIONS:
			if keys.has(code) or not keys.values().has(code): continue
			var displaced: Key = code
			while keys.values().has(displaced): displaced = keys.find_key(displaced)
			keys[code] = displaced

func physical(code: Key) -> Key: return keys.get(code, code)
func label(code: Key) -> String:
	var key := physical(code)
	match key:
		KEY_EQUAL: return "="
		KEY_MINUS: return "−"
		KEY_ESCAPE: return "Esc"
		_: return OS.get_keycode_string(key)

func action(code: Key) -> Key:
	var k: Variant = keys.find_key(code)
	if k != null: return k
	return KEY_NONE if keys.has(code) else code

func open() -> void:
	if layer: return
	layer = ColorRect.new()
	layer.color = Color(0.025, 0.043, 0.039, 0.8)
	main.hud.top.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rows := UI.column([], 3)
	for code: Key in ACTIONS:
		var b := UI.button(label(code), _choose.bind(code))
		b.custom_minimum_size.x = 146
		buttons[code] = b
		rows.add_child(UI.row([UI.text(ACTIONS[code]), UI.spacer(), b]))
	help = UI.text("Select a key to change it.  Esc returns.", "small")
	var footer := UI.row([UI.button("Restore defaults", _reset), UI.spacer(), UI.button("Done", close, "primary")])
	var body := UI.column([help, UI.scroll(rows, clampf(main.hud.top.size.y - 220, 160, 445)), footer])
	body.custom_minimum_size.x = clampf(main.hud.top.size.x - 120, 360, 490)
	center.add_child(UI.frame("Controls", body, close))

func _choose(code: Key) -> void:
	waiting = code
	_refresh()
	buttons[code].text = "Press a key"
	help.text = "A key in use swaps assignments.  Esc cancels."

func _reset() -> void:
	keys.clear()
	_save()

func _save() -> void:
	Prefs.store("controls", "keys", keys)
	waiting = KEY_NONE
	_refresh()
	help.text = "Select a key to change it.  Esc returns."

func _refresh() -> void:
	for k: Key in buttons: buttons[k].text = label(k)

func close() -> void:
	if not layer: return
	waiting = KEY_NONE
	buttons.clear()
	layer.queue_free()
	layer = null

func _input(e: InputEvent) -> void:
	if not layer or not e is InputEventKey or not e.pressed: return
	get_viewport().set_input_as_handled()
	if e.echo: return
	var code: Key = e.physical_keycode if e.physical_keycode else e.keycode
	if code == KEY_ESCAPE:
		if waiting == KEY_NONE: close()
		else: _save()
	elif waiting != KEY_NONE:
		if code in [KEY_NONE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_META, KEY_ENTER, KEY_KP_ENTER]:
			help.text = "That key is reserved for menus."
			return
		var old := action(code)
		if old in ACTIONS: keys[old] = physical(waiting)
		keys[waiting] = code
		_save()
