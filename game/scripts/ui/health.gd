class_name HealthScreen extends VBoxContainer
## The body and health screen (H), and the same for a friend you help (X).

const WIDE := 400.0
var main: Node2D
var who := 0                   # 0 for yourself, else a friend's number
var part := ""
var shown := ""
var figure := BodyFigure.new()
var vitals := {}               # name -> [bar, words]
var wounds := UI.column([], 6)
var things := HFlowContainer.new()
var stores := {}
var build := {}
var kind: Label
var trend: Label
var marks: Label

func _init(m: Node2D, friend := 0) -> void:
	main = m
	who = friend
	figure.picked.connect(func(k: String) -> void:
		part = k
		shown = ""
		refresh())
	var list := UI.column([], 4)
	for k: String in ["Health", "Blood", "Temperature", "Rest", "Calm"]: list.add_child(measure(vitals, k, UI.BAD if k in ["Health", "Blood"] else UI.GOOD))
	var right := UI.column([list, UI.scroll(wounds, 216.0), things], 10)
	right.custom_minimum_size.x = WIDE
	things.custom_minimum_size.x = WIDE
	var injuries := UI.row([figure, right], 20)
	if who != 0:
		add_child(injuries)
		return
	var food := UI.column([], 7)
	food.add_child(measure(stores, "Energy", UI.WARN))
	food.add_child(measure(stores, "Protein", UI.GOOD))
	for k: String in Nutrition.STORES:
		var r := measure(stores, Nutrition.STORES[k][2], UI.GOOD)
		r.tooltip_text = "Too little: " + Nutrition.LACK[k].to_lower()
		r.mouse_filter = Control.MOUSE_FILTER_STOP
		food.add_child(r)
	food.add_child(measure(stores, "Water", UI.MOSS.lightened(0.35)))
	food.add_child(measure(stores, "Stomach", UI.QUIET))
	kind = UI.text("", "heading")
	trend = UI.text("", "small", UI.WARN)
	marks = UI.text("", "small", UI.QUIET)
	var frame := UI.column([kind], 7)
	for k: String in ["Muscle", "Fat", "Weight", "Strength", "Speed", "Breath", "Warmth", "Toughness", "Healing"]: frame.add_child(measure(build, k, UI.GOOD))
	frame.add_child(trend)
	frame.add_child(marks)
	add_child(UI.tabs([["Injuries", pad(injuries)], ["Nutrition", pad(food)], ["Physique", pad(frame)]]))

static func pad(kid: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["top", "left", "right", "bottom"]: m.add_theme_constant_override("margin_" + side, UI.GAP)
	m.add_child(kid)
	return m

func measure(to: Dictionary, name: String, color: Color) -> Control:
	var bar := UI.bar(0.0, 100.0, color)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := UI.text(name, "body", UI.QUIET)
	label.custom_minimum_size.x = 118
	var words := UI.text("", "small")
	words.custom_minimum_size.x = 64
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	to[name] = [bar, words]
	return UI.row([label, bar, words])

func put(to: Dictionary, name: String, value: float, words: String) -> void:
	to[name][0].value = value
	to[name][1].text = words

## The same, in red when it runs low
func put_store(name: String, value: float, words: String) -> void:
	put(stores, name, value, words)
	var bad := value < 15.0
	if stores[name].size() < 3: stores[name].append(false)
	if stores[name][2] == bad: return
	stores[name][2] = bad
	stores[name][0].add_theme_stylebox_override("fill", UI.box(UI.BAD if bad else UI.GOOD, 0, 4))

func refresh() -> void:
	if main.me == null: return
	var on: Actor = main.me if who == 0 else main.actors.get(who)
	if on == null or who != 0 and on.position.distance_to(main.me.position) > 110.0:
		main.hud.close_screen.call_deferred()
		return
	if who != 0 and main.mod.coop.seen.get("id", 0) != who: return
	var p: Dictionary = main.mod.medical.of(main.me) if who == 0 else main.mod.coop.seen.body
	put(vitals, "Health", on.hp, "%d%%" % roundi(on.hp))
	put(vitals, "Blood", p.blood, "%d%%" % roundi(p.blood))
	put(vitals, "Temperature", clampf((p.core - 30.0) * 10.0, 0.0, 100.0), "%.1f °C" % p.core)
	put(vitals, "Rest", 100.0 - p.tired, "%d%%" % roundi(100.0 - p.tired))
	put(vitals, "Calm", p.calm, "%d%%" % roundi(p.calm))
	if who == 0: _numbers()
	# the lists are only made anew when something changed, so a click is never lost
	var list := []
	for w: Dictionary in p.wounds: list.append([w, main.mod.medical.options(main.me, on, w, main.mod.medical.of(main.me).known)])
	list.sort_custom(func(m: Array, n: Array) -> bool: return m[0].bleed * 4.0 + m[0].germs + m[0].bad > n[0].bleed * 4.0 + n[0].germs + n[0].bad)
	var now := str([part, p.ill.keys().map(func(i: String) -> Array: return [i, roundi(p.ill[i] * 20.0)]), main.me.bag, p.marks.size(),
		list.map(func(l: Array) -> Array: return [l[0].id, state_of(l[0]), roundi(l[0].bad * 20.0), l[1]])])
	if now == shown: return
	shown = now
	_figure(p)
	for box: Control in [wounds, things]:
		for n in box.get_children():
			box.remove_child(n)
			n.queue_free()
	for i: String in p.ill:
		var bar := UI.bar(p.ill[i], 1.0, UI.BAD)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wounds.add_child(UI.card(UI.row([UI.text(Medical.ILLS[i].name), bar])))
	for l: Array in list:
		if part == "" or l[0].part == part: wounds.add_child(_wound(l[0], l[1]))
	if wounds.get_child_count() == 0: wounds.add_child(UI.text("No injuries", "body", UI.QUIET))
	for i: String in Items.ORDER:
		var n: int = main.me.bag.get(i, 0)
		if n <= 0: continue
		if who != 0: things.add_child(UI.slot(i, n, func() -> void: give(i)))
		elif Items.DATA.get(i, {}).has("medicine") and main.mod.medical.can_take(main.me, i):
			var b := UI.button("%s  %d" % [Items.NAMES[i], n], func() -> void: treat(i, -1), "quiet", i)
			b.tooltip_text = "\n".join(main.mod.medical.does(i))
			things.add_child(b)
	if who != 0:
		for i: String in Items.ORDER:
			if main.me.bag.get(i, 0) > 0 and Items.DATA.get(i, {}).has("medicine") and main.mod.medical.can_take(main.me, i):
				things.add_child(UI.button("Give to swallow: " + Items.NAMES[i].to_lower(), func() -> void: treat(i, -1), "quiet"))

func state_of(w: Dictionary) -> String:
	var s := []
	if w.bleed > 0.02: s.append("bleeding")
	if Medical.stage(w) > 0: s.append(Medical.STAGES[Medical.stage(w)].to_lower())
	elif Medical.KINDS[w.kind].open and w.dirt > 0.3 and w.dress <= 0.0: s.append("dirty")
	if w.closed: s.append("closed")
	if w.dress > 0.0: s.append("old dressing" if w.age > 420.0 else "dressed")
	if w.set: s.append("set")
	if w.splint > 0.0: s.append("splinted")
	return ", ".join(s)

func _wound(w: Dictionary, can: Array) -> Control:
	var state := UI.text(state_of(w).capitalize().to_lower(), "small", UI.BAD if w.bleed > 0.02 or Medical.stage(w) > 1 else UI.QUIET)
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar := UI.bar(w.bad, 1.0, UI.WARN.lerp(UI.BAD, w.bad))
	bar.custom_minimum_size.x = 70
	var acts := HFlowContainer.new()
	for c: Array in can:
		var b := UI.button(c[1], func() -> void: treat(c[0], w.id), "quiet" if Medical.HANDS.has(c[0]) else "normal")
		b.disabled = c[2] != ""
		b.tooltip_text = c[2] if c[2] != "" else "\n".join(main.mod.medical.does(c[0]))
		acts.add_child(b)
	var rows := [UI.row([UI.text(Medical.title(w)), state, bar])]
	if not can.is_empty(): rows.append(acts)
	return UI.card(UI.column(rows, 6))

func _figure(p: Dictionary) -> void:
	var s := {}
	for w: Dictionary in p.wounds:
		var k: Dictionary = s.get_or_add(w.part, {"bad": 0.0, "germs": 0.0})
		k.bad = minf(1.0, k.bad + w.bad)
		k.germs = maxf(k.germs, w.germs)
		if w.bleed > 0.02: k.bleed = true
		if w.dress > 0.0: k.dress = true
		if w.splint > 0.0: k.splint = true
	for m: Array in p.marks: s.get_or_add(m[0], {})["scar"] = true
	figure.show_state(s, part)

func treat(what: String, wound: int) -> void: main.ask("medical_treat", [who if who != 0 else main.me.id, what, wound])
func give(item: String) -> void: main.ask("coop_give", [who, item, 1])

func _numbers() -> void:
	var b: Body = main.me.body
	var n: Dictionary = main.mod.nutrition.of(main.me)
	put(stores, "Energy", b.energy / Body.ENERGY_MAX * 100.0, "%d kcal" % roundi(b.energy))
	put_store("Protein", b.protein, "%d%%" % roundi(b.protein))
	put(stores, "Water", b.water, "%d%%" % roundi(b.water))
	put(stores, "Stomach", b.full, "%d%%" % roundi(b.full))
	for k: String in Nutrition.STORES: put_store(Nutrition.STORES[k][2], n[k], "%d%%" % roundi(n[k]))
	var t: Dictionary = main.mod.nutrition.type(main.me)
	kind.text = t.name
	put(build, "Muscle", b.muscle / 48.0 * 100.0, "%.1f kg" % b.muscle)
	put(build, "Fat", b.fat / 45.0 * 100.0, "%.1f kg" % b.fat)
	put(build, "Weight", b.weight() / 1.27, "%.1f kg" % b.weight())
	var pace := b.speed()
	for m: Module in main.mod.values(): pace *= m.speed(main.me)
	var power: float = main.strength(main.me)
	put(build, "Strength", power * 60.0, "%d%%" % roundi(power * 100.0))
	put(build, "Speed", pace * 85.0, "%d%%" % roundi(pace * 100.0))
	put(build, "Breath", main.most_breath(main.me) / 1.7, "%d" % roundi(main.most_breath(main.me)))
	put(build, "Warmth", 50.0 + t.warm * 8.0, "%+d °C" % roundi(t.warm))
	put(build, "Toughness", 50.0 / t.takes, "%d%%" % roundi(100.0 / t.takes))
	var mends: float = main.mod.nutrition.mends(main.me)
	put(build, "Healing", mends * 60.0, "%d%%" % roundi(mends * 100.0))
	var now := PackedStringArray()
	if b.growing(): now.append("Gaining muscle")
	elif b.protein <= 0.0 or b.starving(): now.append("Losing muscle")
	if b.energy > Body.STORE_ABOVE: now.append("Gaining fat")
	elif b.energy < Body.HUNGRY: now.append("Burning fat")
	trend.text = ", ".join(now)
	trend.visible = trend.text != ""
	var had := PackedStringArray()
	for m: Array in main.mod.medical.of(main.me).marks:
		had.append({"scar": "Scar, " + Medical.PART_NAMES[m[0]], "limp": "Crooked leg", "finger": "Missing finger", "eye": "Blind in one eye"}[m[1]] + ", day %d" % m[3])
	marks.text = "\n".join(had)
	marks.visible = marks.text != ""
