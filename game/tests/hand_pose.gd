extends "res://tests/bot.gd"
# parts: grips

const HandPose := preload("res://scripts/hand_pose.gd")

func _pose(a: Actor, action: String, distance: float, t := HandPose.CONTACT) -> Dictionary:
	var p := Pose.full(Pose.person(0, 0, 0))
	var target := a.position + Actor.seen(Vector3(cos(a.heading), 0, sin(a.heading)) * distance)
	HandPose.apply(a, p, action, target, t)
	return p

func grips() -> void:
	await get_tree().process_frame
	var a := Actor.new()
	a.position = Vector2(213, 405)
	# Check that the visible edge reaches the surface, not just the wrist.
	for c in [["chop", "axe", 1.1, Vector3(0, 0.36, 0.165), Vector3(0, 0.955, 0.91)],
			["mine", "pickaxe", 1.1, Vector3(0, 0.37, 0.29), Vector3(0, 0.45, 0.75)],
			["dig", "spade", 0.95, Vector3(0, 0.83, 0.02), Vector3(0, 0.06, 0.95)]]:
		a.hold = c[1]
		var p := _pose(a, c[0], c[2])
		var edge: Vector3 = p.j[6] + p.grip * c[3]
		check(c[0] + " hits with the edge", edge.distance_to(c[4]) < 0.02, edge)
		var grip: Vector3 = p.j[6] - p.j[4]
		check(c[0] + " uses two hands", grip.length() > 0.1 and grip.cross(p.tool).length() < 0.005)
		var before := _pose(a, c[0], c[2], 0.32)
		var recoil := _pose(a, c[0], c[2], 0.59)
		check(c[0] + " winds up and rebounds", before.j[6].y > p.j[6].y + 0.4 and recoil.tool.y > p.tool.y)
	a.hold = ""
	var err := 0.0
	for angle in 8:
		a.heading = TAU * angle / 8.0
		for height: float in [0.92, 1.0, 1.08]:
			a.stature = height
			var got := _pose(a, "pickup", 0.55)
			var palm: Vector3 = got.j[6] * Vector3(1, height, 1)
			err = maxf(err, palm.distance_to(Vector3(0, 0.085, 0.55)))
	check("all heights reach the ground in every direction", err < 0.01, err)
	var low := _pose(a, "pickup", 0.55)
	var lift := _pose(a, "pickup", 0.55, 0.88)
	check("rise with item in hand", lift.j[6].y - low.j[6].y > 0.7 and lift.j[0].y - low.j[0].y > 0.3)
	var sip := _pose(a, "drink", 0.55, 0.83)
	var lips: Vector3 = sip.j[2] + Basis(sip.head as Quaternion) * Vector3(0, -0.04, 0.12)
	check("both palms come to the lips", sip.j[4].distance_to(lips) < 0.08 and sip.j[6].distance_to(lips) < 0.08)
	var bite := _pose(a, "eat", 0.0)
	lips = bite.j[2] + Basis(bite.head as Quaternion) * Vector3(0, -0.04, 0.12)
	check("food reaches mouth on contact", bite.j[6].distance_to(lips) < 0.04)
	a.hold = "spear"
	var thrust := _pose(a, "strike", 1.1)
	a.hand_action = {"verb": "food_spear"}
	var fish := _pose(a, "strike", 1.1)
	var tip: Vector3 = fish.j[6] + fish.tool * 1.10
	check("spear enters the water instead of thrusting ahead", tip.distance_to(Vector3(0, 0, 1.1)) < 0.03 and thrust.tool.y > -0.1, tip)
	a.hold = "fishing_rod"
	a.hand_action = {"verb": "food_line", "reeling": false}
	var cast := _pose(a, "cast", 1.1)
	a.hand_action.reeling = true
	var reel := _pose(a, "cast", 1.1)
	check("the rod lifts when pulling the line in", reel.tool.y > cast.tool.y + 0.45)
	a.free()
	get_tree().quit()
