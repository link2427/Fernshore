extends "res://tests/bot.gd"
# parts: sounds

func sounds() -> void:
	await wait(0.1)
	main.me = main.add_actor(1, "player", Vector2.ZERO)
	main.me.body = Body.new()
	var sound: Sound = main.mod.sound
	# The dummy audio driver normally skips all sound setup. Exercise the real
	# asset loader and playback path with it, without requiring a sound card.
	if not sound.on:
		sound._setup_players()
		sound.on = true
	sound.clear()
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
	var foe: Actor = main.add_actor(-1, "duskrunner", at)
	sound.told("swing", foe.id)
	sound.told("sound", ["charge_" + foe.kind, at, 1.0, 1.0])
	check("a first encounter telegraphs without a second swing sound", sound.last.keys() == ["charge"])
	sound.told("hurt", [foe.id, at, 20, "cleave", Vector2.RIGHT, false])
	check("weapon impact and species reaction", sound.last.has("cleave") and sound.last.has("groan") and not sound.last.has("hit"))
	sound.told("hurt", [foe.id, at, 30, "impale", Vector2.RIGHT, true])
	check("finishing blow", sound.last.has("impale") and sound.last.has("die"))
	sound.told("hurt", [main.me.id, at, 15, "bite"])
	check("the player hears one impact", sound.last.has("bite") and not sound.last.has("hurt"))
	sound.told("hurt", [main.me.id, at, 2])
	check("injuries with no weapon still play", sound.last.has("hurt"))
	sound.play("bow", at + Vector2(690, 0))
	sound.play("bow", at)
	sound.play("bow", at)
	sound.play("parry", at + Vector2(5000, 0))
	check("distant events cannot steal nearby attacks", sound.last.has("bow") and sound.last.has("bow_far") and not sound.last.has("parry"))
	var used := sound.players.filter(func(p: AudioStreamPlayer2D) -> bool: return p.playing)
	check("nine separate streams, no duplicate contacts", used.size() == 9, used.size())
	check("sample playback only", used.all(func(p: AudioStreamPlayer2D) -> bool: return p.stream.resource_path.begins_with("res://art/foley/")))
	check("attenuated distance bus", used.any(func(p: AudioStreamPlayer2D) -> bool: return p.bus == "Far"))
	sound.clear()
	check("leaving play silences combat", sound.last.is_empty() and used.all(func(p: AudioStreamPlayer2D) -> bool: return not p.playing))
	for i in Sound.VOICES:
		sound.time += 0.1
		sound.play("thrust", at)
	sound.play("growl", at + Vector2(690, 0))
	check("a full pool preserves nearby cues", sound.players.all(func(p: AudioStreamPlayer2D) -> bool: return p.playing and p.position == at))
	sound.clear()
	main.drop_actor(foe.id)
	main.drop_actor(main.me.id)
	main.me = null
	# Verify a decoded impact actually reaches the mixer, including with the
	# imported compression mode used in the shipped game.
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 1.0
	var bus := AudioServer.get_bus_index("Sound")
	var index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, tap)
	sound.play("parry")
	await wait(0.25)
	var peak := 0.0
	for frame: Vector2 in tap.get_buffer(tap.get_frames_available()):
		peak = maxf(peak, absf(frame.x))
	AudioServer.remove_bus_effect(bus, index)
	check("WAV decodes on the effects bus", peak > 0.05, peak)
	sound.clear()
	await wait(0.15)
	print("[foley] failures: ", fails)
	get_tree().quit(fails)
