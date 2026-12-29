extends RefCounted
## Assets for building previews, complete objects, and placement ghosts.
## A model is a fresh Node3D, sharing its mesh with all equivalent instances.
const Civil := preload("res://scripts/wild/structure_civil.gd")
const House := preload("res://scripts/wild/structure_house.gd")
const Field := preload("res://scripts/wild/structure_field.gd")
const Works := preload("res://scripts/wild/structure_works.gd")
const Plans := preload("res://scripts/making/buildings.gd")
const MeshKit := preload("res://scripts/wild/structure_mesh.gd")
const STYLES := Plans.STYLES
const PIGMENTS := ["timber","trim","straw","clay","fabric"]
const FINISHES := [
	[], # Unpainted
	["b8ad97","5a4a3d","94845f","94745a","a08a68"],
	["646a4c","3a352a","7e7a52","66634a","7d7450"],
	["8c4f38","4a3026","98834f","7a4a36","9a5a38"],
	["4c4540","2c2624","716852","57483f","5d5048"],
]

static var _library := {}
static var _paints := {}

## Swap the shared paint rather than mutating a mesh another building uses.
static func style(node: Node3D, index: int) -> void:
	if index <= 0 or index >= FINISHES.size(): index = 0
	if index and not _paints.has(index):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/structure.gdshader")
		mat.set_shader_parameter("painted",true)
		for i in PIGMENTS.size():
			var dye := Color(FINISHES[index][i])
			mat.set_shader_parameter(PIGMENTS[i],Vector3(dye.r,dye.g,dye.b))
		_paints[index] = mat
	if node is MeshInstance3D:
		node.material_override = _paints.get(index)
	for child: Node3D in node.get_children():
		style(child,index)

static func supports(kind: String) -> bool:
	return kind in Civil.KINDS or kind in House.KINDS or kind in Field.KINDS or kind in Works.KINDS or Plans.KINDS.get(kind,{}).has("parts")

static func flame(kind: String) -> Vector3:
	match kind:
		"lamp": return Vector3(0,1.39,0)
		"planted_torch": return Vector3(0,1.25,0)
		"torch_stand": return Vector3(0,1.68,0)
		"brazier": return Vector3(0,.947,0)
		"firepit": return Vector3(0,.29,0)
		"hearth": return Vector3(0,.25,.17)
		"oven","bakery": return Vector3(0,.664,.681)
		"forge","smithy": return Vector3(0,.82,.11)
		"kiln": return Vector3(0,.144,.765)
	return Vector3(0,.176,0)

static func stage(data: Dictionary) -> int:
	var g: float = data.get("grow",0.)
	return 3 if g >= 1 else 2 if g > .45 else 1

static func model(kind: String, turn: int, data: Dictionary) -> Node3D:
	var host := Node3D.new()
	host.name = kind
	if Plans.KINDS.get(kind,{}).has("parts"):
		_plan(host,kind,turn,data.get("style",0))
		return host
	if not supports(kind): return host
	var sideways := turn%2 != 0 and (kind in Civil.EDGES or kind in Civil.PAVING)
	var key := kind + ("_side" if sideways else "")
	var busy: bool = not data.get("q",[]).is_empty() or not data.get("out",{}).is_empty()
	match kind:
		"roof","tile_roof":
			key += "_%d_%d_%d_%d" % [data.get("roof_row",0),data.get("roof_depth",1),int(data.get("roof_left",false)),int(data.get("roof_right",false))]
		"channel": key += "_wet" if data.get("wet",false) else ""
		"rain_barrel","cistern": key += "_wet" if data.get("reserve",0.) > 0 else ""
		"hayrack","water_trough","feeding_trough","salt_lick": key += "_full" if data.get("servings",0) > 0 else ""
		"door","gate","wicket": key += "_open" if data.get("open",false) else ""
		"snare","pit_trap","deadfall": key += "_sprung" if data.get("sprung",false) else ""
		"drying_rack","tanning_rack","smokehouse": key += "_loaded" if busy else ""
		"plot","planter": key += "_%s_%d_%d" % [data.get("crop",""),stage(data),int(data.get("wet",false))]
	if not _library.has(key):
		var builder: MeshKit
		if kind in Civil.KINDS: builder = Civil.new()
		elif kind in House.KINDS: builder = House.new()
		elif kind in Field.KINDS: builder = Field.new()
		else: builder = Works.new()
		builder.rng.seed = kind.hash()
		if builder is Civil: builder.build(kind,sideways,data)
		elif builder is House: builder.build(kind,data)
		elif builder is Field: builder.build(kind,data,stage(data))
		elif builder is Works: builder.build(kind,busy)
		# Building and tearing down long roofs can create hundreds of distinct
		# spans. Limit cached history, letting live instances hold their meshes.
		if _library.size() >= 384: _library.erase(_library.keys()[0])
		_library[key] = builder.bake()
	var shape := MeshInstance3D.new()
	shape.mesh = _library[key]
	shape.name = "Structure"
	shape.rotation.y = -turn*PI*.5
	if data.get("style",0): style(shape,data.style)
	host.add_child(shape)
	return host

static func _plan(host: Node3D, kind: String, turn: int, paint: int) -> void:
	var size: Array = Plans.KINDS[kind].parts
	var width: int = size[1] if turn%2 else size[0]
	var depth: int = size[0] if turn%2 else size[1]
	for piece: Array in Plans.pieces(kind):
		var subtype: String = piece[0]
		var cell: Vector2i = piece[2]
		var level: int = piece[3]
		var b: Dictionary = Plans.KINDS[subtype]
		var orientation: int = (piece[1]+turn)%b.get("turns",1)
		var anchor := Vector2(cell-Vector2i(size[0]/2,size[1]))
		var off := Vector2(.5,.5)
		if b.get("snap","free") == "edge": off = Vector2(.5,0) if piece[1] == 0 else Vector2(0,.5)
		anchor += off
		var index := Vector2(cell)+Vector2(.5,.5)-Vector2(size[0],size[1])*.5
		for t in turn:
			anchor = Vector2(-anchor.y,anchor.x)
			index = Vector2(-index.y,index.x)
		if b.get("snap","free") == "roof": anchor.y += .5
		index += Vector2(width,depth)*.5
		var sub := model(subtype,orientation,{"style":paint,"roof_row":depth-1-floori(index.y),"roof_depth":depth,
			"roof_left":index.x>1,"roof_right":index.x<width-1})
		sub.position = Vector3(anchor.x*2.,MeshKit.RISE*level,anchor.y*MeshKit.CELL)
		host.add_child(sub)
