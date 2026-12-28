extends "res://tests/bot.gd"
# parts: hydraulics, seasons, archipelago
## A level, one-square stream isolates each effect without a particular seed.
class Plain extends Island:
	var ice := false
	func make(_seed: int) -> void: pass
	func height(_p: Vector2) -> float: return 0.5
	func natural_ground(p: Vector2) -> int: return Island.RIVER if RiverFlow.cell(p).y == 0 else Island.GRASS
	func frozen(_p: Vector2) -> bool: return ice

func hydraulics() -> void:
	var world := Plain.new(1)
	var flow := RiverFlow.new()
	flow.configure(world)
	world.waterways = flow
	var gate := Vector2i.ZERO
	var wheel := Vector2i(2, 0)
	var weir := Vector2i(4, 0)
	var jobs := {gate: {"kind": "sluice", "open": true}, wheel: {"kind": "waterwheel"}, weir: {"kind": "weir"}}
	flow.sync(jobs)
	for i in 3: flow.step(60.0, 0, 0.0)
	check("open reach turns wheel", flow.power(RiverFlow.center(wheel)) > 0.80)
	check("spawning fish travel up from the mouth", flow.cells[weir].fish >= 2.0, flow.cells[weir].fish)
	check("scour above, deposition behind weir", flow.cells[Vector2i(-7, 0)].silt < 0.0 and flow.cells[Vector2i(3, 0)].silt > 0.0)
	var catch := flow.collect(RiverFlow.center(weir))
	check("empty once, keep fractional catch", catch >= 2 and flow.collect(RiverFlow.center(weir)) == 0 and flow.cells[weir].fish > 0.0)
	jobs[gate].open = false
	for y in range(1, 4): jobs[Vector2i(-1, y)] = {"kind": "channel"}
	var basin := Vector2i(-1, 4)
	jobs[basin] = {"kind": "reservoir"}
	flow.sync(jobs)
	flow.step(60.0, 0, 0.0)
	var downstream := RiverFlow.center(wheel)
	var pool := RiverFlow.center(basin)
	check("closed gate impounds water", flow.cells[Vector2i.LEFT].water > 1.20 and flow.cells[gate].water < RiverFlow.WET)
	check("dry bed slows the mill", flow.power(downstream) < 0.15 and flow.wetland(downstream) < -0.80)
	check("side canal fills a deep pool", world.ground(pool) == Island.POND and world.can_drink(pool))
	check("dry bank within reach", world.walkable(pool + Vector2(36, 0)) and world.can_drink(pool + Vector2(36, 0)))
	check("crops get water", flow.irrigated(pool + Vector2(80, 0)) and not flow.irrigated(pool + Vector2(120, 0)))
	check("herds can find new banks", flow.wetland(pool) > 0.90 and flow.water_target(downstream) != Vector2.INF)
	check("no global effect", flow.water_target(pool + Vector2(1800, 0)) == Vector2.INF and flow.ground(pool * 80.0) == -1)
	var copy := RiverFlow.new()
	copy.configure(world)
	var saved := flow.pack()
	copy.unpack(JSON.parse_string(JSON.stringify(saved)))
	check("late join restores sluice and run", not copy.works[gate].open and absf(copy.cells[weir].fish - flow.cells[weir].fish) < 0.0011)
	check("depth and sediment survive", absf(copy.cells[basin].water - flow.cells[basin].water) < 0.0011 and absf(copy.cells[basin].silt - flow.cells[basin].silt) < 0.0001)
	check("compact snapshot", var_to_bytes(saved).size() < 2400, var_to_bytes(saved).size())
	var previous: Dictionary = copy.cells[gate]
	copy.unpack(saved)
	check("depth updates reuse the survey", is_same(copy.cells[gate], previous))
	jobs[gate].open = true
	flow.sync(jobs)
	flow.step(60.0, 0, 0.0)
	check("opening the gate restores current", flow.power(downstream) > 0.75)
	world.ice = true
	flow.step(1.0, 3, 0.0)
	check("ice stills the river", flow.power(downstream) == 0.0 and world.ground(pool) == Island.SAND and not world.can_drink(pool))
	flow.sync({})
	check("removing the last works releases survey", flow.cells.is_empty() and flow.water_target(downstream) == Vector2.INF)
	world.waterways = null
	get_tree().quit()

func seasons() -> void:
	var flow := RiverFlow.new()
	flow.configure(Plain.new(1))
	var weir := Vector2i.ZERO
	var ditch := Vector2i(0, 30)
	var tank := Vector2i(5, 30)
	flow.sync({weir: {"kind": "weir"}, ditch: {"kind": "ditch"}, tank: {"kind": "reservoir"}})
	flow.cells[ditch].water = 0.3
	flow.step(60.0, 1, 0.0)
	var summer: float = flow.cells[weir].water
	check("summer has no spawning run", flow.cells[weir].fish == 0.0)
	check("a dry ditch draws down the water table", flow.cells[ditch].water < RiverFlow.WET and flow.wetland(RiverFlow.center(ditch)) < -0.50)
	check("isolated reservoir stays dry", flow.cells[tank].water == 0.0)
	for i in 2: flow.step(60.0, 2, 1.0, 1.0)
	check("rain fills storage and flood increases stage", flow.cells[tank].water > RiverFlow.WET and flow.cells[weir].water > summer + 0.30)
	check("the river breaks its banks", flow.cells[Vector2i.DOWN].water > RiverFlow.WET, flow.cells[Vector2i.DOWN].water)
	for i in 3: flow.step(60.0, 2, 0.0)
	check("autumn run reaches weir", flow.cells[weir].fish >= 1.0)
	flow.sync({Vector2i.ZERO: {"kind": "dam"}})
	flow.step(60.0, 1, 0.0)
	check("a dry downstream bed is no longer drinkable", flow.ground(RiverFlow.center(Vector2i.RIGHT)) == Island.SAND and flow.drink(RiverFlow.center(Vector2i.RIGHT)) == 0, flow.cells[Vector2i.RIGHT].water)
	var west := Vector2i(-200, 10)
	var east := Vector2i(200, 10)
	flow.sync({west: {"kind": "reservoir"}, east: {"kind": "reservoir"}})
	flow.step(60.0, 0, 0.0, 0.0, func(p: Vector2) -> Dictionary: return {"rain": 1.0 if p.x < 0.0 else 0.0})
	check("western storms leave eastern storage dry", flow.cells[west].water > RiverFlow.WET and flow.cells[east].water == 0.0)
	get_tree().quit()

func archipelago() -> void:
	var world := World3.new(4242)
	var flow := RiverFlow.new()
	flow.configure(world)
	var river := Vector2i(-500, 138)
	var canal := river + Vector2i.UP
	var pool := canal + Vector2i.UP
	check("river with a dry bank", world.ground(RiverFlow.center(river)) == Island.RIVER and world.ground(RiverFlow.center(canal)) == Island.GRASS)
	flow.sync({river: {"kind": "waterwheel"}, canal: {"kind": "channel"}, pool: {"kind": "reservoir"}})
	flow.step(60.0, 0, 0.0)
	check("local relief feeds canal", flow.cells[canal].water > 0.45 and flow.cells[pool].water > RiverFlow.DEEP)
	check("real river puts out power", flow.power(RiverFlow.center(river)) > 0.3)
	var reverse := RiverFlow.new()
	reverse.configure(world)
	reverse.sync({pool: {"kind": "reservoir"}, canal: {"kind": "channel"}, river: {"kind": "waterwheel"}})
	for i in 60: reverse.step(1.0, 0, 0.0)
	check("survey order and time batching agree", reverse.pack().chart == flow.pack().chart)
	get_tree().quit()
