class_name UISlot extends Button
## A square with an item: how many, how worn, which key. Can be dragged when `drag` is set and dropped on when `drop` is.

var item := ""
var n := 0
var wear := -1.0               # 0 broken, 1 new, -1 nothing to show
var key_name := ""
var facts := {}                # actual material, condition and weight of this particular tool
var tip_more := []             # more lines for the tooltip: [[sign, words], ...]
var drag := Callable()         # func() -> Variant: what is being dragged, null for nothing
var may_drop := Callable()     # func(data) -> bool
var drop := Callable()         # func(data) -> void
var other := Callable()        # func(): right click
var bare := ""                 # a sign to show while it is empty

func _init(what := "", many := 1, act := Callable(), chosen := false) -> void:
	UI._pressed(self, act)
	custom_minimum_size = Vector2(UILook.SLOT, UILook.SLOT)
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	put(what, many, chosen)

func put(what: String, many := 1, chosen := false, worn := -1.0) -> void:
	if item != what: facts = {}
	item = what
	n = many
	wear = worn
	theme_type_variation = "SlotOn" if chosen else "Slot"
	tooltip_text = UI.item_name(what) if what != "" else ""
	queue_redraw()

func _draw() -> void:
	var s := size
	var a := 0.35 if disabled else 1.0
	if item != "":
		var p := s.x * 0.13
		draw_texture_rect(UI.icon(item), Rect2(p, p - 1, s.x - p * 2, s.y - p * 2), false, Color(1, 1, 1, a))
	elif bare != "": draw_texture_rect(UI.icon(bare), Rect2(s * 0.3, s * 0.4), false, Color(UILook.FAINT, 0.5))
	var f := UILook.font(600)
	if n > 1 and item != "":
		var w := f.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var at := Vector2(s.x - w - 5, s.y - (9 if wear >= 0.0 else 6))
		draw_string_outline(f, at, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(0.04, 0.06, 0.06, 0.9 * a))
		draw_string(f, at, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UI.INK, a))
	if wear >= 0.0 and item != "":
		draw_rect(Rect2(6, s.y - 7, s.x - 12, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(6, s.y - 7, (s.x - 12) * clampf(wear, 0.0, 1.0), 3), UI.GOOD if wear > 0.5 else UI.WARN if wear > 0.2 else UI.BAD)
	if key_name != "":
		var key := key_name.left(4)
		draw_string_outline(f, Vector2(5, 14), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, UILook.GLASS)
		draw_string(f, Vector2(5, 14), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UI.INK, 1.0 if item != "" else 0.65))

func _make_custom_tooltip(_t: String) -> Object: return UI.item_tip(item, tip_more, facts) if item != "" else null

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and other.is_valid():
		other.call()
		accept_event()

func _get_drag_data(_at: Vector2) -> Variant:
	if item == "" or not drag.is_valid(): return null
	var d: Variant = drag.call()
	if d == null: return null
	var hold := Control.new()
	var p := UI.picture(item, 48)
	p.size = Vector2(48, 48)
	p.position = Vector2(-24, -24)
	hold.add_child(p)
	set_drag_preview(hold)
	return d

func _can_drop_data(_at: Vector2, data: Variant) -> bool: return drop.is_valid() and (not may_drop.is_valid() or may_drop.call(data))
func _drop_data(_at: Vector2, data: Variant) -> void:
	UI.sound("click")
	drop.call(data)
