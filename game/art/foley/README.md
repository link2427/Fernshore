# Combat foley

The 79 one-shots here are edits of six original OpenAI Sound effects recordings made for Fernshore.

| Recording | Sounds used |
| --- | --- |
| Impacts | Leather, wet cuts, wood, deep body blows |
| Motion | Weapon passes, thrown spears, cloth and dirt |
| Archery | Bow tension, release and arrow contact |
| Guard | Steel clashes, stone chips and shield knocks |
| Beasts | Snarls, bellows and warning calls |
| Wildlife | Short barks, chirps and rasping growls |

Each WAV contains its own layers. For example, a parry pairs a bright ring with a short knock. The heartbeat pairs two low-pass filtered body blows. Editing included trimming to the attack, fading edges, adjusting playback speed and gain, and aligning layers. The game loads the finished mono 44.1 kHz PCM files through Godot's WAV importer.

Keep each bank's filenames numbered consecutively from 1. Update the take count and gain in `scripts/foley.gd` when adding a variation. Run `--bot=foley:sounds` to check the imported resources, variation selection and playback.
