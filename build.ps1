# Makes everything a release needs, in dist\:
#   Fernshore.exe               the launcher, the one file players download
#   Fernshore-<v>-windows.zip   the game, which the launcher fetches
#   latest.json                 tells launchers what the newest version is
# GitHub runs this for every tag (.github\workflows\release.yml). To run it here:
#   .\build.ps1 -Godot path\to\Godot_v4.8-stable_win64.exe -UseEngine
param(
    [Parameter(Mandatory)] [string] $Godot,
    [string] $Tag,          # when given, the version in the game must match it
    [switch] $UseEngine     # ship the Godot program itself instead of the export template (bigger, but no template needed)
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$dist = Join-Path $root 'dist'
$stage = Join-Path $dist 'game'
$Godot = (Resolve-Path $Godot).Path

# The version is written in two places, and players with different ones cannot meet, so they have to agree.
$version = [regex]::Match([IO.File]::ReadAllText("$root\game\project.godot"), 'config/version="([^"]+)"').Groups[1].Value
$inCode = [regex]::Match([IO.File]::ReadAllText("$root\game\scripts\main.gd"), 'const VERSION := "([^"]+)"').Groups[1].Value
if ($version -notmatch '^\d+(\.\d+){1,3}$') { throw "project.godot has no usable version: '$version'" }
if ($version -ne $inCode) { throw "project.godot says $version but main.gd says $inCode. release.ps1 sets both." }
if ($Tag -and $Tag -ne "v$version") { throw "The tag is $Tag but the game says $version. release.ps1 keeps them the same." }

$log = [IO.File]::ReadAllText("$root\CHANGELOG.md")
$notes = [regex]::Match($log, "(?ms)^## $([regex]::Escape($version))[ \t]*\r?\n(.*?)(?=^## |\z)").Groups[1].Value.Trim()
if (-not $notes) { throw "CHANGELOG.md has nothing under '## $version'." }

if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
New-Item -ItemType Directory $stage | Out-Null

Write-Host "Exporting Fernshore $version"
& $Godot --headless --path "$root\game" --import 2>&1 | Out-Host
if ($LASTEXITCODE) { throw "Godot could not import the project ($LASTEXITCODE)" }
if ($UseEngine) {
    & $Godot --headless --path "$root\game" --export-pack Windows "$stage\Fernshore.pck" 2>&1 | Out-Host
    Copy-Item $Godot "$stage\Fernshore.exe"
    Copy-Item "$root\game\addons\godotsteam\win64\*.dll" $stage -Exclude "~*"      # a full export puts these beside the game by itself
} else {
    & $Godot --headless --path "$root\game" --export-release Windows "$stage\Fernshore.exe" 2>&1 | Out-Host
}
if ($LASTEXITCODE) { throw "Godot could not export the game ($LASTEXITCODE)" }
foreach ($f in 'Fernshore.exe', 'Fernshore.pck', 'steam_api64.dll') { if (-not (Test-Path "$stage\$f")) { throw "The export made no $f" } }

Write-Host 'Starting the exported game once'
$gameLog = Join-Path $dist 'start.log'
$p = Start-Process "$stage\Fernshore.exe" "--headless --quit-after 60 --log-file `"$gameLog`"" -PassThru
$null = $p.Handle       # without this the exit code is lost
if (-not $p.WaitForExit(60000)) { $p.Kill(); throw 'The exported game did not close by itself.' }
$said = if (Test-Path $gameLog) { [IO.File]::ReadAllText($gameLog) } else { '' }
if ($p.ExitCode -or $said -notmatch 'Godot Engine' -or $said -match 'ERROR') { throw "The exported game did not start cleanly ($($p.ExitCode)):`n$said" }
Remove-Item $gameLog

Copy-Item "$root\README.txt" $stage
$zip = "Fernshore-$version-windows.zip"
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stage, "$dist\$zip")
Remove-Item $stage -Recurse -Force

# The launcher's number is how often its folder has changed, so it goes up by itself.
$launcher = "1.0.$(git -C $root rev-list --count HEAD -- launcher)"
Write-Host "Building launcher $launcher"
dotnet build "$root\launcher\Launcher.csproj" -c Release -p:Version=$launcher -o "$dist\launcher" --nologo -v q | Out-Host
if ($LASTEXITCODE) { throw 'The launcher did not build' }
Move-Item "$dist\launcher\Fernshore.exe" "$dist\Fernshore.exe"
Remove-Item "$dist\launcher" -Recurse -Force

function Describe($name, $number) {
    [ordered]@{
        version = $number
        file    = $name
        size    = (Get-Item "$dist\$name").Length
        sha256  = (Get-FileHash "$dist\$name" -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}
$latest = [ordered]@{ notes = $notes; game = Describe $zip $version; launcher = Describe 'Fernshore.exe' $launcher }
[IO.File]::WriteAllText("$dist\latest.json", ($latest | ConvertTo-Json))
[IO.File]::WriteAllText("$dist\notes.md", $notes)      # for the release page, not uploaded
Get-ChildItem $dist | Format-Table Name, Length | Out-Host
