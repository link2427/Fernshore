class_name Saves extends RefCounted
## Islands kept on the host's computer. Each one is a small file, with the previous save beside it as a spare.

const FORMAT := 1
static var dir := "user://islands"

static func path(n: int) -> String:
	return "%s/island_%d.save" % [dir, n]

static func write(n: int, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var to := path(n)
	var f := FileAccess.open(to + ".new", FileAccess.WRITE)
	if f == null: return false
	data["format"] = FORMAT
	f.store_var(data)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	# The old save is only replaced once the new one is safely written and can be read back
	if not ok or _read(to + ".new").is_empty(): return false
	if not _read(to).is_empty():
		# Never remove the current good save if rotation fails.
		if FileAccess.file_exists(to + ".old") and DirAccess.remove_absolute(to + ".old") != OK: return false
		if DirAccess.rename_absolute(to, to + ".old") != OK: return false
	elif FileAccess.file_exists(to) and DirAccess.remove_absolute(to) != OK: return false
	if DirAccess.rename_absolute(to + ".new", to) == OK: return true
	if not FileAccess.file_exists(to) and FileAccess.file_exists(to + ".old"):
		DirAccess.copy_absolute(to + ".old", to)
	return false

static func read(n: int) -> Dictionary:
	var d := _read(path(n))
	return d if not d.is_empty() else _read(path(n) + ".old")

static func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() < 8: return {}
	# get_var reads the size first, so a file that was cut short is spotted before it is used
	if f.get_32() + 4 != f.get_length(): return {}
	f.seek(0)
	var d: Variant = f.get_var()
	if not d is Dictionary or d.get("format", 0) != FORMAT: return {}
	for k: String in ["seed", "clock", "days", "things", "fires", "animals", "host", "friends", "at"]:
		if not d.has(k): return {}
	return d

## Every island on this computer, the last one played first.
static func all() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for file in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		var n := file.trim_prefix("island_").get_slice(".", 0).to_int()
		if n <= 0 or found.any(func(o: Dictionary) -> bool: return o.n == n): continue
		var d := read(n)
		if not d.is_empty(): found.append({"n": n, "name": d.get("name", "Island %d" % n), "mode": d.get("mode", "standard"), "days": d.days, "at": d.at, "friends": d.friends.keys().map(func(id: String) -> String: return d.friends[id].get("title",id))})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at > b.at if a.at != b.at else a.n > b.n)
	return found

static func free_number() -> int:
	var n := 1
	while FileAccess.file_exists(path(n)) or FileAccess.file_exists(path(n) + ".old"): n += 1
	return n

static func erase(n: int) -> void:
	for end: String in ["", ".old", ".new"]:
		if FileAccess.file_exists(path(n) + end): DirAccess.remove_absolute(path(n) + end)
