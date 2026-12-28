class_name UIBasic extends RefCounted
## Plain windows for crafting, the bag and the body. A module that adds a screen with the same name takes its place.

static func fill_in(hud: Hud) -> void:
	for k: Array in [["craft", {"title": "Craft", "sign": "craft", "key": KEY_C, "build": _craft.bind(hud), "refresh": _craft_new.bind(hud)}],
			["bag", {"title": "Bag", "sign": "bag", "key": KEY_I, "build": _bag.bind(hud), "refresh": _bag_new.bind(hud)}],
			["health", {"title": "Body", "sign": "health", "key": KEY_H, "build": _body.bind(hud), "refresh": _body_new.bind(hud)}],
			["guide", {"title": "Cretaceous field guide", "sign": "journal", "key": KEY_K, "build": func() -> Control: return UIFieldGuide.new(hud.main)}],
			["look", {"title": "Appearance", "sign": "friend", "key": KEY_L, "build": func() -> Control: return UIAppearance.new(hud.main)}]]:
		if not hud.screens.has(k[0]): hud.add_screen(k[0], k[1])

static func _craft(hud: Hud) -> Control:
	var list := UI.column([], 4)
	for r: String in Items.RECIPES:
		var need := UI.row([], 4)
		for k: String in Items.RECIPES[r]:
			var s := UI.slot(k, Items.RECIPES[r][k])
			s.custom_minimum_size = Vector2(36, 36)
			s.mouse_filter = Control.MOUSE_FILTER_PASS
			s.focus_mode = Control.FOCUS_NONE
			need.add_child(s)
		var b := UI.row_button(r if r != "campfire" else "fire", UI.item_name(r), "", func() -> void: hud.main.ask("make", r), need)
		b.set_meta("makes", r)
		list.add_child(b)
	list.custom_minimum_size.x = 360
	return list

static func _craft_new(c: Control, hud: Hud) -> void:
	for b in c.get_children(): b.disabled = not Items.can_make(b.get_meta("makes"), hud.main.me.bag)

static func _bag(hud: Hud) -> Control:
	var g := UI.items(hud.main.me.bag, hud.game.use_item, 7)
	g.least = 28
	return g

static func _bag_new(g: Control, hud: Hud) -> void:
	var list := []
	for k: String in Items.ORDER: if hud.main.me.bag.get(k, 0) > 0: list.append({"item": k, "n": hud.main.me.bag[k], "chosen": hud.main.me.hold == k})
	(g as UIItemGrid).show_items(list)
	for s in (g as UIItemGrid).slots: s.drag = func() -> Variant: return {"item": s.item} if s.item != "" else null

static func _body(_hud: Hud) -> Control:
	var v := UI.column([], 8)
	v.custom_minimum_size.x = 280
	return v

static func _body_new(c: Control, hud: Hud) -> void:
	for n in c.get_children(): n.queue_free()
	var b: Body = hud.main.me.body
	for m: Array in [["health", hud.main.me.hp, 100.0, ""], ["energy", b.energy, Body.STORE_ABOVE, "%d kcal" % b.energy], ["protein", b.protein, 100.0, "%d g" % b.protein], ["water", b.water, 100.0, "%d%%" % b.water]]:
		c.add_child(UI.meter(m[0], m[1], m[2], Color.TRANSPARENT, m[3] if m[3] != "" else str(roundi(m[1]))))
	c.add_child(UI.line())
	for s: Array in [["weight", "Weight", "%.1f kg" % b.weight()], ["fat", "Fat", "%.1f kg" % b.fat], ["muscle", "Muscle", "%.1f kg" % b.muscle], ["stomach", "Stomach", "%d%%" % b.full], ["run", "Speed", "%d%%" % (b.speed() * 100.0)], ["pain", "Strength", "%d%%" % (b.strength() * 100.0)]]:
		c.add_child(UI.stat(s[0], s[1], s[2]))
