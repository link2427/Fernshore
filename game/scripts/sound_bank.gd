class_name SoundBank extends RefCounted
## Short mono sounds are ready for spatial playback, longer beds and score stay compressed.
## The first take is name.wav, then name_2.wav etc. All names refer to imported resources.

const SHOTS := {
	"hover": 1, "click": 1, "open": 1, "close": 1, "craft": 1,
	"step_grass": 4, "step_sand": 4, "step_snow": 4, "step_water": 4, "step_leaves": 4, "step_stone": 4,
	"step_wood": 4,
	"chop": 3, "hammer": 3, "stone": 3, "leaves": 3, "dig": 2, "eat": 2, "drink": 2, "splash": 2,
	"door": 1, "ignite": 1, "sizzle": 1, "crack": 1, "fall": 1,
	"hit": 3, "bite": 1, "swing": 2, "bow": 1, "heart": 1, "thump": 1, "hurt": 3,
	"thunder": 2, "rumble": 1, "collapse": 1, "drip": 2,
	"bird0": 1, "bird1": 1, "bird2": 1, "bird3": 1, "gull": 2, "owl": 2, "frog": 2,
	"coo": 2, "snort": 2, "trumpet": 1, "bellow": 2, "chirp": 2, "screech": 2, "rasp": 2,
	"gurgle": 2, "snarl": 2, "yowl": 1, "king": 1, "squawk": 2, "grunt": 2, "hiss": 2, "bark": 2,
}
const LOOPS := ["fire", "wind", "rain", "river", "waves", "crickets", "insects", "cave", "leaves_loop"]
const MUSIC := ["day", "grove", "night", "danger"]
const ALIASES := {
	"step": "step_grass", "fire": "ignite", "roar": "roar_old_king", "call": "call_fernback", "growl": "growl_duskrunner",
	"tree": "fall", "metal": "hammer", "clang": "hammer", "pick": "stone", "build": "hammer", "water": "splash",
	"swim": "splash", "shoot": "bow", "arrow": "bow", "break": "crack", "chew": "eat", "pain": "hurt", "cough": "hurt",
	"shovel": "dig", "till": "dig", "sew": "leaves", "cloth": "leaves",
}

## Voice, warning, short cry and pitch. The same warning at a lower pitch is the final call.
const SPECIES := {
	"fernback": ["coo", "snort", "grunt", 1.12],
	"duskrunner": ["rasp", "snarl", "hiss", 1.14],
	"thornwall": ["snort", "gurgle", "grunt", 0.79],
	"longshade": ["trumpet", "bellow", "grunt", 0.83],
	"tidejaw": ["gurgle", "snarl", "bark", 0.81],
	"palecrest": ["screech", "rasp", "squawk", 0.84],
	"gloomfang": ["yowl", "gurgle", "hiss", 1.19],
	"skyrake": ["squawk", "screech", "hiss", 1.08],
	"nestrobber": ["chirp", "hiss", "squawk", 1.25],
	"mirehorn": ["bellow", "snort", "grunt", 0.71],
	"bellower": ["bellow", "coo", "grunt", 1.06],
	"rotback": ["snarl", "rasp", "bark", 0.89],
	"ashstrider": ["chirp", "squawk", "hiss", 0.72],
	"old_king": ["king", "yowl", "bark", 0.87],
}
const VOCALS := {"call": 0, "roar": 0, "growl": 1, "die": 1, "hurt": 2}
var shots := {}
var loops := {}
var music := {}
var previous := {}

func load_all() -> void:
	if not shots.is_empty(): return
	for n: String in SHOTS:
		var takes: Array[AudioStreamWAV] = []
		for i in SHOTS[n]:
			var suffix := "" if i == 0 else "_%d" % (i + 1)
			takes.append(load("res://audio/effects/%s%s.wav" % [n, suffix]))
		shots[n] = takes
	for n: String in LOOPS: loops[n] = load("res://audio/ambience/%s.ogg" % n)
	for n: String in MUSIC: music[n] = load("res://audio/music/%s.ogg" % n)

func resolve(cue: String) -> String:
	cue = ALIASES.get(cue, cue)
	if SHOTS.has(cue): return cue
	var action := cue.get_slice("_", 0)
	var species := cue.trim_prefix(action + "_")
	if not VOCALS.has(action) or not Species.ALL.has(species): return ""
	var base := Species.base(species)
	if not SPECIES.has(base): return ""
	return SPECIES[base][VOCALS[action]]

func pitch_for(cue: String) -> float:
	var action := cue.get_slice("_", 0)
	var species := cue.trim_prefix(action + "_")
	if not VOCALS.has(action) or not Species.ALL.has(species): return 1.0
	var base := Species.base(species)
	if not SPECIES.has(base): return 1.0
	# The catalogue scales voice by adult length. Keep each recording's tuning at template size.
	var scale: float = Species.of(species).voice / Species.TEMPLATES[base].voice
	return SPECIES[base][3] * scale * (0.72 if action == "die" else 1.0)

## Uniform choice among the other takes, even when several animals share a sound.
func take(n: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var choices: Array = shots[n]
	if choices.size() == 1: return choices[0]
	var skip: int = previous.get(n, -1)
	var i := rng.randi_range(0, choices.size() - (1 if skip < 0 else 2))
	if skip >= 0 and i >= skip: i += 1
	previous[n] = i
	return choices[i]
