# Building WWF WrestleMania

This tree rebuilds the **WWF WrestleMania arcade game, rev 1.30 (8/10/95)**, from Midway's
original source and art. The output is **byte-identical** to the MAME `wwfmania` set
for all 18 program and image ROMs (2 program + 16 image chips).

The DCS sound ROMs (`wwf_music-spch_l1.u2`-`u5`) are not in this source and are not built.

## Quick start

On Linux, or in WSL on Windows:

```sh
tools/build.sh            # output in build/
```

Needs `bash`, `git`, `gcc`, `make`, `curl` and `python3`. The first run fetches and
builds its two helpers into `tools/cache/` (git-ignored). A full build takes a couple
of minutes.

Output:

| File | What |
|---|---|
| `build/roms/wwf_game_rom_l1.30.u54`, `.u63` | program ROMs (low / high bytes, 512 KB each) |
| `build/roms/wwf_image_rom_l1.u118`-`u133` | image ROMs (1 MB each) |
| `build/wwf.lo`, `wwf.hi`, `wwf_gfx.bin` | the same as whole images |
| `build/wwf.map`, `wwf.lst` | link map and listing |

To check against your own dump of the game:

```sh
python3 tools/verify_roms.py /path/to/wwfmania.zip build/roms
```

## What the build does

Midway built this on DOS with TI's GSP assembler tools and their own image loader.
`tools/build.sh` reproduces those steps:

1. **Art -> image tables.** Midway's `LOAD2.EXE` (the 03/14/95 version, taken from the
   [nba-hangtime](https://github.com/historicalsource/nba-hangtime) source dump) runs under the
   [emu2](https://github.com/dmsc/emu2) DOS emulator (with `tools/emu2-ems.patch` for EMS memory).
   It goes over `IMG/MAIN.LOD`, the eight wrestler `.LOD` files and `IMG/MISC.LOD` in the order of
   `LD.BAT`'s "build everything". It writes the `.TBL`/`.GLO` tables and the raw art (`.IRW`).
   The palette and background files it produces are identical to the copies committed here
   (`IMGPAL.ASM`, `BGNDPAL.ASM`, `BGNDTBL.ASM`, `IMGTBL.ASM`, `BGNDEQU.H`).
2. **Animation sequence tables.** The `.SEQ` files were made by a WWF-only tool (`wwfld`)
   that is not in the source. `tools/make_seq.py` recreates them from `*IMG.H` and the `.LOD`
   frame lists. Each sequence `LABEL` is a table of image pointers, with entry *n* pointing at image
   `LABELnn`. The code reaches frame *n* as `LABEL+FRn` (`ANIM.EQU`, `FRn = n*20h`), and entry 0 is 0.
3. **Assemble and link** `WRESTLE.CMD` with `tools/gspasm/gspasm.py`, an open TMS34010
   assembler and linker compatible with TI GSPA/GSPLNK, from
   [NBA JAM Recompiled](https://github.com/PocketLucho/NBA-JAM---Recompiled) (BSD-3-Clause, see
   `tools/gspasm/LICENSE`). Three changes make it behave like GSPA on this source:
   - stray `)` after a complete expression is ignored (`FACETBL` in `MACROS.H`);
   - `$isname()` looks at its whole argument, so `UPRCUT,T2` (a typo for `UPRCUT_T2` in
     `BRET.ASM`) is not a name and that second sound call is left out, as in the release;
   - `MOVI` reads a 32-bit hex constant as signed when choosing the 16-bit form
     (`movi >ffffffdf,a8` in `ATTRACT.ASM`).
4. **Graphics.** `tools/irw2gfx_wolf.py` lays the raw art into the Wolf Unit's two 8 MB banks,
   with unused space set to `FF` as on erased EPROMs. `tools/split_roms.py` then splits that into
   the chip files.

### Release fixup

The art in `IMG/` was edited after rev 1.30 shipped. Image `BALLD05A` (Doink's ball, a cut
feature) in `IMG/DNKBALL.IMG` has its anchor Y at 68 here, while the released ROM has 33. By
default `build.sh` restores 33 in the generated `MISCIMG.TBL`. `RELEASE_FIXUPS=0 tools/build.sh`
keeps the art exactly as committed. That build differs from the release by that one byte.

## Widescreen build

```sh
WIDESCREEN=1 tools/build.sh build-wide
```

The game draws into 512-pixel-wide video pages but shows only the middle 400 columns
(`DISPLAY.EQU`: `SCRNXP` = 56 pixels of padding each side). The widescreen build makes the game
draw the whole page, so a widened display can show it:

- `DISPLAY.EQU`: the screen window `SCRNST`/`SCRNEND` becomes `[0,-56]`-`[254,456]` instead of
  `[0,-32]`-`[254,432]`. The display list clips every object against this window, and the
  background code uses it to choose which tiles to draw. The blitter's own clip is already
  the full 512 width.
- `WRESTLE2.ASM`: the getup ("RECOVER") meters park off screen and slide in 56 pixels further
  out (`OFFSCR_X` 221 -> 277, `ONSCR_X` 173 -> 229). Otherwise the wider view shows them parked
  at the edges.

Compared with rev 1.30, only 18 bytes of the program ROMs change, and the graphics are
identical. On the original monitor's pixel shape the full 512 columns are about 1.71:1, close
to 16:9. The real board only displays 400 columns, so this build needs an emulator that shows the
whole page. [NBA JAM Recompiled](https://github.com/Replica-/NBA-JAM---Recompiled) does that as
"WWF WrestleMania Widescreen": it applies the 18 bytes to your own rev 1.30 ROMs and shows the
full width while a match is on, keeping the other screens 4:3.

The normal build (`WIDESCREEN` unset) is unchanged and still byte-identical to the release.

### Notes

- `IMG/RAZOR.IRW`, `SHAWN.IRW`, `TAKER.IRW` and `YOKO.IRW` in the repo are stale dumps.
  The build ignores them and regenerates all raw art.
- `ADAM`, `REF`, `ROBO`, `COLL2` and friends are referenced by some files but are not linked
  by `WRESTLE.CMD`.
