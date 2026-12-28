class_name Module extends Node
## One part of the game. Main runs every module in Modules.LIST and asks it at the moments below.
## Override only what you need. "Host" means it only runs on the host's computer, which decides everything.

var main: Node2D
var key := ""                  # the module's name in Modules.LIST; also its place in saves and stats

func begin() -> void: pass                                   # a game starts (everybody; island and me exist)
func clear() -> void: pass                                   # the game stops: forget everything
func step(_dt: float) -> void: pass                          # every frame, everybody
func host_step(_dt: float) -> void: pass                     # every frame, host
func host_tick() -> void: pass                               # twice a second, host

# saving (host). Only plain values: numbers, text, vectors, arrays, dictionaries
func save_world() -> Variant: return null
func load_world(_d: Variant) -> void: pass
func save_player(_a: Actor) -> Variant: return null
func load_player(_a: Actor, _d: Variant) -> void: pass

# network
func world_for(_a: Actor) -> Variant: return null            # host: what somebody who joins has to know
func world_got(_d: Variant) -> void: pass                    # the one who joined
func stats(_a: Actor) -> Variant: return null                # host: private facts for one player, twice a second and after actions
func stats_got(_d: Variant) -> void: pass                    # their own computer (also on the host for itself)
func asked(_a: Actor, _what: String, _data: Variant) -> bool: return false     # host: main.ask(what, data). NEVER trust data. True = handled
func told(_what: String, _data: Variant) -> bool: return false                 # everybody: main.tell / main.tell_all. True = handled

# players
func reach(_a: Actor) -> Dictionary: return {}               # what E does here: {"do": unique word, "say": "Milk the goat", "near": distance, ...}. Runs on both sides, so use only what both know
func use(_a: Actor, _r: Dictionary) -> bool: return false    # host: E was pressed and yours was nearest. True = handled
func press(_code: Key) -> bool: return false                 # this computer: a key went down
func mouse(_e: InputEventMouseButton, _aim: Vector2) -> bool: return false
func speed(_a: Actor) -> float: return 1.0                   # multiplies walking speed (runs on that player's own computer)
func stamina(_a: Actor) -> float: return 1.0                 # multiplies the most breath
func strength(_a: Actor) -> float: return 1.0                # multiplies damage and work (host)
func can_act(_a: Actor) -> bool: return true                 # false: no gathering, hitting, making, eating
func can_move(_a: Actor) -> bool: return true
func passable(_a: Actor, _p: Vector2) -> int: return 0       # 1 may stand there whatever the land says, -1 may not, 0 no opinion
func hurt_player(_a: Actor, n: float, _how: Dictionary) -> float: return n     # host: change the damage. how: {"by": Actor or null, "kind": "bite"|"claw"|"charge"|"fall"|"burn"|"cold"|"blood"|"hunger"|..., "part": ...}
func hurt_animal(_a: Actor, n: float, _by: Actor, _how: Dictionary) -> float: return n
func died(_a: Actor) -> void: pass                           # host; players and animals
func revived(_a: Actor) -> void: pass                        # host
func gathered(_a: Actor, _thing: Dictionary) -> void: pass   # host, after main has given the usual item
func made(_a: Actor, _what: String) -> void: pass            # host
func ate(_a: Actor, _what: String) -> void: pass             # host
