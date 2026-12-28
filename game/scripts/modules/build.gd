class_name Build extends Module
## Buildings and workstations.

## How sheltered a place is: {"roof": 0..1, "walls": 0..1, "warm": degrees added}
func shelter(_p: Vector2) -> Dictionary: return {"roof": 0.0, "walls": 0.0, "warm": 0.0}
## Kinds of workstation within reach, such as ["campfire", "kiln"]
func stations(p: Vector2) -> Array:
	var s := []
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and f.position.distance_to(p) < 90.0: s.append("campfire")
	return s
