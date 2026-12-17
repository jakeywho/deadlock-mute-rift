# lists Deadlock sounds that look rift related, using the Source 2 Viewer CLI.
#
#   .\tools\find-rift-sounds.ps1 -Cli "C:\path\to\Source2Viewer-CLI.exe" -Deadlock "C:\Program Files (x86)\Steam\steamapps\common\Deadlock"
#
# writes two files into found\ :
#   rift_sounds.txt      every .vsnd_c whose path matches one of the -Patterns
#   rift_soundevents.txt soundevent files that mention the -Patterns (to find sounds with other names)
#
# go through rift_sounds.txt, copy the ones you want muted into sounds.txt, then build.

param(
    [Parameter(Mandatory = $true)][string]$Cli,
    [Parameter(Mandatory = $true)][string]$Deadlock,
    [string[]]$Patterns = @("rift")
)

$ErrorActionPreference = "Stop"

$repo  = Split-Path $PSScriptRoot
$vpk   = Join-Path $Deadlock "game\citadel\pak01_dir.vpk"
$found = Join-Path $repo "found"

if (-not (Test-Path $Cli)) { throw "can't find $Cli" }
if (-not (Test-Path $vpk)) { throw "can't find $vpk" }
if (-not (Test-Path $found)) { New-Item $found -ItemType Directory | Out-Null }

# 1. sound files with the pattern anywhere in the path
$filters = ($Patterns | ForEach-Object { "sounds/*$_*" }) -join ","
$sounds  = & $Cli -i $vpk --vpk_list -e "vsnd_c" -f $filters
if ($LASTEXITCODE -ne 0) { throw "Source2Viewer-CLI failed listing sounds" }

# the cli prints a few extra lines, keep only the paths
$sounds = $sounds | ForEach-Object { $_.Trim() } |
    Where-Object { $_ -match '^sounds/.+\.vsnd_c' } |
    ForEach-Object { ($_ -split '\s+')[0] } |
    Sort-Object -Unique

$soundsOut = Join-Path $found "rift_sounds.txt"
$sounds | Set-Content $soundsOut
Write-Host "$($sounds.Count) sound files -> $soundsOut"

# 2. soundevent files that mention the pattern, so we can spot sounds that aren't named rift
$events = foreach ($p in $Patterns) {
    & $Cli -i $vpk --vpk_search $p -e "vsndevts_c"
}
$events = $events | ForEach-Object { $_.Trim() } |
    Where-Object { $_ -match 'vsndevts_c' } |
    Sort-Object -Unique

$eventsOut = Join-Path $found "rift_soundevents.txt"
$events | Set-Content $eventsOut
Write-Host "$($events.Count) soundevent files mention it -> $eventsOut"
Write-Host ""
Write-Host "to read a soundevent file, open pak01_dir.vpk in Source 2 Viewer and find it, or export with:"
Write-Host "  & `"$Cli`" -i `"$vpk`" -f soundevents/ -e vsndevts_c -o found\soundevents -d"
