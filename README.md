# deadlock-mute-rift

Mutes the Unstable Rift's music, jingles and sound effects in Deadlock by replacing each one with a short clip of silence. The spirit jar voice warnings still play. In the game files the rift is called "koth", so that's the name to search for.

Same idea as the mute Christmas train mod: the game still plays the sound, it's just silent.

## Install

1. Make an `addons` folder in `Deadlock\game\citadel` if you don't have one
2. Open `Deadlock\game\citadel\gameinfo.gi` and add `Game citadel/addons` in SearchPaths, above `Game citadel`
3. Put `pak01_dir.vpk` from the release zip in `addons`. If you already have a pak01 there, rename it to the next free number (pak02_dir.vpk etc)

The GameBanana zip ships `pak01_dir.vpk` like most mods, and Deadlock Mod Manager renumbers it on install. A local build from `build.ps1` is `dist\pak09_dir.vpk` instead, since pak01 to pak08 are taken on my setup. Build with `-Pak 10` (or any free number) to change it.

Game updates sometimes reset gameinfo.gi, just add the line again.

## Building (Windows)

Needs CSDK 13 and the Source 2 Viewer CLI (`Source2Viewer-CLI.exe`, from the Source 2 Viewer releases page), which is used both to find the sounds and to pack the vpk.

### 1. Find the rift sounds

```
.\tools\find-rift-sounds.ps1 -Cli "C:\path\to\Source2Viewer-CLI.exe" -Deadlock "C:\Program Files (x86)\Steam\steamapps\common\Deadlock"
```

This writes a few lists into `found\`:

- `rift_sounds.txt`: sound files with "koth" or "rift" in their path
- `rift_event_sounds.txt`: sounds played by soundevents with "koth" or "rift" in their name. This is how the rift music and ambience get picked up even when the sound files themselves aren't called rift
- `candidates.txt`: both lists merged, with the soundevent name next to each sound where there is one

By default it searches for `koth` and `rift`, and skips anything that only matches because of "drifter" (the hero). Search other words with `-Patterns koth,portal`, and change what gets skipped with `-Exclude`. The decompiled soundevent files end up in `found\soundevents` if you want to read them. If a rift event only points at another event (`soundevent_01 = "..."`), search for that event's name too.

### 2. Pick the sounds

Copy the paths you want muted from `candidates.txt` into `sounds.txt`, one per line. The `# event name` comments can stay.

### 3. Build

```
.\build.ps1 -Csdk "C:\path\to\CSDK_13" -Cli "C:\path\to\Source2Viewer-CLI.exe"
```

CSDK 13 compiles the silent sounds but has no `vpk.exe`, so the CLI packs the vpk. Use `-List <file>` to build from a different list than `sounds.txt`.

The vpk ends up in `dist\pak09_dir.vpk`. Add `-Deadlock "<Deadlock folder>"` to copy it straight into `game\citadel\addons` (an existing pak09 gets backed up first).

### 4. Release zip

```
.\tools\package.ps1
```

Makes `dist\release\deadlock-mute-rift.zip` (the vpk renamed to `pak01_dir.vpk` plus `INSTALL.txt`) and `dist\release\mute_rift_preview.mp3`, a silent clip for the GameBanana audio preview.

If PowerShell won't run the scripts, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once.

## Notes

- Only sound files get replaced, no soundevents, so game updates that change soundevents won't break it. If Valve renames or adds rift sounds, run step 1 again and rebuild
- If a sound in `sounds.txt` is shared with something else in the game, that goes quiet too
