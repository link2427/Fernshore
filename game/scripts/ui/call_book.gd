class_name UICallBook extends VBoxContainer
## One page per species, one dialect per region. The ear buttons are private
## study recordings. Mimic and the hunting signals are heard across the island.

var ear: Acoustics
var species := ""
var region := 0
var list := ItemList.new()
var detail := UI.column([], 4)
var log_box := UI.column([], 3)
var empty := UI.empty("No calls heard", "sound")
var query: LineEdit
var tabs: TabContainer
var acts := UI.column([], 8)
var last := ""
var last_list := -1
var last_bag := ""

func _init(book: Acoustics, chosen: String) -> void:
	ear = book
	species = chosen
	var h: float = clampf(ear.main.hud.game.size.y - 248.0, 224.0, 334.0)
	custom_minimum_size.x = clampf(ear.main.hud.game.size.x - 136.0, 620.0, 790.0)
	if species == "" and not ear.mine.recent.is_empty(): species = ear.mine.recent[0][0]
	_region()
	query = UI.search(func(_q: String) -> void: _fill_list(), "Heard species")
	list.custom_minimum_size.y = h - 44.0
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	list.add_theme_constant_override("v_separation", 12)
	list.resized.connect(func() -> void: list.fixed_column_width = maxi(110, int(list.size.x) - 34))
	list.item_selected.connect(func(i: int) -> void:
		species = list.get_item_metadata(i)
		_region()
		refresh())
	var left := UI.column([query, list, empty])
	var notes := UI.split(left, detail, 0.37, 16)
	var log_scroll := UI.scroll(log_box, h)
	tabs = UI.tabs([["Calls", notes], ["Recent", log_scroll], ["Signals", acts]])
	tabs.tab_changed.connect(func(_n: int) -> void: refresh())
	if species == "": tabs.current_tab = 2
	add_child(tabs)

func _region() -> void:
	region = AnimalCalls.dialect(ear.main.me.position)
	for event: Array in ear.mine.recent:
		if event[0] == species:
			region = event[1]
			return
	if ear.mine.notes.has(species) and not ear.mine.notes[species].has(region): region = ear.mine.notes[species].keys()[0]

func _fill_list() -> void:
	var kinds: Array = ear.mine.notes.keys()
	if species != "" and species not in kinds: kinds.append(species)
	kinds.sort_custom(func(a: String, b: String) -> bool: return Species.of(a).name < Species.of(b).name)
	var keep := list.get_v_scroll_bar().value
	list.clear()
	var q := query.text.strip_edges().to_lower()
	for kind: String in kinds:
		var label: String = Species.of(kind).name
		if q != "" and not q in label.to_lower(): continue
		var i := list.add_item(label)
		list.set_item_metadata(i, kind)
		list.set_item_tooltip(i, label)
		if kind == species: list.select(i)
	list.visible = list.item_count > 0
	empty.visible = not list.visible
	if last_list < 0 and list.item_count > 0: list.ensure_current_is_visible()
	else: list.get_v_scroll_bar().value = keep
	last_list = ear.mine.notes.size()

func refresh() -> void:
	var bag := ""
	for k: String in Acoustics.KIT: bag += str(ear.main.me.bag.get(k, 0)) + " "
	if bag != last_bag:
		_signals()
		last_bag = bag
	var now := str([species, region, ear.revision, bag, tabs.current_tab])
	if now == last: return
	last = now
	if species == "" and not ear.mine.recent.is_empty():
		species = ear.mine.recent[0][0]
		_region()
	if last_list != ear.mine.notes.size(): _fill_list()
	if tabs.current_tab == 1: _recent()
	if species == "":
		MakingPanel.fill(detail, [UI.empty("No observations", "paw")])
		return
	var title := UI.text(Species.of(species).name, "heading")
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter = MOUSE_FILTER_STOP
	title.tooltip_text = title.text
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var hear := UI.icon_button("sound", _listen.bind(Acoustics.cue(species, region, "separation")), "Hear species")
	var choice := UI.choice(Acoustics.REGIONS, region, func(i: int) -> void:
		region = i
		refresh())
	choice.tooltip_text = "Regional dialect. Herds keep their accent when they move."
	for i in Acoustics.REGIONS.size():
		if ear.mine.notes.get(species, {}).has(i): choice.set_item_icon(i, UI.small_icon("sound", 14))
	var rows := [UI.row([title, hear, choice]), UI.line()]
	for meaning: String in Acoustics.MEANINGS: rows.append(_call(meaning))
	MakingPanel.fill(detail, rows)

func _listen(cue: String, pitch := 1.0) -> void:
	ear.main.mod.sound.play(cue, Vector2.INF, pitch, 0.8)

func _call(meaning: String) -> Control:
	var n := Acoustics.count(ear.mine, species, region, meaning)
	var known := n >= Acoustics.LEARN
	var listen := UI.icon_button("play", _listen.bind(Acoustics.cue(species, region, meaning)), "Play call", 30)
	listen.disabled = n == 0
	var label: String = Acoustics.CAPTIONS[Acoustics.MEANINGS.find(meaning)] if known else "Unfamiliar" if n else "Unheard"
	var word := UI.text(label, "body", UI.INK if known else UI.QUIET)
	word.size_flags_horizontal = SIZE_EXPAND_FILL
	var meter := UI.bar(mini(n, Acoustics.LEARN), Acoustics.LEARN, UI.GOOD if known else UI.WARN)
	meter.custom_minimum_size.x = 62
	meter.mouse_filter = MOUSE_FILTER_STOP
	meter.tooltip_text = "Listen three times to learn a call. A close observation counts twice."
	var action: Control
	if known and Acoustics.LURES.has(meaning):
		var item: String = Acoustics.LURES[meaning]
		var mimic := UI.button("Mimic", _send.bind("acoustics_lure", [species, region, meaning]), "main", item)
		mimic.disabled = ear.main.me.bag.get(item, 0) == 0
		mimic.tooltip_text = "Needs " + Items.NAMES[item].to_lower() if mimic.disabled else "Lure herd mates and hungry predators."
		action = mimic
	elif known:
		action = UI.badge("Learned", UI.GOOD, "check")
	else:
		action = UI.text("%d / %d" % [n, Acoustics.LEARN], "small", UI.QUIET)
	action.custom_minimum_size.x = 102
	return UI.row([listen, word, meter, action], 12)

func _recent() -> void:
	var rows := []
	for e: Array in ear.mine.recent:
		var known := Acoustics.count(ear.mine, e[0], e[1], e[2]) >= Acoustics.LEARN
		var call: String = Acoustics.CAPTIONS[Acoustics.MEANINGS.find(e[2])] if known else "Unfamiliar"
		if e[4] != "": call += " · " + Species.of(e[4]).genus
		var under := "%s · %s · Day %d" % [Acoustics.REGIONS[e[1]], e[3], e[5]]
		var row := UI.row_button("", Species.of(e[0]).name, under, _select.bind(e), UI.badge(call, UI.WARN if e[4] != "" else UI.QUIET))
		var play := UI.icon_button("play", _listen.bind(Acoustics.cue(e[0], e[1], e[2]), e[6]), "Play call")
		rows.append(UI.row([play, row]))
	if rows.is_empty(): rows.append(UI.empty("No calls heard", "sound"))
	MakingPanel.fill(log_box, rows)

func _select(e: Array) -> void:
	species = e[0]
	region = e[1]
	query.clear()
	_fill_list()
	list.ensure_current_is_visible()
	tabs.current_tab = 0

func _signals() -> void:
	var rows := []
	for k: String in Acoustics.KIT:
		var have: int = ear.main.me.bag.get(k, 0)
		var parts := PackedStringArray()
		for ingredient: String in Items.RECIPES[k]:
			parts.append("%d × %s" % [Items.RECIPES[k][ingredient], UI.item_name(ingredient).to_lower()])
		var label := UI.column([UI.text(Items.NAMES[k]), UI.text("  ·  ".join(parts), "small", UI.QUIET)], 2)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		var buttons := []
		for s: String in Acoustics.SIGNALS:
			if Acoustics.SIGNALS[s][0] == k: buttons.append(UI.button(s, _send.bind("acoustics_signal", s)))
		if k == "bone_chime": buttons.append(UI.button("Place", _send.bind("use_item", k)))
		for b: Button in buttons:
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			b.disabled = have < 1
			b.tooltip_text = Acoustics.KIT[k][3] if have else "Craft " + Items.NAMES[k].to_lower()
		var icon := UI.slot(k, have, _craft)
		icon.disabled = have == 0
		label.size_flags_vertical = SIZE_SHRINK_CENTER
		rows.append(UI.row([icon, label] + buttons))
	var make := UI.button("Craft", _craft, "quiet", "craft")
	rows.append(UI.row([UI.spacer(), make]))
	MakingPanel.fill(acts, rows)

func _craft() -> void:
	var craft: Craft = ear.main.mod.craft
	craft.opened = 0
	craft.craft_screen.words = ""
	craft.craft_screen.group = "Signals" if Acoustics.KIT.keys().any(func(k: String) -> bool: return craft.knows(ear.main.me, k)) else "All"
	ear.main.hud.toggle_screen("craft")

func _send(action: String, data: Variant) -> void:
	ear.main.ask(action, data)
	ear.main.hud.close_screen()
