extends "res://tests/bot.gd"
# parts: editor

func _tap(title: String, where: Control) -> void:
	for b: Button in where.find_children("*", "Button", true, false):
		if (b.text == title or b.tooltip_text == title) and b.is_visible_in_tree():
			await click(b.get_global_rect().get_center())
			return
	check(title + " is available", false)

func _pic(file: String) -> void:
	await wait(0.18)
	if DisplayServer.get_name() != "headless": await shot("creator_" + file)

func editor() -> void:
	await wait(0.35)
	Prefs.file = ConfigFile.new()
	var hud: Hud = main.hud
	await _tap("Appearance", hud.menu)
	var edit: UIAppearance = hud.menu.find_children("*", "UIAppearance", true, false)[0]
	check("a complete look", edit.controls.size() == Survivor.OPTIONS.size() and edit.look.size() == Survivor.OPTIONS.size())
	check("fits the menu", Rect2(Vector2.ZERO, hud.menu.size).encloses(hud.menu.panel.get_rect()), hud.menu.panel.get_rect())
	check("the preview has a figure", edit.doll.portrait and edit.doll.figure != null)
	hud.name_box.text = "Rowan"
	hud.name_box.text_changed.emit("Rowan")
	check("name and appearance stay together", Prefs.get_it("name") == "Rowan" and UIAppearance.chosen(hud) == edit.look)
	await _tap("Turn left", edit)
	check("can turn the preview", edit.doll.turn == 3)
	await _tap("Turn right", edit)
	await _tap("Broad", edit)
	await _tap("Tall", edit)
	check("choice reaches the preview", edit.doll.traits.look.frame == 2 and edit.doll.traits.look.height == 2)
	await _pic("body")
	await _tap("Portrait", edit)
	check("can look closer", edit.doll.close_up)
	await _tap("Full body", edit)
	await _tap("Curved", edit)
	edit.tabs.current_tab = 1
	await wait(0.12)
	edit._pick("face", 3)
	edit._pick("brow", 2)
	var detail: OptionButton = edit.tabs.get_current_tab_control().find_children("*", "OptionButton", true, false).back()
	detail.item_selected.emit(1)
	var swatches := edit.tabs.get_current_tab_control().find_children("*", "UISwatch", true, false)
	await click(swatches[3].get_global_rect().get_center())
	check("features and colours", edit.look.detail == 1 and edit.look.eyes == 3)
	await _pic("face")
	check("face opens in portrait", edit.doll.close_up)
	edit.tabs.current_tab = 2
	await wait(0.15)
	await _tap("Braids", edit)
	await _pic("hair")
	edit.tabs.current_tab = 3
	await wait(0.15)
	await _tap("Wrap", edit)
	edit._pick("cloth", 8)
	await _pic("outfit")
	edit.tabs.current_tab = 4
	edit._pick("earrings", 2)
	edit._pick("pendant", 2)
	edit._pick("paint", 2)
	edit._pick("dye", 1)
	await _pic("accents")
	check("can see jewellery", edit.doll.bust and edit.doll.close_up)
	await _tap("Turn left", edit)
	await _pic("turn")
	await _tap("Turn right", edit)
	check("choice reaches settings", UIAppearance.chosen(hud) == edit.look and edit.look.hair == 5 and edit.look.outfit == 1)
	var original := edit.look.duplicate()
	edit.tabs.current_tab = 5
	await wait(0.15)
	await _tap("Save", edit)
	await _tap("Randomise", edit)
	check("randomise", edit.look != original and Survivor.clean(edit.look) == edit.look)
	await _tap("Undo", edit)
	check("undo", edit.look == original)
	await _tap("Reset", edit)
	check("reset", edit.look == Survivor.complete({}))
	await _tap("Use", edit)
	check("restore saved look", edit.look == original)
	await _pic("saved")
	await _tap("Done", edit)
	check("returns to menu", hud.menu.page == "home" and button("New island", hud.menu) != null)
	Prefs.load_all()
	check("kept between sessions", UIAppearance.chosen(hud) == original)
	main.host_game(hud.who(), 1289)
	calm()
	await wait(0.3)
	check("new player wears the look", main.me.traits.get("look", {}) == original)
	main.me.traits.clothes = {"head": "fur_hood"}
	hud.toggle_screen("look")
	await wait(0.25)
	edit = hud.inside
	check("editor opens in game with the same look", edit.look == original)
	await _tap("Show equipped gear", edit)
	check("can preview gear", edit.doll.traits.has("clothes"))
	await _tap("Hide equipped gear", edit)
	check("can see under a hat", not edit.doll.traits.has("clothes"))
	edit.tabs.current_tab = 2
	edit._pick("whiskers", 5)
	await _pic("island")
	check("the host sees new choices", main.me.traits.get("look", {}).get("whiskers") == 5)
	await _tap("Shave", edit)
	check("shave", edit.doll.traits.beard == 0 and main.me.traits.get("beard", 0) == 0)
	await _tap("Done", edit)
	check("returns to the island", hud.open == "")
	hud.game.size = Vector2(853, 480)
	hud.toggle_screen("look")
	await wait(0.3)
	check("fits at 150 percent", Rect2(Vector2.ZERO, hud.game.size).encloses(hud.frame.get_rect()), hud.frame.get_rect())
	hud.close_screen()
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()
