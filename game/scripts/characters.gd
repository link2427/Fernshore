extends RefCounted
## The client carries a local profile across LAN and Steam connections. Only
## the host selects island character IDs. Network peers and names may change.
## An old island's guests get IDs immediately, before anyone reconnects.

const NEW := "+new"
const PROFILE_FILE := "survivor.cfg"
var host_id := ""
var migrating := false
var legacy_ids := {}                 # original guest name -> ID, for world migration
var _bindings := {}                  # island-specific profile digest -> character ID
var _available := {}                 # unclaimed character ID -> old display name
var claim := ""                      # client, reset on each connection
var choosing := false

func _new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func profile() -> String:
	# A separate file keeps renaming, changing looks and resetting settings
	# independent of island progress. Test players have their own Saves.dir.
	var location := Saves.dir.path_join(PROFILE_FILE)
	var local := ConfigFile.new()
	if FileAccess.file_exists(location):
		if local.load(location) != OK: return ""
		var existing: Variant = local.get_value("survivor", "profile", "")
		if existing is String and existing.length() == 32 and existing.is_valid_hex_number(): return existing
		return ""
	if DirAccess.make_dir_recursive_absolute(Saves.dir) != OK: return ""
	var key := _new_id()
	local.set_value("survivor","profile",key)
	if local.save(location) != OK: return ""
	return key

func start(old: Dictionary) -> String:
	var saved: Dictionary = old.get("characters",{})
	host_id = saved.get("host","")
	if host_id.is_empty(): host_id = _new_id()
	_bindings = saved.get("bindings",{}).duplicate()
	_available = saved.get("unclaimed",{}).duplicate()
	legacy_ids = saved.get("legacy",{}).duplicate()
	migrating = not old.is_empty() and saved.is_empty()
	if migrating:
		var friends := {}
		for name: String in old.get("friends",{}):
			var id := _new_id()
			legacy_ids[name] = id
			_available[id] = name
			var player: Dictionary = old.friends[name]
			player["title"] = name
			friends[id] = player
		old.friends = friends
		if old.get("host",{}).get("title","") != "":
			legacy_ids[old.host.title] = host_id
	return host_id

func pack() -> Dictionary:
	return {"host":host_id,"bindings":_bindings.duplicate(),"unclaimed":_available.duplicate(),"legacy":legacy_ids.duplicate()}

## Used while unpacking a legacy island. The host was saved separately and
## had no saved name, so a non-guest owner belonged to the host.
func owner_id(previous: String) -> String:
	if not migrating or previous == "" or previous == host_id or legacy_ids.values().has(previous): return previous
	return legacy_ids.get(previous,host_id)

func legacy_name(id: String) -> String:
	var previous: Variant = legacy_ids.find_key(id)
	return previous if previous is String else ""

func temporary(peer: int) -> String:
	# Direct simulation players have no joined client. A real welcome
	# replaces this provisional value before restoring any module data.
	return host_id if peer == 1 and host_id != "" else _new_id()

## Unclaimed names are offered explicitly. Starting fresh never consumes
## another person's save, even when the display names are identical.
func resolve(key: Variant, selection: Variant = "") -> Dictionary:
	if not key is String or key.length() != 32 or not key.is_valid_hex_number():
		return {"error":"Your local survivor profile could not be read or saved. Check the islands folder and try again."}
	if not selection is String or host_id == "":
		return {"error":"The character selection is unavailable. Try joining again."}
	var local: String = (host_id + "/" + key).sha256_text()
	if _bindings.has(local): return {"id":_bindings[local]}
	var id := ""
	if selection == "" and not _available.is_empty():
		return {"choices":_available.duplicate()}
	if selection != "" and selection != NEW:
		if not _available.has(selection):
			return {"error":"That survivor has already been claimed. Join again to choose another."}
		id = selection
		_available.erase(id)
	else:
		id = _new_id()
	_bindings[local] = id
	return {"id":id}
