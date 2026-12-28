class_name Net extends Module
## How players find each other: Steam (app 480 while testing), or an address on the same network.

func host_peer() -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	return p if p.create_server(main.port, main.MOST_PLAYERS - 1) == OK else null

func join_peer(address: String) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	return p if p.create_client(address, main.port) == OK else null
