# builds the mute rift mod into dist\pak09_dir.vpk
#
# needs CSDK 13 (resourcecompiler) and Source2Viewer-CLI to pack the vpk,
# since CSDK 13 has no vpk.exe. run from the repo folder:
#   .\build.ps1 -Csdk "C:\path\to\CSDK_13" -Cli "C:\path\to\Source2Viewer-CLI.exe"
#
# optional: copy the vpk straight into the game
#   .\build.ps1 -Csdk "C:\path\to\CSDK_13" -Cli "C:\path\to\Source2Viewer-CLI.exe" -Deadlock "C:\Program Files (x86)\Steam\steamapps\common\Deadlock"
#
# every path in sounds.txt (or -List) gets replaced with a short silent wav.

param(
    [Parameter(Mandatory = $true)][string]$Csdk,
    # Source2Viewer-CLI.exe, packs the vpk. without it vpk.exe from the CSDK is tried
    [string]$Cli,
    # list of sounds to mute, sounds.txt by default
    [string]$List,
    [string]$Addon = "mute_rift",
    # Deadlock Mod Manager uses pak01-07 and pak08 is the Drifter/Omen mod
    [ValidateRange(1, 99)][int]$Pak = 9,
    [string]$Deadlock,
    # length of the silent clip in seconds
    [double]$Seconds = 0.05
)

$ErrorActionPreference = "Stop"

$repo     = $PSScriptRoot
$rc       = Join-Path $Csdk "game\bin\win64\resourcecompiler.exe"
$vpkTool  = Join-Path $Csdk "game\bin\win64\vpk.exe"
$content  = Join-Path $Csdk "content\citadel_addons\$Addon"
$game     = Join-Path $Csdk "game\citadel_addons\$Addon"
$list     = if ($List) { $List } else { Join-Path $repo "sounds.txt" }
$dist     = Join-Path $repo "dist"
$pakName  = "pak{0:D2}_dir.vpk" -f $Pak

if (-not (Test-Path $rc)) { throw "can't find $rc" }
if ($Cli) {
    if (-not (Test-Path $Cli)) { throw "can't find $Cli" }
}
elseif (-not (Test-Path $vpkTool)) {
    throw "nothing to pack the vpk with. pass -Cli with the path to Source2Viewer-CLI.exe (CSDK 13 has no vpk.exe)"
}
if (-not (Test-Path $list)) { throw "can't find $list" }

# sounds.txt: one sound per line, # for comments. accepts .vsnd, .vsnd_c or no extension
$sounds = Get-Content $list |
    ForEach-Object { ($_ -replace '#.*$', '').Trim() } |
    Where-Object { $_ } |
    ForEach-Object { ($_ -replace '\\', '/') -replace '\.vsnd(_c)?$', '' } |
    Sort-Object -Unique

if (-not $sounds) { throw "$list has no sounds in it yet. run tools\find-rift-sounds.ps1 first" }
foreach ($s in $sounds) {
    if ($s -notlike "sounds/*") { throw "'$s' doesn't start with sounds/" }
}

function Write-SilentWav($path) {
    # 16 bit mono 44.1kHz pcm, all zeros
    $rate     = 44100
    $samples  = [int]([math]::Ceiling($rate * $Seconds))
    $dataSize = $samples * 2

    $dir = Split-Path $path
    if (-not (Test-Path $dir)) { New-Item $dir -ItemType Directory -Force | Out-Null }

    $fs = [System.IO.File]::Create($path)
    $w  = New-Object System.IO.BinaryWriter($fs)
    try {
        $w.Write([System.Text.Encoding]::ASCII.GetBytes("RIFF"))
        $w.Write([int](36 + $dataSize))
        $w.Write([System.Text.Encoding]::ASCII.GetBytes("WAVE"))
        $w.Write([System.Text.Encoding]::ASCII.GetBytes("fmt "))
        $w.Write([int]16)           # fmt chunk size
        $w.Write([int16]1)          # pcm
        $w.Write([int16]1)          # mono
        $w.Write([int]$rate)
        $w.Write([int]($rate * 2))  # byte rate
        $w.Write([int16]2)          # block align
        $w.Write([int16]16)         # bits per sample
        $w.Write([System.Text.Encoding]::ASCII.GetBytes("data"))
        $w.Write([int]$dataSize)
        $w.Write((New-Object byte[] $dataSize))
    }
    finally {
        $w.Dispose()
    }
}

# fresh addon folders
foreach ($d in $content, $game) {
    if (Test-Path $d) { Remove-Item $d -Recurse -Force }
    New-Item $d -ItemType Directory | Out-Null
}

# write a silent wav for every sound and compile it
foreach ($s in $sounds) {
    $wav = Join-Path $content (($s -replace '/', '\') + ".wav")
    Write-SilentWav $wav
    & $rc -i $wav
    if ($LASTEXITCODE -ne 0) { throw "resourcecompiler failed on $wav" }
}

# stage only the compiled files and pack them
$stage = Join-Path $env:TEMP "mute_rift_stage"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item $stage -ItemType Directory | Out-Null

$compiled = Get-ChildItem $game -Recurse -File -Include *.vsnd_c
if ($compiled.Count -ne $sounds.Count) {
    Write-Warning "expected $($sounds.Count) compiled sounds but found $($compiled.Count)"
}
foreach ($f in $compiled) {
    $rel  = $f.FullName.Substring($game.Length + 1)
    $dest = Join-Path $stage $rel
    New-Item (Split-Path $dest) -ItemType Directory -Force | Out-Null
    Copy-Item $f.FullName $dest
}

if (-not (Test-Path $dist)) { New-Item $dist -ItemType Directory | Out-Null }
$out = Join-Path $dist $pakName
if (Test-Path $out) { Remove-Item $out -Force }

if ($Cli) {
    & $Cli -i $stage --vpk_create $out
    if ($LASTEXITCODE -ne 0) { throw "Source2Viewer-CLI failed packing the vpk" }
}
else {
    & $vpkTool $stage
    if ($LASTEXITCODE -ne 0) { throw "vpk failed" }
    Move-Item "$stage.vpk" $out -Force
}
Remove-Item $stage -Recurse -Force
Write-Host "built $out with $($compiled.Count) silent sounds"

if ($Deadlock) {
    $addons = Join-Path $Deadlock "game\citadel\addons"
    if (-not (Test-Path $addons)) { throw "can't find $addons" }
    $target = Join-Path $addons $pakName
    if (Test-Path $target) {
        $bak = "$target.bak"
        Copy-Item $target $bak -Force
        Write-Host "$pakName was already in addons, backed it up to $bak"
    }
    Copy-Item $out $target -Force
    Write-Host "installed to $target"
}
