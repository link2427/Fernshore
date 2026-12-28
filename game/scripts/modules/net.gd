class_name Net extends Module
## How players find each other: Steam (app 480 while testing), or an address on the same network. A host is open to both at once.
## The game never needs Steam: without it, or without its plug-in, only the address is left. Steam is only reached through `steam`.

const APP := 480               # Spacewar, Steam's own test game. Everybody shares it, so lobbies carry "game" = GAME
const GAME := "fernshore"
const PRIVATE := 0
const FRIENDS := 1
const REAL_FRIENDS := 4        # Steam's flag for people on the friends list

signal changed                 # friends, invites or the lobby are different now

var steam: Object              # null when there is no Steam
var id := 0
var lobby := 0
var going := 0                 # the lobby I am trying to get into
var host: BothPeer
var invites := {}              # lobby -> who asked
var asked_for := {}            # lobbies whose details were asked for
var told_day := 0
var wait := 0.0
var testing := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	testing = Array(args).any(func(a: String) -> bool: return a.begins_with("--bot="))
	if (testing and not "--steam" in args) or not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"): return
	var s := Engine.get_singleton("Steam")
	var r: Dictionary = s.call("steamInitEx", APP, false)
	if r.get("status", 1) != 0: return
	steam = s
	id = steam.getSteamID()
	for k: Array in [["lobby_created", _made_lobby], ["lobby_joined", _in_lobby], ["lobby_invite", _invited], ["join_requested", _wants], ["lobby_data_update", func(_ok: int, _l: int, _m: int) -> void: changed.emit()], ["persona_state_change", func(_who: int, _f: int) -> void: changed.emit()]]:
		if steam.has_signal(k[0]): steam.connect(k[0], k[1])
	if steam.has_method("initRelayNetworkAccess"): steam.initRelayNetworkAccess()      # so that the first connection is quick
	var at := args.find("+connect_lobby")      # started by accepting an invite
	if at >= 0 and at + 1 < args.size(): join_lobby.call_deferred(args[at + 1].to_int())

func _process(dt: float) -> void:
	if steam == null: return
	steam.run_callbacks()
	wait -= dt
	if wait > 0.0: return
	wait = 2.0
	if main.playing and main.days != told_day: _describe()

func _exit_tree() -> void:
	leave()
	if steam: steam.steamShutdown()
	steam = null

func works() -> bool: return steam != null
func my_name() -> String: return steam.getPersonaName() if steam else ""

# ------------------------------------------------------------ hosting
func host_peer() -> MultiplayerPeer:
	host = BothPeer.new()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(main.port, main.MOST_PLAYERS - 1) == OK: host.add(p)
	elif steam == null: return null
	if steam: _open.call_deferred()
	return host

func _open() -> void:
	if host == null: return
	var p: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	if p.create_host(0) != OK: return
	host.add(p)
	steam.createLobby(PRIVATE if testing else FRIENDS, main.MOST_PLAYERS)

func _made_lobby(ok: int, which: int) -> void:
	if ok != 1: return
	if not main.hosting:      # left again before Steam was done
		steam.leaveLobby(which)
		return
	lobby = which
	_describe()
	changed.emit()

func _describe() -> void:
	told_day = main.days
	if lobby == 0: return
	if main.hosting:
		for k: Array in [["game", GAME], ["version", main.VERSION], ["name", main.island_name], ["day", str(main.days)], ["host", main.my_name], ["mode", main.mod.rules.mode]]: steam.setLobbyData(lobby, k[0], k[1])
	if testing: return      # friends never see a test
	steam.setRichPresence("status", "Day %d" % main.days)
	steam.setRichPresence("connect", "+connect_lobby %d" % lobby)
	steam.setRichPresence("steam_player_group", str(lobby))
	steam.setRichPresence("steam_player_group_size", str(steam.getNumLobbyMembers(lobby)))

# ------------------------------------------------------------ joining
func join_peer(address: String) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	return p if p.create_client(address, main.port) == OK else null

func join_lobby(which: int) -> void:
	if steam == null or which == 0 or which == lobby: return
	if (main.playing or main.joining) and not main.stop(): return
	going = which
	invites.erase(which)
	main.hud.say("Connecting")
	steam.joinLobby(which)
	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		if going == which: _failed("No answer from Steam"))

func _failed(reason: String) -> void:
	going = 0
	leave()
	main.hud.show_menu(reason)

func _in_lobby(which: int, _may: int, _locked: bool, answer: int) -> void:
	if which != going: return      # one's own lobby reports here too
	if answer != 1:
		_failed({2: "That game has ended", 4: "The island is full"}.get(answer, "Could not join"))
		return
	lobby = which
	if steam.getLobbyData(which, "game") != GAME: _failed("That is another game")
	elif steam.getLobbyData(which, "version") != main.VERSION: _failed("Host version %s · Your version %s. Open the launcher to update." % [steam.getLobbyData(which, "version"), main.VERSION])
	else:
		going = 0
		var p: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
		if p.create_client(steam.getLobbyOwner(which), 0) != OK: _failed("Could not join")
		else: main.join_with(main.hud.who(), p)
	changed.emit()

func _wants(which: int, _friend: int) -> void: join_lobby(which)      # accepted in Steam's own window
func _invited(who: int, which: int, game: int) -> void:
	if game != 0 and game != APP: return
	invites[which] = steam.getFriendPersonaName(who)
	steam.requestLobbyData(which)
	if main.playing: main.hud.note(invites[which] + " invites you")
	changed.emit()

func begin() -> void: _describe.call_deferred()
func clear() -> void:
	host = null
	leave()

func leave() -> void:
	if steam == null: return
	if lobby != 0: steam.leaveLobby(lobby)
	lobby = 0
	steam.clearRichPresence()

# ------------------------------------------------------------ friends
## {"id", "name", "online", "lobby" (0: nothing to join), "island", "day"}: who can be joined first, then who is online
func friends() -> Array:
	var list := []
	if steam == null: return list
	for i: int in steam.getFriendCount(REAL_FRIENDS):
		var f: int = steam.getFriendByIndex(i, REAL_FRIENDS)
		var state: int = steam.getFriendPersonaState(f)
		if state == 0: continue
		var e := {"id": f, "name": steam.getFriendPersonaName(f), "online": true, "lobby": 0, "island": "", "day": ""}
		var game: Dictionary = steam.getFriendGamePlayed(f)
		var where: int = int(game.get("lobby", 0)) if game.get("lobby", 0) is int else 0
		if where != 0 and game.get("id", 0) == APP:
			if not asked_for.has(where):
				asked_for[where] = true
				steam.requestLobbyData(where)
			if steam.getLobbyData(where, "game") == GAME: e.merge({"lobby": where, "island": steam.getLobbyData(where, "name"), "day": steam.getLobbyData(where, "day")}, true)
		list.append(e)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.lobby > 0 and b.lobby == 0 if (a.lobby > 0) != (b.lobby > 0) else a.name.naturalnocasecmp_to(b.name) < 0)
	return list

## Only ever called by a click on that friend's name
func invite(friend: int) -> bool: return lobby != 0 and steam.inviteUserToLobby(lobby, friend)
func overlay() -> bool: return lobby != 0 and steam.isOverlayEnabled()
func invite_in_steam() -> void: if overlay(): steam.activateGameOverlayInviteDialog(lobby)

## Where a friend on the same network finds this computer
func addresses() -> PackedStringArray:
	var mine := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.split(".").size() == 4 and int(a.split(".")[1]) in range(16, 32)): mine.append(a)
	return mine
