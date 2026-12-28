extends RefCounted
## Combat one-shots. Each file is a separate take or edit, including the low end
## and contact detail of the blow. Only the creature reaction plays separately.

# [number of takes, gain in dB relative to the effects bus]
const BANKS := {
	"swish": [3, -7.0], "thrust": [3, -7.0], "heavy_swing": [3, -5.0],
	"throw": [2, -4.0], "dodge": [3, -5.0], "bow_draw": [3, -9.0], "bow": [3, -2.0],
	"wood_hit": [3, -2.0], "stone_hit": [3, -3.0], "parry": [3, -1.5], "shield": [3, -1.5],
	"cut": [3, -1.5], "cleave": [3, 0.0], "club_hit": [3, 0.0], "impale": [3, -0.5],
	"bite": [3, -1.0], "hit": [3, -2.0], "hurt": [3, -1.0], "thump": [2, -3.0], "heart": [2, -6.0],
	"charge": [3, -4.0], "growl": [3, -8.0], "roar": [2, -4.0], "call": [2, -10.0],
	"screech": [2, -13.0], "snarl": [3, -9.0], "bark": [2, -9.0], "groan": [3, -9.0], "die": [2, -7.0],
}

var takes := {}
var previous := {}

func load_all() -> void:
	for bank: String in BANKS:
		var sounds: Array[AudioStreamWAV] = []
		for i: int in BANKS[bank][0]:
			var path := "res://art/foley/%s_%d.wav" % [bank, i + 1]
			var sound := load(path) as AudioStreamWAV
			if sound != null: sounds.append(sound)
		takes[bank] = sounds

func pick(bank: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var sounds: Array = takes.get(bank, [])
	if sounds.is_empty(): return null
	# Pick uniformly from all the other takes, even on the fastest combo.
	var skip: int = previous.get(bank, -1) if sounds.size() > 1 else -1
	var index := rng.randi_range(0, sounds.size() - 1 - int(skip >= 0))
	if skip >= 0 and index >= skip: index += 1
	previous[bank] = index
	return sounds[index]

# Named calls include the species. Older calls and the wildlife simulation
# already supply its pitch as an argument. Keep warnings short for giants too.
static func voice(event: String, kind: String, pitch: float) -> Array:
	if Species.ALL.has(kind): pitch *= Species.of(kind).voice
	var small := pitch >= 1.45
	var rate := clampf(sqrt(pitch), 0.66, 1.37)
	match event:
		"charge": return ["charge", maxf(rate, 0.82)]
		"call": return ["screech" if small else "call", rate]
		"growl": return ["snarl" if small else "growl", rate]
		"hurt":
			if small: return ["snarl", rate]
			return ["bark" if Species.of(kind).eats == "plants" else "groan", rate]
		"die": return ["screech" if small else "die", rate * 0.9]
		_: return ["roar", rate]
