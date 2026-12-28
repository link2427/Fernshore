extends SceneTree
## Invoked by bake.py in a temporary project. This keeps the vertex data out of
## the import queue and gives the exporter ordinary, shared ArrayMesh resources.

func _initialize() -> void:
	var paths := OS.get_cmdline_user_args()
	var file := FileAccess.open(paths[0], FileAccess.READ)
	var book := Resource.new()
	var faces := 0
	var count := 0
	while file.get_position() < file.get_length():
		var key := file.get_pascal_string()
		var n := file.get_32()
		var triangles := file.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		# Packed arrays in Godot's variant format (type, length, raw bytes).
		for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			arrays[kind] = bytes_to_var(file.get_buffer(file.get_32()))
		assert(arrays[Mesh.ARRAY_VERTEX].size() == n)
		assert(arrays[Mesh.ARRAY_INDEX].size() == triangles * 3)
		var mesh := ArrayMesh.new()
		mesh.resource_name = key
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		book.set_meta(key, mesh)
		faces += triangles
		count += 1
	print("Packed %d plants and stones, %d triangles" % [count, faces])
	quit(ResourceSaver.save(book, paths[1], ResourceSaver.FLAG_COMPRESS))
