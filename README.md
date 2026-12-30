# Fernshore

A solo and co-op survival game in the Cretaceous made with Godot 4.8. How to play is in [README.txt](README.txt).

![An adult and a young Triceratops on the shore with a survivor](pictures/cretaceous.png)

## Your first world

Hold click on plants, trees and rocks to gather sticks, stone and fibre. Open **C** to craft an axe and a campfire.
Press **U** by the fire to choose ingredients or fuel. Use **V** for the 88 building choices,
including six complete plans. **F1** shows the current controls. Change keys under Settings.

Your host saves the world. Back up the entire islands folder if you move to a new PC,
including the local co-op profile in `survivor.cfg`. Returning guests in pre-0.7 worlds
can claim their original character once. Each guest needs their own local profile.

## Characters and dinosaurs

Open the [character editor](pictures/appearance.png) on the menu or press **L** while playing. You can keep three looks on this PC.
Press **K** to browse 1,242 Cretaceous species in the [field guide](pictures/field-guide.png), including early birds. Point at an animal first to open
its entry. Rotate the model, try a movement and choose **Compare** to see your character beside it.

Each new world is 77 km across, with continents, mountain chains, island arcs and open ocean, and no
edge: sail far enough and you come back from the other side. Older worlds still open as they were.

Different regions support different populations. New arrivals can change every three game days.
The world combines species from many places and times. The [catalogue and reconstruction notes](tools/cretaceous/README.md)
include fossil photographs, sources for body lengths and the limits of the behavioral reconstructions.

## Rivers and calls

Press **Y** to open Riverworks. A digging stick or spade cuts connected two-metre squares.
Build a gate across a channel and click it to change the flow.
Follow the water downstream to see which fields it feeds and where the fish can pass.
A waterwheel within six metres of a workbench powers grain milling. It can also drive a forge or loom.

Press **N** for calls, recent observations and signals. The **K** field guide opens a species' page.
Learn a regional call, make a bone whistle or reed pipe and try a distress call near a herd.
Use a horn to signal a friend and link chimes around camp. See [the controls](README.txt) and
[how the calls are made](game/audio/README.md).

Water is simulated in detail around construction, including up to eight squares along natural
waterways from each section. A saved world can have up to 256 sections and 5,200 surveyed
squares. Unworked stretches follow the original world generator. Removing the last work restores
the natural terrain. Both players should run the same build.

## Playing

Download **[Fernshore.exe](https://github.com/link2427/Fernshore/releases/latest/download/Fernshore.exe)**, open it and
click Install. It is the launcher: each time you open it, it fetches the newest version, and itself, when there is one.

The first time, Windows may say it "protected your PC", because the file is not signed. Click More info, then Run anyway.

The game is kept in `%LOCALAPPDATA%\Fernshore`. Saved worlds are elsewhere, so updating never touches them.

## Releasing a new version

1. Commit your changes.
2. Say what is new in [CHANGELOG.md](CHANGELOG.md), under the new number, such as `## 0.5`.
3. Run `.\release.ps1 0.5`.

That sets the version, tags it and pushes. GitHub builds the game and the launcher and publishes them in a few minutes,
and every player gets the new version the next time they open the launcher.
How the launcher works is in [launcher/README.md](launcher/README.md).

## Running it from this repository

The engine is not included, because it is larger than GitHub allows.

1. Get Godot 4.8 (standard, Windows 64-bit) from [godotengine.org](https://godotengine.org/download) and put
   `Godot_v4.8-stable_win64.exe` in a folder called `godot`, next to `game`.
2. Open `game/project.godot` in it once, so it can prepare the pictures.
3. Start `Play Fernshore.bat`. A linked Git worktree will also look in the main checkout for the engine.

## Checking changes

Run `python test.py` for the simulation, save and network tests. Run the following with the console version of Godot to check the actual 3D renderer. These tests use separate world slots and write screenshots to Godot's Fernshore user folder.

```powershell
& .\godot\Godot_v4.8-stable_win64_console.exe --path game -- --bot=wild:show --port=51289
& .\godot\Godot_v4.8-stable_win64_console.exe --path game -- --bot=wild:lodge --port=51290
& .\godot\Godot_v4.8-stable_win64_console.exe --path game -- --bot=wild:caverns --port=51291
```
