class_name BothPeer extends MultiplayerPeerExtension
## Several ways to reach the same host at once: Steam and an address on the network. Godot sees one connection.
## Only for hosts. A way in can be added while the game runs.

var ways: Array[MultiplayerPeer] = []
var of := {}                   # player -> the way they came
var target := 0
var channel := 0
var how: MultiplayerPeer.TransferMode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
var refuse := false
var open := true

func add(p: MultiplayerPeer) -> void:
	var index := ways.size()
	ways.append(p)
	p.refuse_new_connections = refuse
	# Capture only the index. Holding the peer in its own signal callbacks
	# keeps the whole host alive after leaving an island.
	p.peer_connected.connect(_arrive.bind(index))
	p.peer_disconnected.connect(_depart.bind(index))

func _arrive(id: int, index: int) -> void:
	if index >= ways.size(): return
	var p := ways[index]
	if of.has(id): p.disconnect_peer(id)
	else:
		of[id] = p
		peer_connected.emit(id)

func _depart(id: int, index: int) -> void:
	if index >= ways.size() or of.get(id) != ways[index]: return
	of.erase(id)
	peer_disconnected.emit(id)

func _next() -> MultiplayerPeer:
	for p in ways: if p.get_connection_status() == CONNECTION_CONNECTED and p.get_available_packet_count() > 0: return p
	return null

func _poll() -> void: for p in ways: p.poll()
func _get_available_packet_count() -> int:
	var n := 0
	for p in ways: if p.get_connection_status() == CONNECTION_CONNECTED: n += p.get_available_packet_count()
	return n
func _get_packet_script() -> PackedByteArray:
	var p := _next()
	return p.get_packet() if p else PackedByteArray()
func _get_packet_peer() -> int:
	var p := _next()
	return p.get_packet_peer() if p else 0
func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	var p := _next()
	return p.get_packet_mode() if p else TRANSFER_MODE_RELIABLE
func _get_packet_channel() -> int:
	var p := _next()
	return p.get_packet_channel() if p else 0

func _put_packet_script(data: PackedByteArray) -> Error:
	if target > 0:
		if not of.has(target): return ERR_INVALID_PARAMETER
		return _put(of[target], target, data)
	for id: int in of: if id != -target: _put(of[id], id, data)
	return OK
func _put(p: MultiplayerPeer, id: int, data: PackedByteArray) -> Error:
	p.set_target_peer(id)
	p.transfer_mode = how
	p.transfer_channel = channel
	return p.put_packet(data)

func _set_target_peer(id: int) -> void: target = id
func _set_transfer_channel(n: int) -> void: channel = n
func _get_transfer_channel() -> int: return channel
func _set_transfer_mode(m: MultiplayerPeer.TransferMode) -> void: how = m
func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return how
func _set_refuse_new_connections(on: bool) -> void:
	refuse = on
	for p in ways: p.refuse_new_connections = on
func _is_refusing_new_connections() -> bool: return refuse
func _get_max_packet_size() -> int: return 1 << 19
func _get_unique_id() -> int: return 1
func _is_server() -> bool: return true
func _is_server_relay_supported() -> bool: return true
func _get_connection_status() -> MultiplayerPeer.ConnectionStatus: return CONNECTION_CONNECTED if open else CONNECTION_DISCONNECTED
func _disconnect_peer(id: int, force: bool) -> void:
	if of.has(id): of[id].disconnect_peer(id, force)
func _close() -> void:
	for p in ways: p.close()
	ways.clear()
	of.clear()
	open = false
