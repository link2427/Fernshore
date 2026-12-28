@echo off
setlocal
set "engine=%~dp0godot\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" for /f "delims=" %%D in ('git -C "%~dp0." rev-parse --path-format^=absolute --git-common-dir 2^>nul') do set "engine=%%D\..\godot\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" (
    echo Put Godot_v4.8-stable_win64.exe in the godot folder beside game.
    pause
    exit /b 1
)
start "" "%engine%" --path "%~dp0game"
