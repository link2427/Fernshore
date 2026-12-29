class_name Body extends RefCounted
## What food does to a player. The host works it out; it is saved with the island.
## Food goes to the stomach, is digested into energy and protein, and what is left over or
## missing slowly changes the body. All rates are per second; a full day is 480 of them,
## and main makes them last as long as the day on the island (PACE).

const DAY := 480.0
const PACE := DAY / 900.0         # 900 = main.DAY
const REST := 900.0 / DAY         # calories burned doing nothing
const FAT_CAL := 900.0            # calories in a kilo of fat (far less than in real life, so you see it change)
const ENERGY_MAX := 1500.0
const STORE_ABOVE := 1100.0       # more than this and the rest turns into fat
const HUNGRY := 300.0             # less than this and the body starts using its fat
const PROTEIN_MAX := 100.0
const LEAN := 3.0                 # fat the body will not give up
const KEEP := ["energy", "protein", "water", "fat", "muscle", "work", "full", "gut_cal", "gut_protein"]

var energy := 900.0
var protein := 60.0
var water := 100.0
var fat := 9.0                    # kilos
var muscle := 28.0
var work := 0.0                   # exercise the muscles have not grown from yet, 0 to 100
var full := 0.0                   # how full the stomach is, 0 to 100
var gut_cal := 0.0
var gut_protein := 0.0
var hunger := 1.0                 # how fast it all goes, from the rules; set by the nutrition module
var uses := 1.0                   # how much of the food the body can use, 0 to 1; the same
var pending_effort := 0.0         # consumed by the host's limb conditioning step
var resting := false
var efficiency := 1.0             # adapted workers spend less on repeated exertion

func weight() -> float: return 34.0 + fat + muscle
func strength() -> float: return clampf(1.0 + (muscle - 28.0) * 0.03, 0.6, 1.5)
func speed() -> float: return clampf(1.0 + (muscle - 28.0) * 0.006 - maxf(0.0, fat - 14.0) * 0.012, 0.75, 1.1)
func stamina() -> float: return clampf(100.0 + (muscle - 28.0) * 3.0 - maxf(0.0, fat - 12.0) * 3.0, 40.0, 150.0) * (0.6 if energy < HUNGRY else 1.0)
func starving() -> bool: return energy <= 0.0

func can_eat(size: float) -> bool: return full + size <= 104.0

func eat(calories: float, prot: float, drink: float, size: float) -> void:
	gut_cal += calories
	gut_protein += prot
	water = minf(100.0, water + drink)
	full = minf(100.0, full + size)

## One swing, chop or pull
func effort(n: float) -> void:
	pending_effort += n
	energy = maxf(0.0, energy - 3.0 * n * hunger * efficiency)
	work = minf(100.0, work + 0.7 * n)

func step(dt: float, moving: bool, running: bool) -> void:
	# digesting
	if full > 0.0:
		var part := minf(1.0, 0.33 * dt / full)
		energy += gut_cal * part * uses
		protein = minf(PROTEIN_MAX, protein + gut_protein * part)
		gut_cal -= gut_cal * part
		gut_protein -= gut_protein * part
		full = maxf(0.0, full - 0.33 * dt)
	# burning: a heavier body needs more
	var burn := REST * weight() / 71.0 * (0.55 if resting else 1.0 if moving else 0.78)
	burn += (2.4 if running else 0.7 if moving else 0.0) * efficiency
	burn *= hunger
	if energy < HUNGRY and fat > LEAN:      # fat covers most of what is missing, not all
		var from_fat := burn * 0.85 * dt
		fat = maxf(LEAN, fat - from_fat / FAT_CAL)
		energy += from_fat
	energy = maxf(0.0, energy - burn * dt)
	if energy > STORE_ABOVE:
		var spare := minf(energy - STORE_ABOVE, 4.0 * dt)
		energy -= spare
		fat = minf(45.0, fat + spare / FAT_CAL)
	energy = minf(energy, ENERGY_MAX)
	water = maxf(0.0, water - dt * hunger * (0.08 if resting else 0.32 if running else 0.16 if moving else 0.12))
	# muscles
	protein = maxf(0.0, protein - 45.0 / DAY * hunger * dt)
	if running: work = minf(100.0, work + 0.10 * dt)
	if growing():
		work = maxf(0.0, work - 0.12 * dt)
		protein = maxf(0.0, protein - 0.06 * dt * hunger)
		muscle += 0.0065 * clampf((48.0 - muscle) / 20.0, 0.0, 1.0) * dt
	elif work > 0.0:      # sore, and nothing to mend it with: it slowly breaks down
		work = maxf(0.0, work - 0.03 * dt)
		muscle -= ((1.5 if fat > LEAN else 4.0) if energy <= 0.0 else 1.5 if protein <= 0.0 else 0.7) / DAY * dt
	elif energy <= 0.0: muscle -= (1.5 if fat > LEAN else 4.0) / DAY * dt
	elif protein <= 0.0: muscle -= 1.5 / DAY * dt
	elif work <= 0.0 and muscle > 25.0: muscle -= 0.4 / DAY * dt
	muscle = clampf(muscle, 16.0, 48.0)

func growing() -> bool:
	return work > 0.0 and protein > 15.0 and energy > HUNGRY and water > 20.0

## The build others see, with advantages of its own (Nutrition.TYPES)
func type() -> String:
	if fat <= LEAN + 1.0 and muscle < 22.0: return "starved"
	if fat > 17.0: return "heavy"
	if muscle > 34.0: return "strong"
	return "lean" if muscle < 23.5 else "fit"

## What is happening to the body, in words
func news() -> PackedStringArray:
	var n := PackedStringArray()
	if energy <= 0.0: n.append("Starving: losing health and muscle")
	elif energy < HUNGRY: n.append("Low on energy: burning fat" if fat > LEAN else "Low on energy, and no fat left")
	elif energy > STORE_ABOVE: n.append("More food than you use: gaining fat")
	if growing(): n.append("Gaining muscle")
	elif protein <= 0.0: n.append("No protein: losing muscle, healing slowly")
	elif work > 0.0 and protein <= 15.0: n.append("Sore and short of protein: losing muscle")
	elif work > 0.0 and energy <= HUNGRY: n.append("Sore and short of energy: losing muscle")
	elif work <= 0.0: n.append("Work or run to gain muscle")
	if water < 20.0: n.append("Very thirsty")
	return n

func pack() -> Array:
	return KEEP.map(func(k: String) -> float: return snappedf(get(k), 0.001))

func unpack(a: Array) -> void:
	for i in mini(a.size(), KEEP.size()): set(KEEP[i], float(a[i]))
