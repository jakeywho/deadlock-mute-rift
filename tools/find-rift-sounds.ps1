# lists Deadlock sounds that look rift related, using the Source 2 Viewer CLI.
#
#   .\tools\find-rift-sounds.ps1 -Cli "C:\path\to\Source2Viewer-CLI.exe" -Deadlock "C:\Program Files (x86)\Steam\steamapps\common\Deadlock"
#
# writes into found\ :
#   rift_sounds.txt       every .vsnd_c whose path matches one of the -Patterns
#   rift_event_sounds.txt sounds used by soundevents whose name matches, like music
#                         or ambience that isn't called rift itself
#   candidates.txt        both lists merged, ready to copy into sounds.txt
#   soundevents\          the decompiled soundevent files, if you want to read them
#
# go through candidates.txt, copy the ones you want muted into sounds.txt, then build.

param(
    [Parameter(Mandatory = $true)][string]$Cli,
    [Parameter(Mandatory = $true)][string]$Deadlock,
    # the game calls the Unstable Rift "koth" internally
    [string[]]$Patterns = @("koth", "rift"),
    # "rift" is inside "drifter", the hero, so leave those out
    [string[]]$Exclude = @("drifter")
)

$ErrorActionPreference = "Stop"

$repo   = Split-Path $PSScriptRoot
$vpk    = Join-Path $Deadlock "game\citadel\pak01_dir.vpk"
$found  = Join-Path $repo "found"
$evDir  = Join-Path $found "soundevents"

if (-not (Test-Path $Cli)) { throw "can't find $Cli" }
if (-not (Test-Path $vpk)) { throw "can't find $vpk" }
if (Test-Path $found) { Remove-Item $found -Recurse -Force }
New-Item $found -ItemType Directory | Out-Null

function Test-Pattern($text) {
    foreach ($x in $Exclude) { $text = $text -replace [regex]::Escape($x), "" }
    foreach ($p in $Patterns) { if ($text -like "*$p*") { return $true } }
    return $false
}

# reads a decompiled .vsndevts (kv3 text) and returns every sound path used by
# events whose name matches a pattern, as objects with Sound and Event
function Get-EventSounds($file) {
    $depth = 0
    $evName = $null
    foreach ($line in Get-Content $file) {
        # ignore anything inside quotes when counting brackets
        $bare = $line -replace '"[^"]*"', '""'
        if ($depth -eq 1 -and $line -match '^\s*"?([\w\.\-]+)"?\s*=') {
            $evName = $Matches[1]
        }
        if ($evName -and $depth -ge 1 -and (Test-Pattern $evName)) {
            foreach ($m in [regex]::Matches($line, '"(sounds/[^"]+?)\.vsnd(_c)?"')) {
                [pscustomobject]@{ Sound = $m.Groups[1].Value + ".vsnd"; Event = $evName }
            }
        }
        $depth += ([regex]::Matches($bare, '[\{\[]')).Count
        $depth -= ([regex]::Matches($bare, '[\}\]]')).Count
        if ($depth -le 1 -and $bare -match '[\}\]]') { $evName = $null }
    }
}

# 1. sound files with the pattern anywhere in the path
$filters = ($Patterns | ForEach-Object { "sounds/*$_*" }) -join ","
$listing = & $Cli -i $vpk --vpk_list -e "vsnd_c" -f $filters 2>&1 | ForEach-Object { "$_" }
# the CLI exits non-zero when nothing matches, which is fine here
if ($LASTEXITCODE -ne 0 -and -not ($listing -match "No files matched")) {
    throw "Source2Viewer-CLI failed listing sounds: $listing"
}

$byPath = $listing |
    ForEach-Object { [regex]::Matches($_, 'sounds/[^\s"]+?\.vsnd_c') } |
    ForEach-Object { $_.Value -replace '_c$', '' } |
    Where-Object { Test-Pattern $_ } |
    Sort-Object -Unique

$byPath | Set-Content (Join-Path $found "rift_sounds.txt")
Write-Host "$(@($byPath).Count) sound files have the pattern in their path"

# 2. soundevent files that mention the pattern
$evFiles = foreach ($p in $Patterns) {
    & $Cli -i $vpk --vpk_search $p -e "vsndevts_c"
}
$evFiles = $evFiles |
    ForEach-Object { [regex]::Matches($_, '[\w/\.\-]+\.vsndevts_c') } |
    ForEach-Object { $_.Value } |
    Sort-Object -Unique
Write-Host "$(@($evFiles).Count) soundevent files mention it"

# 3. decompile them and pull out the sounds that matching events play
$byEvent = @()
if ($evFiles) {
    & $Cli -i $vpk -f ($evFiles -join ",") -e "vsndevts_c" -o $evDir -d -q
    if ($LASTEXITCODE -ne 0) { throw "Source2Viewer-CLI failed decompiling soundevents" }

    $byEvent = Get-ChildItem $evDir -Recurse -File |
        Where-Object { $_.Name -like "*.vsndevts" } |
        ForEach-Object { Get-EventSounds $_.FullName }
}

$byEvent | Sort-Object Sound, Event -Unique |
    ForEach-Object { "{0}  # {1}" -f $_.Sound, $_.Event } |
    Set-Content (Join-Path $found "rift_event_sounds.txt")
$eventSounds = $byEvent | ForEach-Object { $_.Sound } | Sort-Object -Unique
Write-Host "$(@($eventSounds).Count) sounds are played by events with the pattern in their name"

# 4. merged list, with the event name as a comment where we know it
$events = @{}
foreach ($e in $byEvent) {
    if (-not $events.ContainsKey($e.Sound)) { $events[$e.Sound] = @() }
    if ($events[$e.Sound] -notcontains $e.Event) { $events[$e.Sound] += $e.Event }
}
$all = @($byPath) + @($eventSounds) | Where-Object { $_ } | Sort-Object -Unique
$all | ForEach-Object {
    if ($events.ContainsKey($_)) { "{0}  # {1}" -f $_, ($events[$_] -join ", ") } else { $_ }
} | Set-Content (Join-Path $found "candidates.txt")

Write-Host ""
Write-Host "$(@($all).Count) candidates -> $(Join-Path $found 'candidates.txt')"
Write-Host "check them over and copy the ones you want into sounds.txt"
