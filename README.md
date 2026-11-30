# wwf-wrestlemania

Midway's source code for **WWF WrestleMania** (arcade, 1995), forked from
[historicalsource/wwf-wrestlemania](https://github.com/historicalsource/wwf-wrestlemania),
with a working build:

* `tools/build.sh` rebuilds **rev 1.30 (8/10/95)** from this source and art. All 18 program and
  image ROMs are **byte-identical** to the MAME `wwfmania` set. See [BUILD.md](BUILD.md).
* `WIDESCREEN=1 tools/build.sh` builds a **widescreen** variant: the game draws its whole
  512-pixel video page instead of the middle 400 columns.

## Widescreen

![WWF WrestleMania widescreen build: a match](docs/wwf_widescreen_fight.png)

The same moment in the original build and the widescreen build. The middle of the widescreen
picture is pixel-identical; the sides are extra ring and crowd the game now draws:

| Original (4:3) | Widescreen |
|---|---|
| ![Original 4:3](docs/wwf_normal.png) | ![Widescreen](docs/wwf_widescreen.png) |

The real board only displays 400 columns, so the widescreen build needs an emulator that shows
the whole page. [Replica-/NBA-JAM---Recompiled](https://github.com/Replica-/NBA-JAM---Recompiled)
plays it natively on Windows and Linux as **WWF WrestleMania Widescreen**. It applies the build's
18 changed bytes to your own rev 1.30 ROMs, widens the picture during matches, and keeps menus
4:3:

![Character select, kept 4:3](docs/wwf_widescreen_menu.png)

Compared with rev 1.30 the widescreen build changes only the screen clip window (`DISPLAY.EQU`)
and the getup meter positions (`WRESTLE2.ASM`). Details are in [BUILD.md](BUILD.md#widescreen-build).

## What is needed to build

* Linux or WSL with `bash`, `git`, `gcc`, `make`, `curl` and `python3`.
* Fetched automatically on the first run: the [emu2](https://github.com/dmsc/emu2) DOS emulator and
  Midway's `LOAD2.EXE` image packer (from the public NBA Hangtime source dump).
* Included: `tools/gspasm`, an open TI GSPA/GSPLNK-compatible assembler and linker from
  [NBA JAM Recompiled](https://github.com/PocketLucho/NBA-JAM---Recompiled), with three fixes for
  this source.
* Not in the source: the DCS music and speech ROMs (`wwf_music-spch_l1.u2`-`u5`).

WWF, WrestleMania and Midway are trademarks of their owners. The game's code and art are
Midway's; this repository is a preservation fork of the published source.
