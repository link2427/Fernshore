extends "res://tests/bot.gd"
# parts: sounds

func sounds() -> void:
	await wait(0.1)
	var sound: Sound = main.mod.sound
	sound._start_audio()
	main.host_game("Foley", 4242)
	main.set_process(false)
	sound._reset_space()
	var total := 0
	var failures := []
	for bank: String in Sound.Foley.BANKS:
		var list: Array = sound.foley.takes[bank]
		if list.size() != Sound.Foley.BANKS[bank][0]: failures.append(bank)
		total += list.size()
		for clip: AudioStreamWAV in list:
			if clip.get_length() < 0.06 or clip.get_length() > 2.0 or clip.mix_rate != 44100 or clip.stereo:
				failures.append(clip.resource_path)
		var previous: AudioStream
		for i in 20:
			var clip := sound.foley.pick(bank, sound.rng)
			if clip == previous: failures.append(bank + " repeated")
			previous = clip
	check("all banks load distinct, short mono WAVs and rotate takes", failures.is_empty(), [total, failures])

	var at: Vector2 = main.me.position
	var foe: Actor = main.animals.make("duskrunner", at)
	sound.told("swing", foe.id)
	sound.told("sound", ["charge_" + foe.kind, at, 1.0, 1.0, foe.id])
	check("a first encounter telegraphs without a second swing sound", sound.last.size() == 1 and sound.players[0].actor == foe.id)
	sound.told("hurt", [foe.id, at, 20, "cleave", Vector2.RIGHT, false])
	check("weapon impact and species reaction", sound.players[1].left.stream in sound.foley.takes.cleave and sound.players[2].left.stream in sound.foley.takes.groan)
	sound.told("hurt", [foe.id, at, 30, "impale", Vector2.RIGHT, true])
	sound.told("sound", ["die_" + foe.kind, at, 1.0, 1.0, foe.id])
	check("finishing blow", sound.players[3].left.stream in sound.foley.takes.impale and sound.players[4].left.stream in sound.foley.takes.die)
	sound.told("hurt", [main.me.id, at, 15, "bite"])
	check("the player hears one impact", sound.last.has("bite_self") and not sound.last.has("hurt_self"))
	sound.told("hurt", [main.me.id, at, 2])
	check("injuries with no weapon still play", sound.last.has("hurt_self"))
	sound.play("bow", at + Vector2(690, 0))
	sound.play("bow", at + Vector2(15, 0))
	sound.play("bow", at + Vector2(15, 0))
	sound.play("parry", at + Vector2(5000, 0))
	check("distant events cannot steal nearby attacks", sound.last.has("bow_east") and sound.last.has("bow_east_far") and sound.arrivals.size() == 1)
	sound.step(0.10)
	var used := sound.players.filter(func(p: IslandAcoustics.Voice) -> bool: return p.left.playing)
	check("nine separate streams, no duplicate contacts", used.size() == 9, used.size())
	check("sample playback only", used.all(func(p: IslandAcoustics.Voice) -> bool: return p.left.stream.resource_path.begins_with("res://art/foley/")))
	var far := sound.players[8]
	check("distant attack travels, pans and reflects", far.pan > 0.4 and far.bounce.playing and far.left.volume_linear < sound.players[7].left.volume_linear)
	sound._reset_space()
	check("leaving play silences combat", sound.last.is_empty() and used.all(func(p: IslandAcoustics.Voice) -> bool: return not p.left.playing and not p.bounce.playing))
	sound.play("step_wood", at)
	sound.play("alarm_fernback@2", at)
	sound.play("call_palecrest", at)
	sound.play("die_skyrake", at)
	check("board footsteps and regional calls keep their own recordings", sound.players[0].left.stream in sound.bank.shots.step_wood and sound.players[1].left.stream is AudioStreamMP3 and sound.players[1].region == 2)
	check("wildlife and combat can both own a screech", sound.players[2].left.stream in sound.bank.shots.screech and sound.players[3].left.stream in sound.foley.takes.screech)
	var routes := {"swing": "swish", "hit": "hit", "bite": "bite", "bow": "bow", "hurt": "hurt", "thump": "thump",
		"shoot": "bow", "arrow": "bow", "pain": "hurt", "cough": "hurt"}
	for cue: String in routes:
		sound._reset_space()
		sound.told("sound", [cue, at, 1.0, 1.0, 0])
		var left := sound.players[0].left
		check(cue + " uses the combat bank exclusively", not sound.bank.shots.has(cue) and left.playing and left.stream in sound.foley.takes[routes[cue]])
	sound.play("heart")
	check("heartbeat uses a centred combat sample", not sound.bank.shots.has("heart") and sound.flat.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.stream in sound.foley.takes.heart))
	for p in sound.flat: p.stop()
	sound._reset_space()
	for i in Sound.VOICES:
		sound.last.clear()
		sound.play("thrust", at)
	sound.play("roar_old_king", at + Vector2(690, 0), 1.0, 1.3)
	sound.step(0.10)
	check("a full pool preserves nearby cues", sound.players.all(func(p: IslandAcoustics.Voice) -> bool: return p.left.playing and p.at == at))
	sound._reset_space()
	# Verify a decoded impact actually reaches the mixer, including with the
	# imported compression mode used in the shipped game.
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 1.0
	var bus := AudioServer.get_bus_index("Sound")
	var index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, tap)
	sound.play("parry", at)
	await wait(0.25)
	var peak := 0.0
	for frame: Vector2 in tap.get_buffer(tap.get_frames_available()):
		peak = maxf(peak, absf(frame.x))
	AudioServer.remove_bus_effect(bus, index)
	check("WAV decodes on the effects bus", peak > 0.05, peak)
	print("[foley] failures: ", fails)
	main.request_quit()
