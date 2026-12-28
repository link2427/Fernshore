class_name RiverMenu extends RefCounted
## Pick a river job, see the cost of each section, then choose a site on the island.

const USE := {
	"channel": "Irrigation", "ditch": "Drainage", "reservoir": "Water storage",
	"dam": "Upstream storage", "sluice": "Flow control", "weir": "Seasonal fishing",
	"waterwheel": "Mill, forge and loom", "remove": "Restore riverbed",
}

var rivers: Module
var picked := "channel"
var jobs: VBoxContainer
var detail: VBoxContainer
var last := ""

func _init(owner: Module) -> void:
	rivers = owner

func make() -> Control:
	last = ""
	jobs = UI.column([], 4)
	detail = UI.column([], 10)
	return UI.row([MakingPanel.wide(jobs, 236, 340), UI.card(MakingPanel.wide(detail, 300))], 14)

func _hint(tip: String) -> String:
	return tip.replace("Press E ", "Press " + rivers.main.hud.key_name(KEY_E) + " ")

func _select(id: String) -> void:
	picked = id
	refresh(null)

func refresh(_c: Control) -> void:
	var me: Actor = rivers.main.me
	var now := str([me.bag, picked])
	if now == last: return
	last = now
	var digger: bool = me.bag.get("digging_stick", 0) > 0 or me.bag.get("spade", 0) > 0
	var rows := []
	for id: String in rivers.JOBS:
		var j: Dictionary = rivers.JOBS[id]
		var ready: bool = (not j.dig or digger) and not Items.pick(j.need, me.bag).has("")
		var mark := UI.picture("check", 15, UI.GOOD) if ready else null
		var row := UI.row_button(j.icon, j.name, "", _select.bind(id), mark, id == picked)
		row.tooltip_text = _hint(j.tip)
		rows.append(row)
	MakingPanel.fill(jobs, rows)
	var job: Dictionary = rivers.JOBS[picked]
	var title := UI.column([UI.text(job.name, "heading"), UI.text(USE[picked], "small", UI.QUIET)], 2)
	var top := UI.row([UI.picture(job.icon, 60), title], 12)
	top.tooltip_text = _hint(job.tip)
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	var facts := [top, UI.prose(_hint(job.tip), UI.QUIET, 280.0), UI.line()]
	if job.dig:
		var tools := UI.row([MakingPanel.faint(UI.picture("digging_stick", 36), me.bag.get("digging_stick", 0) == 0),
			UI.text("or", "small", UI.QUIET), MakingPanel.faint(UI.picture("spade", 36), me.bag.get("spade", 0) == 0)], 4)
		var tool := UI.row([UI.text("Digging tool", "body", UI.QUIET if digger else UI.BAD), UI.spacer(), tools])
		tool.tooltip_text = "Digging stick or spade"
		tool.mouse_filter = Control.MOUSE_FILTER_STOP
		facts.append(tool)
		if RiverFlow.CUT.has(picked):
			facts.append(UI.stat("water", "Cut depth", "%.2f m" % RiverFlow.CUT[picked]))
			facts.append(UI.stat("build", "Section", "%.1f × %.1f m" % [Buildings.CELL.x / Art.M, Buildings.CELL.y / Art.M]))
	if not job.need.is_empty():
		facts.append_array(MakingPanel.needs(me, job.need, {}, func() -> void: refresh(null)))
	var action := "Remove" if picked == "remove" else "Dig" if job.dig else "Place"
	var place := UI.button(action, func() -> void: rivers.choose(picked), "danger" if picked == "remove" else "main")
	place.disabled = (job.dig and not digger) or Items.pick(job.need, me.bag).has("")
	place.tooltip_text = _hint(job.tip)
	var gap := UI.spacer()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	facts.append(gap)
	facts.append(place)
	MakingPanel.fill(detail, facts)
