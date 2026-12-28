extends "res://tests/bot.gd"
# parts: library, playback

func library() -> void:
	var bank: SoundBank = main.mod.sound.bank
	bank.load_all()
	var missing := []
	var count := 0
	for kind: String in Species.ids:
		for meaning: String in AnimalCalls.MEANINGS:
			var cue := Acoustics.cue(kind, 3, meaning)
			var n := bank.resolve(cue)
			var clip := bank.phrase(n)
			if not clip or clip.get_length() < 0.16 or clip.loop:
				missing.append(cue)
			else: count += 1
	check("all six calls per animal", missing.is_empty() and count == Species.ids.size() * 6, missing.slice(0, 6))
	check("bounded voice cache", bank.recent.size() == SoundBank.CACHE)
	check("malformed species stay silent", bank.resolve("separation_missing@2").is_empty())
	var contours := {}
	for i in 4: contours[SoundBank.accent(i, 0.25)] = true
	check("dialects differ", contours.size() == 4)
	get_tree().quit()

func playback() -> void:
	var s: Sound = main.mod.sound
	s._start_audio()
	main.host_game("Listener", 4242)
	main.set_process(false)
	var here: Vector2 = main.me.position
	var cue := Acoustics.cue("pbdb_138548", 1, "alarm")
	s.play(cue, here + Vector2(640.0, 0.0))
	s.step(0.18)
	var v := s.players[0]
	check("alarm on right", v.right.playing and v.pan > 0.5 and v.region == 1)
	check("compressed animal voice", v.left.stream is AudioStreamMP3)
	s.play("hunting_horn", here - Vector2(2800.0, 0.0))
	s.step(0.55)
	check("distant signal", s.players[1].left.playing and s.players[1].pan < -0.5)
	s.play(cue)
	s.step(0.01)
	check("private study", not s.practice.is_empty())
	for n: String in ["sling_cast", "bola_cast", "ricochet", "nock", "quiver", "bone_chime", "bone_whistle", "reed_pipe"]:
		check(n, s.bank.take(s.bank.resolve(n), s.rng).get_length() > 0.1)
	main.stop()
	check("study stops on exit", s.practice.is_empty())
	get_tree().quit()
