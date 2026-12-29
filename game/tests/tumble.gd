extends "res://tests/beasts.gd"
# parts: tumble
## How a body falls: it drops, comes to rest and then stays still. No joint may swing back and forth.

func tumble() -> void:
	await open()
	for kind: String in ["bellower", "old_king", "mirehorn", "duskrunner"]:
		var a := put(kind, Vector2(60, 0))
		await wait(0.3)
		a.set_process(false)
		main.animals._die(a, null)
		var last := PackedVector3Array()
		var before := PackedVector3Array()
		var turns := 0
		var late := 0.0
		var rest := 0.0
		var fast := 0.0
		for i in 240:
			a._process(1.0 / 60.0)
			if a.limp == null: continue
			var now := PackedVector3Array()
			for o: Array in a.limp.points: now.append(o[1])
			if last.size() == now.size():
				var step := PackedVector3Array()
				for k in now.size():
					var d := now[k] - last[k]
					step.append(d)
					fast = maxf(fast, d.length() * 60.0)
					if d.length() > 0.0012: rest = i / 60.0
					if i > 100: late = maxf(late, d.length())
					if before.size() == now.size() and d.length() > 0.0015 and before[k].length() > 0.0015 and d.dot(before[k]) < 0.0: turns += 1
				before = step
			last = now
		print("[tumble] %s: swings %d, still after %.2f s, fastest %.1f m/s, joints %d" % [kind, turns, rest, fast, last.size()])
		check(kind + " does not wobble", turns <= last.size(), turns)
		check(kind + " comes to rest", rest < 2.0 and late < 0.002, [rest, late])
		var at: Transform3D = a.limp.trunk_was
		var least := INF
		for o: Array in a.limp.points: if o[6] >= 0: least = minf(least, (o[1] - at * a.limp.hips[o[9]]).dot(-at.basis.y.normalized()) / o[4])
		check(kind + " keeps its legs on the belly side", least > 0.2, least)
		empty()
		await wait(0.1)
	done()
