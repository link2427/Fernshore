# Fernshore audio

The island recordings, wildlife calls, interface sounds, foley and four original instrumental pieces came from OpenAI Sound. The hit, bite, swing, bow, hurt, heartbeat and heavy footfall effects are remastered renders of Fernshore's original procedural sounds.

- `effects/` holds short mono 32 kHz PCM WAVs. Use `name.wav`, `name_2.wav`, and so on. Set the count in [SoundBank](../scripts/sound_bank.gd). The game avoids playing the same take twice in a row.
- `ambience/` holds 48 kHz Ogg Vorbis loops with overlapping, crossfaded ends. Fire is mono for positional playback. The other beds are stereo.
- `music/` holds stereo pieces that play once. [Sound](../scripts/modules/sound.gd) chooses the piece and mixes the weather, terrain, fire and wildlife.

Each catalogue animal uses the voice profile of its population group from `Species.base()`. The pitch follows the species' adult length. Pass the complete animal ID in cues such as `call_pbdb_138548` to preserve that tuning.

## Spatial playback

Pass a world position to `Sound.play` for a local effect or `Sound.everywhere` for a shared event. Pass the actor ID as the fifth argument for a moving source. Leave the position unset for centred, dry interface sounds. Each client calculates propagation and direction from its own player's position. East stays on the right through camera movement and zoom.

[IslandAcoustics](../scripts/island_acoustics.gd) mixes two direct paths for headphone stereo and a separate reflection send. [SoundPaths](../scripts/sound_paths.gd) samples terrain, walls and obstacles to estimate obstruction and room size. Tune the early delays, decay and damping in `ROOMS`. The reflected sound can remain audible around a corner. A fire's direct sound and its reflections both follow the Ambience slider. [IslandAmbience](../scripts/island_ambience.gd) steers the wider stereo loops using nearby terrain and wind.

Keep each file's Godot `.import` settings with the audio. Only ambience should loop. From the repository root, run `python test.py look:voices look:mix` to check the imports and playback paths.
