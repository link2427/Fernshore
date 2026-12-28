# Fernshore audio

Fernshore uses OpenAI Sound recordings for island ambience, wildlife, interface sounds, combat effects and four original instrumental pieces.

- `effects/` holds short mono 32 kHz PCM WAVs. Use `name.wav`, `name_2.wav`, and so on. Set the count in [SoundBank](../scripts/sound_bank.gd). The game avoids playing the same take twice in a row.
- `ambience/` holds 48 kHz Ogg Vorbis loops with overlapping, crossfaded ends. Fire is mono for positional playback. The other beds are stereo.
- `music/` holds stereo pieces that play once. [Sound](../scripts/modules/sound.gd) chooses the piece and mixes the weather, terrain, fire and wildlife.

## Combat

[The combat bank](../art/foley/README.md) contains 79 short mono 44.1 kHz WAVs in 29 groups. Six original OpenAI Sound recordings supplied the layers for weapon swings, impacts, blocks, archery, evasion, creature reactions, heartbeat and heavy footfalls. Each group rotates takes. The game adjusts the pitch and gain of each hit according to its strength.

[Foley](../scripts/foley.gd) loads the combat bank at startup. The older procedural renders of `hit`, `bite`, `swing`, `bow`, `hurt`, `heart` and `thump` in `effects/` are excluded from SoundBank. Combat cues play through the same spatial mixer as the island sounds. The heartbeat stays centred. A finishing blow plays one weapon impact and the animal's death cry.

## Six calls per animal

`cretaceous.calls` contains 7,452 mono 24 kHz MP3 clips. Each species has its own alarm,
separation, courtship, territory, feeding and offspring calls. These are speculative sounds
for the game. The source voices come from OpenAI Sound, including four new creature recordings.
The renderer combines an air-sac or birdlike voice with a throat layer, then shapes
resonance, dynamics and pitch by body length, family and taxon. Each purpose has a different
rhythm and pitch contour. Incidental calls use population-group recordings. Combat warnings
and reactions use the combat bank with species-specific pitch.

Use `Acoustics.cue(kind, region, meaning)` to make a cue such as `alarm_pbdb_138548@1`.
SoundBank reads a little-endian header length after the four bytes FSC1. Its JSON index
stores seven offsets per species relative to the first audio byte. The game reads only the
requested clip and caches up to 80. Four regional pitch contours apply at playback, including
in the player's notebook. Alarm pitch also identifies the class of threat.

The whistle, pipe, horn, chimes, sling, bola, quiver, nock and ricochet are edits of new
OpenAI Sound recordings. The bow draw, release and impact use the combat bank.

### Rebuilding the call library

After the Godot editor has imported the game, run these commands in PowerShell from the
repository root with Godot 4.8 on PATH. The renderer uses NumPy, SciPy and SoundFile with
MP3 writing support. The ten trimmed sources are under `tools/calls/samples`.

```powershell
godot --headless --path game --script "$PWD/tools/calls/roster.gd" -- "$PWD/game/.godot/call-roster.json"
python tools/calls/bake.py
python test.py call_audio look:voices look:mix animal_calls acoustics
```

## Spatial playback

Pass a world position to `Sound.play` for a local effect or `Sound.everywhere` for a shared event. Pass the actor ID as the fifth argument for a moving source. Leave the position unset for centred, dry interface sounds. Each client calculates propagation and direction from its own player's position. East stays on the right through camera movement and zoom.

[IslandAcoustics](../scripts/island_acoustics.gd) mixes two direct paths for headphone stereo and a separate reflection send. [SoundPaths](../scripts/sound_paths.gd) samples terrain, walls and obstacles to estimate obstruction and room size. Tune the early delays, decay and damping in `ROOMS`. The reflected sound can remain audible around a corner. A fire's direct sound and its reflections both follow the Ambience slider. [IslandAmbience](../scripts/island_ambience.gd) steers the wider stereo loops using nearby terrain and wind.

Keep each file's Godot `.import` settings with the audio. Only ambience should loop. From the repository root, run `python test.py foley look:voices look:mix call_audio` to check the imports and playback paths.
