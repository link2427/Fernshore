class_name UIItemGrid extends HFlowContainer
## Squares with items. Showing another list keeps the squares, so nothing flickers.

var act := Callable()
var columns := 0
var slots: Array[UISlot] = []
var least := 0                 # empty squares are added up to this many

func _init(list: Variant = [], what := Callable(), wide := 0) -> void:
	act = what
	columns = wide
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)
	if wide > 0: custom_minimum_size.x = wide * (UILook.SLOT + 6) - 6
	show_items(list)

func show_items(list: Variant) -> void:
	var all := []
	if list is Dictionary: for k: String in list: all.append({"item": k, "n": list[k]})
	else: for e: Variant in list: all.append(e if e is Dictionary else {"item": e})
	while all.size() < least: all.append({"item": ""})
	while slots.size() < all.size():
		var s := UISlot.new()
		s.pressed.connect(func() -> void: if act.is_valid() and s.item != "": act.call(s.item))
		add_child(s)
		slots.append(s)
	for i in slots.size():
		slots[i].visible = i < all.size()
		if i >= all.size(): continue
		var e: Dictionary = all[i]
		slots[i].put(e.item, e.get("n", 1), e.get("chosen", false), e.get("wear", -1.0))
		slots[i].disabled = e.get("locked", false)
		slots[i].key_name = e.get("key", "")
		slots[i].tip_more = e.get("tip", [])
