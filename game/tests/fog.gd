extends "res://tests/camera.gd"
# parts: war, kept
## Fog of war: what is seen, what is in the way, scouting and saving.

func open_field() -> Vector2:
	ready_field()
	main.set_process(true)
	calm()
	main.clock = 0.5
	Prefs.set_it("fog", true)
	var p := meadow()
	place(p)
	main.mod.fog.high.fill(0.0)
	await wait(0.5)
	return p

func war() -> void:
	var p := await open_field()
	var f: Fog = main.mod.fog
	check("one sees what is near", f.sight(p + Vector2(150, 0)) > 0.9 and f.been(p + Vector2(150, 0)), f.sight(p + Vector2(150, 0)))
	check("but not what is far", f.sight(p + Vector2(900, 0)) == 0.0 and not f.been(p + Vector2(900, 0)))
	var close := put("duskrunner", p + Vector2(0, 160))
	var far := put("duskrunner", p + Vector2(900, 0))
	check("animals in sight show, others do not", f.sees(close) and not f.sees(far))
	check("nothing tells of a hidden one", main.mod.nature.creature(far.position) == null)
	# scouting with the right button, held still at the right edge
	var size := get_viewport().get_visible_rect().size
	var edge := size * Vector2(0.99, 0.5)
	var e := InputEventMouseMotion.new()
	e.position = get_viewport().get_screen_transform() * edge
	Input.parse_input_event(e)
	push(MOUSE_BUTTON_RIGHT, true, get_viewport().get_screen_transform() * edge)
	await wait(2.0)
	check("holding the right button scouts", main.view.scouting and main.ahead.x > 900.0, main.ahead)
	check("the fog clears there", f.been(p + Vector2(900, 0)) and f.sees(far), f.sight(far.position))
	check("not elsewhere", not f.been(p - Vector2(900, 0)))
	check("the map learns of it", main.mod.map.seen(p + Vector2(1300, 0)))
	push(MOUSE_BUTTON_RIGHT, false, size * 0.5)
	await wait(1.2)
	check("afterwards it is known but not seen", not main.view.scouting and f.been(far.position) and not f.sees(far))
	# a ridge to the west
	var here := Fog.cell(p)
	for y in range(-20, 21): f.high[Fog.at(here + Vector2i(-4, y))] = 6.0
	await wait(0.4)
	check("a ridge is in the way", f.sight(p - Vector2(260, 0)) == 0.0 and f.sight(p + Vector2(260, 0)) > 0.3, [f.sight(p - Vector2(260, 0)), f.sight(p + Vector2(260, 0))])
	f.high.fill(0.0)
	main.clock = 0.0
	await wait(0.4)
	check("at night one sees less far", f.sight(p + Vector2(260, 0)) == 0.0 and f.sight(p + Vector2(60, 0)) > 0.5)
	main.clock = 0.5
	set_view(0, 12, 5.0)
	await wait(0.5)
	check("a low view shows more ahead", f.sight(p + Vector2(0, -800)) > 0.3 and f.sight(p + Vector2(0, 800)) == 0.0)
	Prefs.set_it("fog", false)
	check("it can be turned off", f.sees(far) and f.sight(p - Vector2(5000, 0)) == 1.0)
	Prefs.set_it("fog", true)
	done()

func kept() -> void:
	var p := await open_field()
	var f: Fog = main.mod.fog
	var again: Dictionary = Fog.unpack(Fog.pack(f.mine))
	check("packing loses nothing", again.blocks == f.mine.blocks and again.old == f.mine.old and again.blocks.size() > 2, again.blocks.size())
	var friend: Actor = main.add_player(5, "Robin")
	friend.position = p
	var bits := PackedByteArray()
	bits.resize(Fog.BYTES)
	bits[0] = 1
	var near_by := Fog.block(Fog.cell(p)) + Vector2i(3, 0)
	main._asked(5, "fog_seen", [[near_by, bits], [near_by + Vector2i(500, 0), bits], [near_by, PackedByteArray()]])
	check("the host keeps what a friend saw, within reason", f.of(friend).blocks.has(near_by) and not f.of(friend).blocks.has(near_by + Vector2i(500, 0)))
	check("and not in the host's own fog", not f._been(f.mine, near_by * Fog.BLOCK))
	main._asked(5, "fog_seen", ["nonsense", 3])
	main.drop_actor(5)
	var slot: int = main.number
	var blocks: int = f.mine.blocks.size()
	main.stop()
	check("forgotten in the menu", f.mine.blocks.is_empty())
	await get_tree().process_frame
	main.host_game("Hosty", 0, slot)
	check("the save remembers", f.mine.blocks.size() >= blocks and f.been(p), [blocks, f.mine.blocks.size()])
	Saves.erase(slot)
	done()
