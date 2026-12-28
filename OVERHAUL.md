# The overhaul: how six people build it at once

Identity: **your body is your character sheet, and the island remembers you.** When ideas compete, keep what serves that.

## How it fits together
- `game/scripts/module.gd` lists every hook. Each feature is a module in `game/scripts/modules/`, reached by `main.mod.<name>`. New modules: add to `Modules.LIST`.
- The host decides everything. Clients `main.ask(what, data)`; host checks all of `data`, then `main.tell` / `main.tell_all`. Prefix your message names with your module's name.
- `a.traits[key] = value` (host) is seen by everyone. For what others can see. Keep it small, change it rarely (round numbers).
- `stats()` / `stats_got()`: private facts for one player. `save_*` / `load_*`: saves. Old saves have no entry for you: work without it.
- `Objects` (`main.mod.objects`): anything placed in the world. `Items.add`, `Items.recipe`: items. `Items.THINGS[kind] = {"left","gives","back","say","solid","picture"}`: things that grow (placed by World). `Actor.FULL/PICTURE/STEPS`: species.
- Register items, objects and species in your module's `_ready()` (all modules exist before a game starts), never by editing another owner's file.
- Call other modules through the functions already stubbed in their files. Those signatures are fixed; they may gain optional arguments. Assume they do nothing yet.
- Caves lie on the same plane, far from the island: x between 200000 and 400000. So distance, saving and networking all just work. `island.climate/ground/walkable` answer there too.
- Everything must work for up to 8 players and when a friend joins late or returns.

## Who owns what (edit only your own files; small, additive hook lines elsewhere are allowed where marked *)
| | Modules and files |
|---|---|
| 1 Body | medical, nutrition, coop, `body.gd` |
| 2 Beasts | hunt, tracks, taming, `animals.gd`, new `species.gd`, `art/bake/beasts*.gd` + beast shaders |
| 3 World | sky, map, boats, `world.gd`, `island.gd`, `scenery.gd`, `thing.gd`, `ground.gdshader`, plants' and rocks' art |
| 4 Making | craft, build, food, farm, `items.gd`, item/building art |
| 5 Deep | caves, climb, story, rules, net (Steam), the start menu's content (`scripts/ui/menu.gd`) |
| 6 Look | fx, sound, `ui/ui.gd`, `hud.gd`, `actor.gd`, `figure.gdshader`, `art.gd`*, person art |

`main.gd`*, `modules.gd`*, `test.py`: shared, smallest possible change. Never reformat.

## Keys
E use, F brace/aim held (hunt), Ctrl crouch (hunt), Alt dodge (hunt), Q next tool, C craft, V build, I bag, H body and health, M map, J journal, T tame/command, X carry or help a friend, Z sleep/rest, R rotate while building, 1-3 eat, Esc menu.

## Interface rules (strict)
- Everything is made with `UI.*` (`scripts/ui/ui.gd`). No Label.new(), Button.new(), StyleBox, colour or font size outside `scripts/ui/`. Missing something? Compose it from UI parts; owner 6 may add parts.
- Windows are screens: `main.hud.add_screen(name, {title, key, build, refresh})` from your module's `begin()`. The HUD draws the frame.
- **No filler text.** No explanations, tips, key lists, flavour, slogans, or sentences that repeat what a picture, bar or label shows. Names, numbers with units, verbs on buttons. Prompts are two or three words ("Milk goat"). Notes (`main.tell(id,"note",...)`) only for what the player cannot see otherwise, under 6 words. Details go in tooltips. Story texts (journals, paintings) are content, and the only prose.
- Sentence case. Empty lists say what is missing in 2 to 4 words.

## Tests
`python test.py` runs everything, `python test.py medical` runs `game/tests/medical.gd`. Write one file per area: `extends "res://tests/bot.gd"`, a `# parts: a, b, host+join` line, one function per part, each ending with `get_tree().quit()`. Look at pictures too: run windowed with `--bot=<file>:<part>` and `await shot("name")` (saved in `%APPDATA%/Godot/app_userdata/Fernshore/`), then view the PNG.
Existing tests must keep passing; adapt one only when the game changed on purpose.

## Style
Same as the existing code: short, plain English names, typed GDScript, tabs, comments only for what is not obvious. Data in tables, not in ifs. No placeholder features: if it is in the game it works and is saved and synced.
