class_name Fx extends Module
## Things that are only seen: marks on the ground, sparks, dust, screen shake. Call these anywhere; use everywhere() from the host to show all.

## kind: "footprint", "blood", "scorch", "splash", "dust", "leaves", "spark", "smoke", "bubble"
func mark(_kind: String, _at: Vector2, _way := Vector2.RIGHT, _size := 1.0) -> void: pass
func burst(_kind: String, _at: Vector2, _way := Vector2.UP, _much := 1.0) -> void: pass
func shake(_much: float) -> void: pass

func everywhere(what: String, kind: String, at: Vector2, way := Vector2.RIGHT, much := 1.0) -> void:
	main.tell_all("fx", [what, kind, at, way, much])

func told(what: String, d: Variant) -> bool:
	if what != "fx": return false
	if d[0] == "mark": mark(d[1], d[2], d[3], d[4])
	elif d[0] == "burst": burst(d[1], d[2], d[3], d[4])
	elif main.me and main.me.position.distance_to(d[2]) < 900.0: shake(d[4])
	return true
