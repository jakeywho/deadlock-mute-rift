# deadlock-mute-rift

Mutes all the rift sounds in Deadlock by replacing each one with a short clip of silence.

Same idea as the mute Christmas train mod: the game still plays the sound, it's just silent.

## Install

1. Make an `addons` folder in `Deadlock\game\citadel` if you don't have one
2. Open `Deadlock\game\citadel\gameinfo.gi` and add `Game citadel/addons` in SearchPaths, above `Game citadel`
3. Put `pak09_dir.vpk` from `dist` in `addons`

Deadlock Mod Manager uses pak01 to pak07 and pak08 is the Drifter/Omen mod, so this one is pak09. If that's taken, build with `-Pak 10` (or any free number).

Game updates sometimes reset gameinfo.gi, just add the line again.

## Building (Windows)

Needs CSDK 13 and the Source 2 Viewer CLI (`Source2Viewer-CLI.exe`, from the Source 2 Viewer releases page).

### 1. Find the rift sounds

```
.\tools\find-rift-sounds.ps1 -Cli "C:\path\to\Source2Viewer-CLI.exe" -Deadlock "C:\Program Files (x86)\Steam\steamapps\common\Deadlock"
```

This writes `found\rift_sounds.txt` (sound files with "rift" in the path) and `found\rift_soundevents.txt` (soundevent files that mention rift). Some rift sounds might not have "rift" in their file name, so check the soundevents too. Add more search words with `-Patterns rift,portal`.

### 2. Pick the sounds

Copy the paths you want muted into `sounds.txt`, one per line.

### 3. Build

```
.\build.ps1 -Csdk "C:\path\to\CSDK_13"
```

The vpk ends up in `dist\pak09_dir.vpk`. Add `-Deadlock "<Deadlock folder>"` to copy it straight into `game\citadel\addons` (an existing pak09 gets backed up first).

If PowerShell won't run the scripts, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once.

## Notes

- Only sound files get replaced, no soundevents, so game updates that change soundevents won't break it. If Valve renames or adds rift sounds, run step 1 again and rebuild
- If a sound in `sounds.txt` is shared with something else in the game, that goes quiet too
