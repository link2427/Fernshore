# Releases a new version:   .\release.ps1 0.5
# First commit your changes and describe them in CHANGELOG.md under "## 0.5".
# This sets the version everywhere, commits, tags and pushes. GitHub does the rest in a few minutes.
param([Parameter(Mandatory)] [ValidatePattern('^\d+(\.\d+){1,3}$')] [string] $Version)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Git { & git.exe @args; if ($LASTEXITCODE) { throw "git $args did not work" } }

if ((Git branch --show-current) -ne 'main') { throw 'Switch to main first.' }
$others = Git status --porcelain | Where-Object { $_ -notmatch 'CHANGELOG\.md$' }
if ($others) { throw "Commit or undo these first:`n$($others -join "`n")" }
if ([IO.File]::ReadAllText("$PWD\CHANGELOG.md") -notmatch "(?m)^## $([regex]::Escape($Version))[ \t]*\r?\n\s*[^#\s]") {
    throw "Say what is new in CHANGELOG.md first, under '## $Version'."
}
Git fetch --quiet --tags origin
if (Git tag --list "v$Version") { throw "v$Version already exists. Pick a new number." }
if ([int](Git rev-list --count 'HEAD..origin/main')) { throw 'GitHub has newer commits. Run git pull first.' }

function Set-Version($file, $pattern) {
    $path = "$PWD\$file"
    $text = [IO.File]::ReadAllText($path)
    if ($text -notmatch $pattern) { throw "Could not find the version in $file" }
    [IO.File]::WriteAllText($path, [regex]::Replace($text, $pattern, "`${1}$Version"))
}
Set-Version 'game\project.godot' '(?<=^|\n)(config/version=")[^"]+'
Set-Version 'game\scripts\main.gd' '(const VERSION := ")[^"]+'
Set-Version 'README.txt' '(FERNSHORE  version )[\d.]+'

Git add CHANGELOG.md game/project.godot game/scripts/main.gd README.txt
if (Git status --porcelain) { Git commit --quiet -m "Fernshore $Version" }
Git tag -a "v$Version" -m "Fernshore $Version"
Git push --atomic origin main "v$Version"
Write-Host "Fernshore $Version is on its way: https://github.com/link2427/Fernshore/actions"
