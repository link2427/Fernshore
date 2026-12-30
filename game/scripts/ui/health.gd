class_name HealthScreen extends VBoxContainer
## H opens your own record. Shift+X opens the same anatomy view for a companion.
## All treatments and wardrobe changes are requests rechecked by the host.

const WIDE := 446.0
const COLORS := [UI.WARN, UI.GOOD, UI.COLD]
const GUIDES := {
	"food_poisoning": "Drains water. Rest, drink and try gut tea or charcoal.",
	"parasites": "Drains energy until treated. Use gut tea or Drewria.",
	"fever": "Raises body heat and thirst. Check wounds for infection and use fever tea.",
	"pneumonia": "Cuts breath sharply. Stay warm, dry and rested. Chest tea helps.",
	"cave_lung": "Reduces breath. Leave the cave to recover or use chest tea.",
	"marsh_fever": "Heat comes in waves. Rest, drink and use fever tea.",
	"scurvy": "Slows healing. Restore vitamin C with fruit or Vitiphyllum.",
	"poison": "Costs health every second. Take charcoal as soon as possible.",
}
const REGIONS := {
	"head": "Head injuries blur sight. Severe cuts can damage an eye.",
	"chest": "Injuries here shorten your breath. A friend can stitch your back.",
	"belly": "Abdominal wounds reduce your stamina.",
	"arm": "An injured lead arm weakens strikes. Two-handed tools use both arms.",
	"leg": "Leg wounds slow movement. Running slows fracture recovery.",
}
const EXPLAIN := {
	"Health": "Wounds, lost blood, illness and severe cold limit recovery.",
	"Blood": "Pressure and dressings slow blood loss. Fluids help restore blood.",
	"Rest": "Fatigue reduces stamina. Rest in shelter or sleep in a bed.",
	"Core": "Stay warm and dry in the cold. Shed heavy layers in the heat.",
	"Calm": "Light and company help in the dark. Untreated pain makes fear worse.",
	"Wet": "Wet layers lose warmth. Dry off by a fire or keep rain out with a cloak.",
	"Energy": "Digestion fills this reserve. Below 300 kcal you burn fat and lose stamina.",
	"Protein": "Together with exercise and energy, protein builds muscle and helps healing.",
	"Water": "Running, fever and heat spend more water. Low water slows healing.",
	"Stomach": "Food digests over time. Wait for room before another large meal.",
	"Muscle": "Train while well fed. Protein, water and energy convert work into muscle.",
	"Body fat": "A reserve for hunger. Extra fat keeps you warm but slows movement.",
	"Weight": "Body weight changes resting energy use.",
	"Strength": "Muscle, your working arm, fatigue, injuries and illness change strike power.",
	"Speed": "Includes load, terrain, leg conditioning, injuries and illness.",
	"Breath": "Maximum stamina after build, conditioning, nutrition, blood loss and fatigue.",
	"Healing": "Rest, shelter and good nutrition speed healing. Cold and thirst slow it.",
	"Cold": "Time in the cold lowers the temperature you can tolerate by up to 4 °C.",
	"Heat": "Time in the heat raises the temperature you can tolerate by up to 4 °C.",
	"Composure": "Surviving fear helps you stay calm in the dark.",
	"Endurance": "Frequent work reduces the energy cost of exertion by up to 20%.",
}
var main: Node2D
var who := 0
var part := ""
var gear := false
var focus_icon := ""
var focus_wound := -1
var shown := 0
var meals_shown := 0
var figure := BodyFigure.new()
var vitals := {}
var wounds := UI.column([], 8)
var stores := {}
var build := {}
var section := UI.text("", "heading")
var prognosis := UI.text("", "small", UI.QUIET)
var pace_note := UI.text("", "small", UI.WARN)
var flip := UI.button("Show back", _turn, "quiet")
var wardrobe := UI.button("Clothing", _wardrobe, "quiet")
var overview := UI.button("All regions", _clear_part, "quiet")
var care_scroll: ScrollContainer
var history: Control
var meals: VBoxContainer
var meal_help: Label
var trend: Label
var kind: Label
var marks: Label
var skin: Label
var change: Label
var appearance: HFlowContainer
var hand: Button
var grooming := {}

func _init(m: Node2D, friend := 0) -> void:
	main = m
	who = friend
	figure.picked.connect(_pick)
	figure.size_flags_horizontal = SIZE_EXPAND_FILL
	var atlas := UI.card(UI.column([figure, UI.line(), UI.row([flip, UI.spacer(), wardrobe])]), "Well")
	var rows := []
	for pair: Array in [["Health", "Blood"], ["Core", "Rest"], ["Calm", "Wet"]]:
		rows.append(UI.split(measure(vitals, pair[0], UI.GOOD, 50), measure(vitals, pair[1], UI.GOOD, 50)))
	section.size_flags_horizontal = SIZE_EXPAND_FILL
	prognosis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pace_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	care_scroll = UI.scroll(wounds, 246)
	care_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	var right := UI.column([UI.row([section, overview]), UI.column(rows, 4), prognosis, pace_note, UI.line(), care_scroll], 7)
	right.custom_minimum_size.x = WIDE
	var injuries := UI.row([atlas, right], 17)
	if who != 0:
		add_child(injuries)
		return
	var pages := UI.tabs([["Anatomy", pad(injuries)], ["Nutrition", pad(_nutrition())], ["Physique", pad(_physique())]])
	# Hidden tabs have no layout yet. Wrapped labels there report a very tall
	# minimum until first shown, so reserve one stable footprint explicitly.
	pages.custom_minimum_size = Vector2(773, 492)
	add_child(pages)

func _nutrition() -> Control:
	var food := UI.column([], 6)
	for i in 3:
		var label: String = ["Energy", "Protein", "Water"][i]
		food.add_child(measure(stores, label, COLORS[i]))
	food.add_child(measure(stores, "Stomach", UI.QUIET))
	food.add_child(UI.line())
	for k: String in Nutrition.STORES:
		var r := measure(stores, Nutrition.STORES[k][2], UI.GOOD)
		r.tooltip_text = "A shortage causes " + Nutrition.LACK[k].to_lower() + "."
		food.add_child(r)
	meal_help = UI.text("", "small", UI.WARN)
	meal_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	food.add_child(meal_help)
	history = Control.new()
	history.custom_minimum_size.y = 88
	history.draw.connect(_chart)
	var key := UI.row([UI.text("Energy", "small", COLORS[0]), UI.text("Protein", "small", COLORS[1]), UI.text("Water", "small", COLORS[2]), UI.spacer(), UI.text("Now", "small", UI.QUIET)])
	meals = UI.column([], 8)
	var scroll := UI.scroll(meals, 222)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	return UI.split(UI.scroll(UI.section("Reserves", food), 366), UI.column([UI.section("Last 24 hours", UI.card(UI.column([history, key]), "Well")), scroll], 12), 0.47)

func _physique() -> Control:
	kind = UI.text("", "heading")
	trend = UI.text("", "small", UI.WARN)
	change = UI.text("", "small", UI.QUIET)
	marks = UI.text("", "small", UI.WARN)
	skin = UI.text("", "small", UI.QUIET)
	for l: Label in [trend, marks, change, skin]: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var frame := UI.column([kind, trend], 7)
	for k: String in ["Muscle", "Body fat", "Weight", "Strength", "Speed", "Breath", "Healing"]:
		frame.add_child(measure(build, k, UI.GOOD))
	frame.add_child(change)
	frame.add_child(marks)
	var skills := UI.column([], 6)
	for k: String in ["Cold", "Heat", "Composure", "Endurance"]:
		skills.add_child(measure(build, k, UI.COLD if k == "Cold" else UI.WARN))
	skills.add_child(UI.line())
	hand = UI.button("", _swap, "quiet")
	hand.tooltip_text = "Switch lead hand for one-handed tools and weapons."
	skills.add_child(UI.field("Lead hand", hand))
	for k: String in Medical.Vitals.LIMBS:
		var r := measure(build, Medical.PART_NAMES[k].capitalize(), UI.GOOD)
		r.tooltip_text = "Run or haul to gain speed and breath." if k.ends_with("leg") else "Work with this arm to gain striking power."
		skills.add_child(r)
	appearance = UI.flow([])
	for k: String in ["bathe", "hair", "beard"]:
		var b := UI.button({"bathe": "Bathe", "hair": "Trim hair", "beard": "Shave"}[k], func() -> void: main.ask("medical_care", k), "quiet")
		grooming[k] = b
		appearance.add_child(b)
	skills.add_child(skin)
	skills.add_child(appearance)
	return UI.split(UI.scroll(frame, 390), UI.scroll(UI.section("Adaptation", skills), 390), 0.48, 22)

static func pad(kid: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["top", "left", "right", "bottom"]: m.add_theme_constant_override("margin_" + side, UI.GAP)
	m.add_child(kid)
	return m

func measure(to: Dictionary, label: String, color: Color, width := 112) -> Control:
	var bar := UI.bar(0.0, 100.0, color)
	bar.custom_minimum_size = Vector2(45, 7)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	var title := UI.text(label, "small" if width == 50 else "body", UI.QUIET)
	title.custom_minimum_size.x = width
	var words := UI.text("", "small")
	words.custom_minimum_size.x = 63
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	to[label] = [bar, words, color]
	var row := UI.row([title, bar, words], 6)
	row.tooltip_text = EXPLAIN.get(label, "")
	row.mouse_filter = MOUSE_FILTER_STOP
	return row

func put(to: Dictionary, label: String, value: float, words: String, danger := false) -> void:
	var line: Array = to[label]
	line[0].value = value
	line[1].text = words
	line[0].add_theme_stylebox_override("fill", UI.fill(UI.BAD if danger else line[2]))
	line[1].add_theme_color_override("font_color", UI.BAD if danger else UI.INK)

func _pick(k: String) -> void:
	focus_wound = -1
	focus_icon = ""
	part = k
	care_scroll.scroll_vertical = 0
	refresh()

func _turn() -> void:
	figure.turn()
	refresh()

func _inspect(w: Dictionary) -> void:
	if w.part in ["chest", "belly"] and w.back != figure.rear: figure.turn()
	_pick(w.part)

func _wardrobe() -> void:
	gear = not gear
	wardrobe.text = "Conditions" if gear else "Clothing"
	care_scroll.scroll_vertical = 0
	refresh()

func _clear_part() -> void: _pick("")

## Called after a player chooses a status icon. Jump to the matching wound
## even when a different, more severe injury would normally sort first.
func focus_effect(icon: String) -> void:
	if who != 0 or main.me == null: return
	var pages: TabContainer = get_child(0)
	gear = false
	wardrobe.text = "Clothing"
	part = ""
	focus_wound = -1
	focus_icon = icon
	care_scroll.scroll_vertical = 0
	var needs := icon in ["energy", "stomach", "water", "protein", "salt", "fat", "vitamin", "hunger", "thirst"]
	pages.current_tab = 1 if needs else 2 if icon in ["stamina", "strength", "breath"] else 0
	if icon in ["pain", "injured", "blood", "bleeding", "infection", "broken_bone", "limp"]:
		var best := -1.0
		for w: Dictionary in main.mod.medical.of(main.me).wounds:
			if icon == "broken_bone" and w.kind != "fracture" or icon == "limp" and not w.part.ends_with("leg"): continue
			var n: float = w.bleed if icon in ["blood", "bleeding"] else w.germs if icon == "infection" else _urgency(w)
			if n <= best: continue
			best = n
			part = w.part
			focus_wound = w.id
			if w.part in ["chest", "belly"] and w.back != figure.rear: figure.turn()
	refresh()

func _swap() -> void:
	var is_left: bool = main.mod.medical.of(main.me).adapt.left
	main.ask("medical_care", "right" if is_left else "left")

func refresh() -> void:
	if main.me == null: return
	var on: Actor = main.me if who == 0 else main.actors.get(who)
	if on == null or who != 0 and (on.dead or on.position.distance_to(main.me.position) > 100.0):
		main.hud.close_screen.call_deferred()
		return
	if who != 0 and main.mod.coop.seen.get("id", 0) != who: return
	var med: Medical = main.mod.medical
	var p: Dictionary = med.of(main.me) if who == 0 else main.mod.coop.seen.body
	var hp: float = on.hp if who == 0 else main.mod.coop.seen.hp
	var cap := med.most_hp(p)
	put(vitals, "Health", hp, "%d%%" % roundi(hp), hp < 40.0)
	put(vitals, "Blood", p.blood, "%d%%" % roundi(p.blood), p.blood < 60.0)
	put(vitals, "Core", clampf((p.core - 30.0) * 10.0, 0.0, 100.0), "%.1f °C" % p.core, p.core < 36.2 or p.core > 38.4)
	put(vitals, "Rest", 100.0 - p.tired, "%d%%" % roundi(100.0 - p.tired), p.tired > 75.0)
	put(vitals, "Calm", p.calm, "%d%%" % roundi(p.calm), p.calm < 30.0)
	put(vitals, "Wet", p.wet * 100.0, "%d%%" % roundi(p.wet * 100.0), p.wet > 0.6)
	section.text = (on.title if who != 0 else "Whole body") if part == "" else Medical.PART_NAMES[part].capitalize()
	overview.visible = part != ""
	var status := "Feels like %.0f °C" % p.feel
	if on.traits.has("down"): status = "Down for up to %d s   ·   %d%% revived" % [roundi(Coop.DOWN * on.traits.down), roundi(on.traits.get("rescue", 0.0) * 100.0)]
	elif p.adapt.aftercare > 0.0: status += "   ·   Recovering for %d s. Rest halves this time." % ceili(p.adapt.aftercare)
	elif p.core < 36.2: status += "   ·   Shivering burns energy. Dry off by a fire."
	elif p.core > 38.4: status += "   ·   Losing water. Cool down and drink."
	elif cap < 99.5: status += "   ·   Recovery limited to %d%% health." % roundi(cap)
	else: status += "   ·   Select a region to inspect it."
	prognosis.text = status
	var slower := PackedStringArray()
	med.movement(p, slower)
	if who == 0:
		var load_factor: float = main.mod.craft.speed(main.me)
		if load_factor < 0.995: slower.append("Load −%d%%" % roundi(100 * (1.0 - load_factor)))
	pace_note.visible = not slower.is_empty()
	pace_note.text = "Movement   ·   " + "   ·   ".join(slower)
	if who == 0: _numbers(p)
	var list := []
	for w: Dictionary in p.wounds:
		list.append([w, med.options(main.me, on, w, med.of(main.me).known)])
	list.sort_custom(func(m: Array, n: Array) -> bool: return _priority(m[0]) > _priority(n[0]))
	# Keep buttons and scroll position stable through network updates.
	var now := hash([part, gear, figure.rear, focus_icon, focus_wound, main.me.bag, med.of(main.me).known, on.traits.get("clothes", {}), p.marks, p.sleep, p.adapt.left, p.tired > 15.0 or main.dark() > 0.5,
		p.ill.keys().map(func(i: String) -> Array: return [i, roundi(p.ill[i] * 20.0)]),
		list.map(func(l: Array) -> Array: return [l[0].id, state_of(l[0]), roundi(l[0].bad * 20.0), l[1]])])
	_figure(p, on)
	if now == shown: return
	shown = now
	_empty(wounds)
	if gear: _clothes(on)
	else: _conditions(p, list)

static func _urgency(w: Dictionary) -> float:
	return w.bleed * 5.0 + w.germs + w.bad

func _priority(w: Dictionary) -> float:
	return _urgency(w) + (10.0 if w.id == focus_wound else 0.0)

static func _empty(node: Control) -> void:
	for n in node.get_children():
		node.remove_child(n)
		n.queue_free()

func _conditions(p: Dictionary, list: Array) -> void:
	var treated := {}
	var illness_first: bool = part == "" and (focus_icon in ["poison", "sick"] or p.ill.has("poison"))
	if illness_first: _illnesses(p, treated)
	if part != "":
		var group := part.get_slice("_", 1) if "_" in part else part
		wounds.add_child(UI.prose(REGIONS[group], UI.QUIET))
		if who == 0 and group == "arm" and part == Medical.Vitals.arm(p.adapt):
			wounds.add_child(UI.button("Switch lead hand", _swap, "quiet"))
		for m: Array in p.marks:
			if m[0] == part: wounds.add_child(UI.text(_mark(m), "small", UI.WARN))
	var count := 0
	for entry: Array in list:
		if part == "" or entry[0].part == part:
			wounds.add_child(_wound(entry[0], entry[1]))
			count += 1
	if count == 0 and (part != "" or p.ill.is_empty()):
		wounds.add_child(UI.text("No injuries here" if part != "" else "No injuries", "body", UI.GOOD))
	if part == "" and not illness_first: _illnesses(p, treated)
	if who == 0:
		var actions := UI.flow([])
		var rest_key: String = main.hud.key_name(KEY_Z)
		var sleep_ready: bool = p.tired > 15.0 or main.dark() > 0.5
		if p.sleep == 0:
			actions.add_child(UI.button("Sit and rest" if sleep_ready else "Sit and rest   ·   " + rest_key, func() -> void: main.ask("medical_care", "rest"), "quiet"))
			if sleep_ready: actions.add_child(UI.button("Sleep   ·   " + rest_key, func() -> void: main.ask("medical_sleep"), "quiet"))
		else: actions.add_child(UI.button(("Wake up" if p.sleep == 2 else "Stand up") + "   ·   " + rest_key, func() -> void: main.ask("medical_wake")))
		wounds.add_child(actions)
		if count == 0 and p.ill.is_empty() and part == "":
			wounds.add_child(UI.prose("Press %s to rest or wake. Set home at a bed to return there after death. A bed, walls and a nearby fire improve recovery." % rest_key, UI.QUIET))
	var medicines := UI.flow([])
	var gifts := UI.flow([])
	for i: String in Items.ORDER:
		var n: int = main.me.bag.get(i, 0)
		if n <= 0: continue
		if who != 0: gifts.add_child(UI.slot(i, n, func() -> void: main.ask("coop_give", [who, i, 1])))
		if not treated.has(i) and Items.DATA.get(i, {}).has("medicine") and main.mod.medical.can_take(main.me, i):
			var b := UI.button("%s  ×%d" % [Items.NAMES[i], n], func() -> void: treat(i, -1), "quiet", i)
			b.tooltip_text = "\n".join(main.mod.medical.does(i))
			medicines.add_child(b)
	if medicines.get_child_count() > 0: wounds.add_child(UI.section("Give orally" if who != 0 else "Take by mouth", medicines))
	else: medicines.free()
	if gifts.get_child_count() > 0: wounds.add_child(UI.section("Give an item", gifts))
	else: gifts.free()

func _illnesses(p: Dictionary, treated: Dictionary) -> void:
	var order: Array = p.ill.keys()
	order.sort_custom(func(i: String, j: String) -> bool:
		if i == "poison" or j == "poison": return i == "poison" and j != i
		return p.ill[i] > p.ill[j])
	for i: String in order:
		var level: float = p.ill[i]
		var illness: Dictionary = Medical.ILLS[i]
		var row := UI.field(illness.name, UI.text("%d%%" % roundi(level * 100.0), "small", UI.BAD))
		var weakness := UI.text("Breath −%d%%   ·   Strength −%d%%" % [roundi(level * (1.0 - illness.breath) * 100), roundi(level * (1.0 - illness.power) * 100)], "small", UI.WARN)
		var card := UI.column([row, weakness, UI.prose(GUIDES[i], UI.QUIET)], 4)
		var cures: Array = main.mod.medical.remedies(main.me, i)
		if not cures.is_empty():
			var actions := UI.flow([])
			for item: String in cures:
				var label: String = ("Take " if who == 0 else "Give ") + Items.NAMES[item].to_lower()
				var b := UI.button(label, func() -> void: treat(item, -1), "normal", item)
				b.tooltip_text = "\n".join(main.mod.medical.does(item))
				actions.add_child(b)
				treated[item] = true
			card.add_child(actions)
		else:
			card.add_child(UI.text("No known remedy in your bag", "small", UI.WARN))
		wounds.add_child(UI.card(card))

func _clothes(on: Actor) -> void:
	var worn: Dictionary = on.traits.get("clothes", {})
	var med: Medical = main.mod.medical
	var total: float = med.clothes(on, "warm") * (1.0 - 0.6 * (med.of(on).wet if who == 0 else main.mod.coop.seen.body.wet))
	wounds.add_child(UI.text("%.1f °C warmth   ·   %d%% rain cover   ·   %d%% armour" % [total, roundi(minf(0.9, med.clothes(on, "dry")) * 100), roundi(minf(0.6, med.clothes(on, "armour")) * 100)], "small", UI.COLD))
	var count := 0
	for slot: String in worn:
		if part != "" and not slot in BodyFigure.SLOTS[part]: continue
		var i: String = worn[slot]
		var details := UI.column([UI.text(Items.NAMES.get(i, i)), UI.text(_clothing_stats(i), "small", UI.QUIET)], 3)
		details.size_flags_horizontal = SIZE_EXPAND_FILL
		var row := UI.row([UI.picture(i, 30), details])
		if who == 0: row.add_child(UI.button("Take off", func() -> void: main.ask("craft_off", slot), "quiet"))
		wounds.add_child(UI.card(row))
		count += 1
	if count == 0: wounds.add_child(UI.text("No clothing here", "body", UI.QUIET))
	if who != 0: return
	var available := UI.flow([])
	for i: String in Items.ORDER:
		if main.me.bag.get(i, 0) <= 0: continue
		var piece: Dictionary = Items.DATA.get(i, {}).get("clothes", {})
		if piece.is_empty() or part != "" and not piece.slot in BodyFigure.SLOTS[part]: continue
		var b := UI.button(Items.NAMES[i], func() -> void: main.ask("craft_wear", i), "quiet", i)
		b.tooltip_text = _clothing_stats(i)
		available.add_child(b)
	if available.get_child_count() > 0: wounds.add_child(UI.section("Wear from bag", available))
	else:
		available.free()
		wounds.add_child(UI.prose("Make clothing or bring a spare to change here. Wet layers lose up to 60% of their warmth.", UI.QUIET))

static func _clothing_stats(item: String) -> String:
	var piece: Dictionary = Items.DATA.get(item, {}).get("clothes", {})
	return "%+.1f °C   ·   %d%% dry   ·   %d%% armour" % [piece.get("warm", 0), roundi(piece.get("dry", 0) * 100), roundi(piece.get("armour", 0) * 100)]

static func state_of(w: Dictionary) -> String:
	var s := PackedStringArray()
	if w.bleed > 0.02: s.append("bleeding  %.2f blood/s" % w.bleed)
	if Medical.stage(w) > 0: s.append(Medical.STAGES[Medical.stage(w)].to_lower())
	elif Medical.KINDS[w.kind].open and w.dirt > 0.3 and w.dress <= 0.0: s.append("dirty")
	if w.closed: s.append("closed")
	if w.dress > 0.0: s.append("old dressing" if w.age > 420.0 else "dressed")
	if w.set: s.append("set")
	if w.splint > 0.0: s.append("splinted")
	return "  ·  ".join(s)

static func _next(w: Dictionary) -> String:
	if w.bleed > 0.1: return "Apply pressure to slow blood loss, then cover the wound."
	if Medical.stage(w) > 1: return "Healing has stopped. Remove old wraps and apply a germ-fighting herb."
	if w.kind == "fracture" and not w.set: return "Set the bone and splint it. An untreated leg can heal crooked."
	if w.kind == "fracture" and w.splint <= 0.0: return "Add a splint to support the bone as it heals."
	if w.dress > 0.0 and w.age > 420.0: return "Replace the old dressing to prevent infection."
	if w.dirt > 0.18 and w.dress <= 0.0 and Medical.KINDS[w.kind].open: return "Wash before stitching. Closing a dirty wound can trap germs."
	if w.worst > 0.6 and not w.closed and w.kind in ["bite", "cut", "puncture"]: return "Use a sinew suture. A friend can stitch hard-to-reach wounds."
	return "Rest, water and a good meal speed recovery."

func _wound(w: Dictionary, can: Array) -> Control:
	var severity := roundi(w.bad * 100.0)
	var label := UI.text("%d%%" % severity, "small", UI.BAD if severity >= 50 else UI.WARN)
	var title := UI.button(Medical.title(w), func() -> void: _inspect(w), "quiet")
	title.tooltip_text = "Inspect " + Medical.PART_NAMES[w.part]
	var rows := [UI.row([title, UI.spacer(), label])]
	var state := state_of(w)
	if not state.is_empty(): rows.append(UI.text(state.left(1).to_upper() + state.substr(1), "small", UI.BAD if w.bleed > 0.02 or Medical.stage(w) > 1 else UI.QUIET))
	var guide := UI.text(_next(w), "small", UI.QUIET)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.append(guide)
	if not can.is_empty():
		var actions := UI.flow([])
		var available := can.filter(func(c: Array) -> bool: return c[2] == "")
		available.append_array(can.filter(func(c: Array) -> bool: return c[2] != ""))
		for c: Array in available:
			var b := UI.button(c[1], func() -> void: treat(c[0], w.id), "main" if c[0] == "press" else "quiet")
			b.disabled = c[2] != ""
			b.tooltip_text = c[2] if c[2] != "" else Medical.ADVICE.get(c[0], "\n".join(main.mod.medical.does(c[0])))
			if b.disabled:
				actions.add_child(UI.column([b, UI.text(c[2], "small", UI.WARN)], 2))
			else: actions.add_child(b)
		rows.append(actions)
	return UI.card(UI.column(rows, 5))

func _figure(p: Dictionary, on: Actor) -> void:
	var s := {}
	var hidden := 0
	for w: Dictionary in p.wounds:
		if w.part in ["chest", "belly"] and w.back != figure.rear:
			hidden += 1
			continue
		var k: Dictionary = s.get_or_add(w.part, {"bad": 0.0, "germs": 0.0})
		k.bad = minf(1.0, k.bad + w.bad)
		k.germs = maxf(k.germs, w.germs)
		if w.bleed > 0.02: k.bleed = true
		if w.dress > 0.0: k.dress = true
		if w.splint > 0.0: k.splint = true
	for m: Array in p.marks: s.get_or_add(m[0], {})["scar"] = true
	flip.text = "Show front" if figure.rear else "Show back"
	if hidden > 0: flip.text += "  ·  %d" % hidden
	figure.show_state(s, part, on, gear)

func treat(what: String, wound: int) -> void:
	var args := [who if who != 0 else main.me.id, what, wound]
	if what == "sear" or (what == "set" and who == 0):
		UI.confirm(Medical.HANDS[what] + "?", Medical.HANDS[what], func() -> void: main.ask("medical_treat", args), Medical.ADVICE[what])
	else: main.ask("medical_treat", args)

func _chart() -> void:
	if main.me == null: return
	var p: Dictionary = main.mod.nutrition.of(main.me)
	var b: Body = main.me.body
	var points: Array = p.history.duplicate()
	points.append(PackedFloat32Array([100.0 * b.energy / Body.ENERGY_MAX, b.protein, b.water]))
	var extent := history.size - Vector2(12, 12)
	for i in 5:
		var y := 6.0 + i * extent.y / 4.0
		history.draw_line(Vector2(6, y), Vector2(extent.x + 6, y), Color(UI.QUIET, 0.15))
	for i in 3:
		var line := PackedVector2Array()
		for j in points.size():
			var x := 1.0 - (points.size() - 1 - j) / 24.0
			line.append(Vector2(6 + extent.x * x, 6 + extent.y * (1.0 - points[j][i] / 100.0)))
		if line.size() > 1: history.draw_polyline(line, COLORS[i], 1.8, true)
		history.draw_circle(line[-1], 3.0, COLORS[i], true, -1, true)
	if points.size() < 8:
		history.draw_string(UILook.font(400), Vector2(12, 40), "Readings every hour", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.QUIET)

func _food(b: Body, n: Dictionary) -> void:
	history.queue_redraw()
	var warnings := PackedStringArray()
	if main.mod.nutrition.wastes(n): warnings.append("Add fat or carbohydrates to use more of your food.")
	elif b.water < 25.0: warnings.append("Drink soon. Dehydration slows recovery.")
	elif b.energy < Body.HUNGRY: warnings.append("Low energy reduces stamina. Eat a filling meal.")
	for k: String in Nutrition.STORES:
		if n[k] < 15.0: warnings.append("Low %s. %s." % [Nutrition.STORES[k][2].to_lower(), Nutrition.LACK[k]])
	meal_help.text = "\n".join(warnings) if not warnings.is_empty() else "Digesting %d kcal and %d protein." % [roundi(b.gut_cal), roundi(b.gut_protein)] if b.full > 0.0 else "Reserves stable. Hover over a nutrient to see what it affects."
	meal_help.add_theme_color_override("font_color", UI.WARN if not warnings.is_empty() else UI.QUIET)
	var now := hash([n.meals, main.me.bag, floori(b.full)])
	if now == meals_shown: return
	meals_shown = now
	_empty(meals)
	if n.meals.is_empty(): meals.add_child(UI.text("No meals recorded yet", "small", UI.QUIET))
	else:
		var recent := UI.column([], 5)
		for meal: Array in n.meals:
			var what: String = meal[0]
			var cals: float = Items.FOOD.get(what, [0.0])[0]
			recent.add_child(UI.row([UI.text("Day %d   %02d:00" % [meal[1], meal[2]], "small", UI.QUIET), UI.text(Items.NAMES.get(what, what), "small"), UI.spacer(), UI.text("%d kcal" % roundi(cals), "small", UI.WARN)]))
		meals.add_child(UI.section("Recent meals", recent))
	var available := UI.flow([])
	for i: String in Items.ORDER:
		if main.me.bag.get(i, 0) <= 0 or not Items.FOOD.has(i): continue
		var v: Array = Items.FOOD[i]
		var button := UI.button(Items.NAMES[i], func() -> void: main.ask("eat", i), "quiet", i)
		button.disabled = not b.can_eat(v[3])
		button.tooltip_text = "Stomach full" if button.disabled else "Raw food can make you ill." if i.begins_with("raw_") else "%d kcal   ·   %d protein   ·   %d water" % [v[0], v[1], v[2]]
		available.add_child(button)
	if available.get_child_count() > 0: meals.add_child(UI.section("Eat from bag", available))
	else: available.free()

static func _mark(m: Array) -> String:
	return "%s  ·  %s  ·  day %d" % [{"scar": "Scar", "limp": "Crooked leg", "finger": "Missing finger", "eye": "Blind in one eye"}.get(m[1], "Scar"), Medical.PART_NAMES[m[0]], m[3]]

func _numbers(p: Dictionary) -> void:
	var b: Body = main.me.body
	var n: Dictionary = main.mod.nutrition.of(main.me)
	put(stores, "Energy", b.energy / Body.ENERGY_MAX * 100.0, "%d kcal" % roundi(b.energy), b.energy < Body.HUNGRY)
	put(stores, "Protein", b.protein, "%d%%" % roundi(b.protein), b.protein < 15)
	put(stores, "Water", b.water, "%d%%" % roundi(b.water), b.water < 20)
	put(stores, "Stomach", b.full, "%d%%" % roundi(b.full))
	for k: String in Nutrition.STORES: put(stores, Nutrition.STORES[k][2], n[k], "%d%%" % roundi(n[k]), n[k] < 15)
	_food(b, n)
	var t: Dictionary = main.mod.nutrition.type(main.me)
	kind.text = "%s   ·   %+.0f °C   ·   %d%% toughness" % [t.name, t.warm, roundi(100.0 / t.takes)]
	put(build, "Muscle", b.muscle / 48.0 * 100.0, "%.1f kg" % b.muscle)
	put(build, "Body fat", b.fat / 45.0 * 100.0, "%.1f kg" % b.fat)
	put(build, "Weight", b.weight() / 1.27, "%.1f kg" % b.weight())
	var pace := b.speed()
	for module: Module in main.mod.values(): pace *= module.speed(main.me)
	var power: float = main.strength(main.me)
	put(build, "Strength", power * 60.0, "%d%%" % roundi(power * 100.0))
	put(build, "Speed", pace * 85.0, "%d%%" % roundi(pace * 100.0))
	put(build, "Breath", main.most_breath(main.me) / 1.7, "%d" % roundi(main.most_breath(main.me)))
	var mends: float = main.mod.medical.mends(main.me, p)
	put(build, "Healing", mends * 50.0, "%d%%" % roundi(mends * 100.0))
	var now := PackedStringArray()
	if b.growing(): now.append("Gaining muscle")
	elif b.protein <= 0.0 or b.starving(): now.append("Losing muscle")
	if b.energy > Body.STORE_ABOVE: now.append("Gaining fat")
	elif b.energy < Body.HUNGRY: now.append("Burning fat")
	trend.text = "   ·   ".join(now) if not now.is_empty() else "Run or work, then eat protein to build muscle."
	var had := PackedStringArray()
	for m: Array in p.marks: had.append(_mark(m))
	marks.text = "\n".join(had)
	marks.visible = not had.is_empty()
	if n.history.is_empty(): change.text = ""
	else:
		var first: PackedFloat32Array = n.history[0]
		var gain := snappedf(b.muscle - first[3], 0.01)
		var stored := snappedf(b.fat - first[4], 0.01)
		change.text = "Change over the last day\n%+.2f kg muscle   ·   %+.2f kg fat" % [gain + 0.0, stored + 0.0]
	var d: Dictionary = p.adapt
	for entry: Array in [["Cold", d.cold], ["Heat", d.heat], ["Composure", d.nerve], ["Endurance", d.work]]:
		put(build, entry[0], entry[1] * 100.0, "%d%%" % roundi(entry[1] * 100.0))
	for k: String in Medical.Vitals.LIMBS: put(build, Medical.PART_NAMES[k].capitalize(), d.limbs[k] * 100.0, "%d%%" % roundi(d.limbs[k] * 100.0))
	hand.text = "Left   ·   Switch" if d.left else "Right   ·   Switch"
	skin.text = "Grime %d%%   ·   Mud %d%%   ·   Tan %d%%" % [roundi(d.grime * 100), roundi(d.mud * 100), roundi(d.tan * 100)]
	grooming.bathe.disabled = not main.island.can_drink(main.me.position)
	grooming.bathe.tooltip_text = "Wash off dirt and blood by fresh water. Dirt raises the infection risk of new cuts."
	grooming.hair.disabled = d.hair < 1.0 or main.me.bag.get("knife", 0) <= 0
	grooming.hair.tooltip_text = "Growth %d / 3. Requires a knife." % int(d.hair)
	grooming.beard.visible = main.me.looks().get("beard", false)
	grooming.beard.disabled = d.beard < 1.0
	grooming.beard.tooltip_text = "Growth %d / 3." % int(d.beard)
