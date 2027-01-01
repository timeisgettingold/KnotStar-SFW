# What's changed from plain VODKA

KnotStar SFW runs the game through VODKA by skuza, the Xbox Series compatibility layer. VODKA is free software under the GNU GPL v3.

## VODKA isn't in here

This version comes without VODKA. skuza's site is gone, so you copy the `vodka` folder out of the [full KnotStar SFW](https://gitgud.io/BredInViceCity/KnotStar-SFW) on GitGud. Its files are exactly the ones skuza released. The launcher was made for and tested with v0.9.1.

## What the launcher does differently

The launcher takes the place of VODKA's own launcher, `vodka-launcher.exe`. That one stays in your VODKA folder, untouched, but KnotStar SFW doesn't use it. Everything below uses options VODKA already has and documents in its README.

This page is about VODKA. The launcher can start other builds too. Each one gets the same settings under its own names, and only the ones it has. Which builds those are is in the [README](README.md).

### Memory: the RAM floor is on

VODKA can skip optional GPU copies when free memory runs low (`LARP_HOST_RAM_FLOOR_MB`), but it ships with that turned off. The launcher turns it on at 1024 MiB in the **Switches** box, where you can change or remove it.

Measured with VODKA v0.8.1 on the dev machine (RX 9070 XT, 32 GB RAM, 1920x1080, Series S profile), 300-second runs in the world:

| | Floor off | Floor at 1 GB |
| --- | ---: | ---: |
| fps | 59.5 (low of 6) | **60.0 (low of 58, 99% of frames under 16.7 ms)** |
| Hitches of 65 ms or more in 5 minutes | 0 | **0** |
| Game memory (private bytes) | 21.2 GB | **19.4 GB** |
| Free system RAM | 2.9 to 3.9 GB, with a low-memory alert | **4.2 to 5.6 GB, no alert** |

The floor-off run had a 60 fps cap and the floor-on run had 120, but the game holds itself to 60 in the world either way.

### Shaders: full preparation with a loading screen

**Prepare Shaders** runs VODKA's own full preparation:

```
vodka.exe prepare-shaders "<game folder>" --console <series-s or series-x> --prepare-mode full
```

`--prepare-mode full` is VODKA's Full mode, the same default its own launcher uses. While it runs, the launcher shows a loading screen with art. VODKA opens its own window beside it, and the launcher leaves that window alone. The percentage on the loading screen is a guess from counting finished shader files, because VODKA only shows its real progress in its own window. Stopping keeps the shaders that are already done.

### Starting the game

```
vodka.exe run "<game folder>\game_scarlett_master.exe" --execute --console <series-s or series-x>
```

VODKA's text window starts minimized and stays empty, because the launcher writes down what VODKA says instead (see below). The launcher brings the game window up. It follows the loading by reading the game window's title, and calls the game loaded once it draws more than 1,000 things a frame. The first start after a VODKA update can take about 10 minutes, because VODKA goes through its whole shader cache again. It took 8 on the test PC.

### The log, crash help and play time

- What VODKA says while the game runs goes into `logs\game.log` next to the launcher, and shows up on the **Log** page. The log from the time before is kept as `game-before.log`. Nothing gets uploaded.
- When the game closes with an error, the launcher looks at the code it closed with and at the end of that log. It compares them with crashes that VODKA's source code and other builds' help pages explain, and tells you what fits. If nothing fits, it says that.
- While you play, it reads the frame rate from the game window's title and asks Windows how much memory the game uses. Your play time is kept in `play-time.json` next to the launcher.

### Settings it hands to VODKA

These are VODKA's own environment variables. The launcher sets them only for the VODKA it starts, not for your whole PC. Before each start it clears any other `LARP_` variables left over from last time.

| In the launcher | What VODKA gets |
| --- | --- |
| Game folder | `LARP_GAME_DIR` |
| Shader cache folder | `LARP_CACHE_DIR` |
| Build folder | `LARP_DATA_DIR`, set to the `data` folder inside it |
| Resolution | `LARP_RESOLUTION` |
| Frame cap | `LARP_FRAME_RATE` |
| Console | `--console series-s` or `--console series-x` |
| Turn all mods off | `LARP_NO_MODS=1` |
| Switches | each `NAME=value` becomes a variable with that name. Entries without a name are skipped. |

### Starting and stopping

- If VODKA is already running, the launcher asks before it stops it, and never starts a second one on top.
- Closing the launcher closes the game too. It asks first.

### What the Mods page changes in the `vodka` folder

Only when you use it, and it asks before it copies anything:

- It copies the mods you pick: `.dll` and `.asi` mods into `vodka\mods`, VISE and its plugins, scripts and packages next to `vodka.exe`, and ViceHook Lua mods into `mods\scripts`.
- **Off** renames a mod instead of deleting it: `.disabled` on the end for mods in `vodka\mods`, `.off` for files next to `vodka.exe`, a `.disabled` folder for VISE plugins, scripts and packages, and a `mods-off` folder for ViceHook Lua mods.
- **Remove** sends a mod to the Recycle Bin. It never removes VODKA's own files.
- **Turn all mods off** sets VODKA's own `LARP_NO_MODS=1` and parks VISE and the other loaders next to `vodka.exe` (renamed to `.off`) until you turn mods back on.
- Before a mod goes in or gets turned on, it copies your story saves from `vodka\data\7952987A\saves` to `vodka\save-copies`, if they changed since the last copy. The newest 10 stay, and older ones go to the Recycle Bin.
- It keeps track of what it installed in `vodka\launcher-mods.json`.
- If somebody who made part of one of our own mods wants it gone, that mod goes on the signed update list, and the launcher moves it to the Recycle Bin. That only works on mods whose folder starts with `knotstar-`. Everybody else's mods are left alone.
- It never touches the game's files.
