# Fernshore

A solo and co-op island survival game made with Godot 4.8. How to play is in [README.txt](README.txt).

![A beach](pictures/beach.png)

## Playing

Download **[Fernshore.exe](https://github.com/link2427/Fernshore/releases/latest/download/Fernshore.exe)**, open it and
click Install. It is the launcher: each time you open it, it fetches the newest version, and itself, when there is one.

The first time, Windows may say it "protected your PC", because the file is not signed. Click More info, then Run anyway.

The game is kept in `%LOCALAPPDATA%\Fernshore`. Saved islands are elsewhere, so updating never touches them.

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

Run `python test.py` for the simulation, save and network tests. Run the following with the console version of Godot to check the actual 3D renderer. These tests use separate island slots and write screenshots to Godot's Fernshore user folder.

```powershell
& .\godot\Godot_v4.8-stable_win64_console.exe --path game -- --bot=wild:show --port=51289
& .\godot\Godot_v4.8-stable_win64_console.exe --path game -- --bot=wild:lodge --port=51290
& .\godot\Godot_v4.8-stable_win64_console.exe --path game -- --bot=wild:caverns --port=51291
```
