class_name Survivor extends RefCounted
## The indices in saves and on the wire are permanent. New choices go on the end.

const CLOTH := [
	Color("8a6547"), Color("6f7470"), Color("6b6a48"), Color("8b4c35"), Color("a48c5b"), Color("6d5350"),
	Color("4a4540"), Color("bfae8c"), Color("56604f"), Color("3f4347"), Color("a8693f"), Color("5f3f33"),
]
const OPTIONS := {
	"frame": ["Balanced", "Slender", "Broad", "Curved", "Stocky"],
	"height": ["Short", "Medium", "Tall"],
	"skin": [Color("bb805f"), Color("f1c4a3"), Color("dca282"), Color("996049"), Color("794633"), Color("53342c"),
		Color("e6b797"), Color("cc9265"), Color("b77f4d"), Color("995838"), Color("633c29"), Color("3d261f")],
	"face": ["Oval", "Angular", "Round", "Heart", "Square", "Long"],
	"eyes": [Color("654035"), Color("37302b"), Color("9c702f"), Color("577556"), Color("576f86"), Color("7c9b95")],
	"brow": ["Natural", "Straight", "Fine", "Arched", "Thick"],
	"nose": ["Straight", "Narrow", "Wide", "Aquiline", "Upturned"],
	"lips": ["Natural", "Thin", "Full", "Wide"],
	"detail": ["Clear", "Freckles", "Sun spots", "Brow scar", "Cheek scar", "Weathered"],
	"hair": ["Short", "Tied back", "Long", "Knot", "Curls", "Braids", "Shaved", "Cropped", "Sweep", "Locks", "High coils", "Bob"],
	"tone": [Color("4c2d1d"), Color("231c19"), Color("7f4625"), Color("d2a969"), Color("a4482d"), Color("ccc3b8"),
		Color("8b8278"), Color("b57946"), Color("612e22"), Color("e5d2ab"), Color("332828"), Color("181921")],
	"whiskers": ["None", "Natural", "Moustache", "Goatee", "Trimmed", "Full"],
	"outfit": ["Tunic", "Wrap", "Jerkin", "Long coat"],
	"cloth": CLOTH, "trousers": CLOTH, "trim": CLOTH,
	"pendant": ["None", "Fang", "Sea glass", "Sun disc", "Beads"],
	"earrings": ["None", "Studs", "Hoops", "Drops"],
	"paint": ["None", "Eye band", "Clay lines", "Sun", "Half mask", "Chin bars"],
	"dye": [Color("9f372a"), Color("decba1"), Color("252429"), Color("246e79"), Color("e2a043"), Color("56653d")],
}

static func clean(raw: Variant) -> Dictionary:
	var result := {}
	if not raw is Dictionary: return result
	for key: String in OPTIONS:
		var index: Variant = raw.get(key)
		if index is int: result[key] = index if index >= 0 and index < OPTIONS[key].size() else 0
	if raw.get("beard") is bool and not result.has("whiskers"): result.whiskers = 1 if raw.beard else 0
	return result

static func complete(raw: Variant) -> Dictionary:
	var result := clean(raw)
	result.merge({"height": 1, "trousers": 6, "trim": 4})
	for key: String in OPTIONS:
		if not result.has(key): result[key] = 0
	return result

## Relax the tool hand in the editor. Feet stay planted as the character shifts their weight.
static func stand(p: Dictionary, time: float) -> void:
	var sway := 0.008 * sin(time * 0.85)
	p.j[0].x = -0.013 + sway
	p.j[1].x = -0.004 + sway
	p.j[2].x = p.j[1].x
	p.head = Quaternion(Vector3.UP, 0.032 * sin(time * 0.71)) * Quaternion(Vector3.RIGHT, -0.042 + 0.014 * sin(time))
	for s in 2:
		var side := -1.0 if s == 0 else 1.0
		var arm := 3 + 2 * s
		var leg := 7 + 2 * s
		p.j[arm + 1] = Vector3(side * 0.277 + sway, 0.853 + s * 0.014, 0.071 + s * 0.044)
		p.j[arm] = Pose.two(p.j[1] + Vector3(0.19 * side, 0.05, 0), p.j[arm + 1], 0.27, 0.25, Vector3(0.25 * side, -0.2, -1))
		p.j[leg + 1].x = 0.125 * side
		p.j[leg] = Pose.two(p.j[0] + Vector3(0.09 * side, -0.02, 0), p.j[leg + 1], 0.42, 0.42, Vector3(0.08 * side, 0, 1))
