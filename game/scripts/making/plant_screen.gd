class_name PlantScreen extends RefCounted
## Which seed goes in this field.

var farm: Farm
var row: HBoxContainer

func build() -> Control:
	row = UI.row([], 8)
	return row

func refresh(_c: Control) -> void:
	var main := farm.main
	var list := []
	for s: String in farm.seeds(main.me):
		list.append(UI.slot(s, main.me.bag[s], func() -> void:
			main.ask("farm_plant", [main.mod.craft.opened, s])
			main.hud.close_screen()))
	MakingPanel.fill(row, list if not list.is_empty() else [UI.text("No seeds", "body", UI.QUIET)])
