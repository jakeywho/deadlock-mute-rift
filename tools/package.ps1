# makes the gamebanana release from a built vpk. run build.ps1 first, then:
#   .\tools\package.ps1
#
# writes into dist\release\ :
#   deadlock-mute-rift.zip   pak01_dir.vpk + INSTALL.txt
#   mute_rift_preview.mp3    2 seconds of silence, gamebanana sound posts need an audio preview
#
# the zip ships pak01 like most gamebanana mods, mod managers renumber it on install

param(
    # the built vpk, dist\pak09_dir.vpk by default
    [string]$Vpk
)

$ErrorActionPreference = "Stop"

$repo    = Split-Path $PSScriptRoot
$dist    = Join-Path $repo "dist"
$release = Join-Path $dist "release"
if (-not $Vpk) { $Vpk = Join-Path $dist "pak09_dir.vpk" }

if (-not (Test-Path $Vpk)) { throw "can't find $Vpk. run build.ps1 first" }

if (Test-Path $release) { Remove-Item $release -Recurse -Force }
$stage = Join-Path $release "zip"
New-Item $stage -ItemType Directory -Force | Out-Null

Copy-Item $Vpk (Join-Path $stage "pak01_dir.vpk")
Copy-Item (Join-Path $repo "INSTALL.txt") $stage
$zip = Join-Path $release "deadlock-mute-rift.zip"
Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $zip
Remove-Item $stage -Recurse -Force

# mpeg1 layer3 128kbps 44.1khz frames with zeroed side info decode as silence
$frame = New-Object byte[] 417
$frame[0] = 0xFF; $frame[1] = 0xFB; $frame[2] = 0x90
$mp3 = New-Object System.IO.MemoryStream
for ($i = 0; $i -lt 77; $i++) { $mp3.Write($frame, 0, $frame.Length) }
[System.IO.File]::WriteAllBytes((Join-Path $release "mute_rift_preview.mp3"), $mp3.ToArray())

Write-Host "done, release zip is $zip"
