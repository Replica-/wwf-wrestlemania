#!/bin/bash
# =============================================================================
#  tools/build.sh - build WWF WrestleMania (rev 1.30) from this source tree
#
#  Usage (from the repository root, on Linux or in WSL):
#      tools/build.sh [output_dir]          (default: build/)
#      WIDESCREEN=1 tools/build.sh build-wide
#          widescreen variant: the game draws its whole 512 pixel page instead of
#          the middle 400 (DISPLAY.EQU SCRNST/SCRNEND). Only the program ROMs change.
#
#  Needs bash, git, gcc, make and python3. On first run it fetches and builds:
#    - emu2 (github.com/dmsc/emu2) with tools/emu2-ems.patch, to run LOAD2.EXE
#    - LOAD2.EXE, Midway's DOS image loader, from historicalsource/nba-hangtime
#  and caches them in tools/cache/.
#
#  Output:
#    <out>/wwf.lo, <out>/wwf.hi   program ROMs (512 KB each, low/high bytes)
#    <out>/wwf_gfx.bin            graphics, Wolf-unit layout (2 x 8 MB banks used)
#    <out>/wwf.map, <out>/wwf.lst link map and listing
#    <out>/roms/                  the same, split into the 18 program/image chips
# =============================================================================
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TOOLS=$ROOT/tools
OUT=$(realpath -m "${1:-$ROOT/build}")
CACHE=$TOOLS/cache
WORK=$OUT/work
mkdir -p "$CACHE" "$OUT"

# --- tools ------------------------------------------------------------------
EMU2=$CACHE/emu2
if [ ! -x "$EMU2" ]; then
  echo "== building emu2"
  T=$(mktemp -d)
  git clone -q https://github.com/dmsc/emu2 "$T/emu2"
  ( cd "$T/emu2" && git checkout -q 9d8698d && git apply "$TOOLS/emu2-ems.patch" && make -s -j"$(nproc)" )
  cp "$T/emu2/emu2" "$EMU2"; rm -rf "$T"
fi
LOAD2=$CACHE/LOAD2.EXE
if [ ! -f "$LOAD2" ]; then
  echo "== fetching LOAD2.EXE"
  curl -fsSL -o "$LOAD2" https://raw.githubusercontent.com/historicalsource/nba-hangtime/main/NEWLOAD2/LOAD2.EXE
fi

# --- 1. art: LOAD2 over the .LOD files, in LD.BAT "build everything" order ---
echo "== LOAD2 (image tables + raw art)"
IMGW=$WORK/img
rm -rf "$IMGW"; mkdir -p "$IMGW/OUT"
cp "$ROOT"/IMG/* "$IMGW"/
rm -f "$IMGW"/*.IRW "$IMGW"/*.irw          # stale dumps in the repo; regenerate all
cp "$LOAD2" "$IMGW/LOAD2.EXE"
for l in MAIN BAM BRET DOINK LEX RAZOR SHAWN TAKER YOKO MISC; do
  A="/A"; [ "$l" = "MAIN" ] && A=""
  ( cd "$IMGW" && EMU2_DRIVE_C="$IMGW" EMU2_DEFAULT_DRIVE=C timeout 900 \
      "$EMU2" LOAD2.EXE "$l" /DC /FC '/T=C:\OUT' /E /X $A < /dev/null > "log_$l.txt" 2>&1 ) \
    || { echo "LOAD2 $l failed, see $IMGW/log_$l.txt"; exit 1; }
  echo "   $l ok"
done

# --- 2. assemble tree: sources + generated tables + rebuilt .SEQ files -------
echo "== preparing assembly tree"
SRC=$WORK/src
rm -rf "$SRC"; mkdir -p "$SRC"
( cd "$ROOT" && cp *.ASM *.H *.EQU *.HDR WRESTLE.CMD "$SRC"/ )
for f in "$IMGW"/OUT/*; do cp "$f" "$SRC/$(basename "$f" | tr a-z A-Z)"; done
# Release fixup: the art in IMG/ was touched after rev 1.30 shipped. The (cut) Doink ball
# image BALLD05A in DNKBALL.IMG has ANIY 68 here but 33 in the released ROM.
# RELEASE_FIXUPS=0 keeps the art exactly as committed.
if [ "${RELEASE_FIXUPS:-1}" = "1" ]; then
  python3 - "$SRC/MISCIMG.TBL" <<'EOF'
import sys
p = sys.argv[1]; s = open(p, encoding='latin-1').read()
old = 'BALLD05A:\n\t.word   76,66,38,68\n'
new = 'BALLD05A:\n\t.word   76,66,38,33\n'
t = s.replace('\r\n', '\n')
assert t.count(old) == 1, 'BALLD05A header not found as expected'
open(p, 'w', encoding='latin-1', newline='\r\n').write(t.replace(old, new))
print('   release fixup: BALLD05A ANIY 68 -> 33')
EOF
fi
for p in BAM:BAMIMG:BAM BRET:BRETIMG:BRET DOINK:DOINKIMG:DOINK LEX:LEXIMG:LEX \
         RAZOR:RAZORIMG:RAZOR SHAWN:SHAWNIMG:SHAWN TAKER:TAKERIMG:TAKER YOKO:YOKOIMG:YOKO; do
  IFS=: read -r seq hdr lod <<< "$p"
  python3 "$TOOLS/make_seq.py" "$ROOT/$hdr.H" "$ROOT/IMG/$lod.LOD" "$SRC/$seq.SEQ" | sed 's/^/   /'
done

# --- 3. assemble + link -------------------------------------------------------
echo "== gspasm (assemble + link WRESTLE.CMD)"
( cd "$SRC" && python3 "$TOOLS/gspasm/gspasm.py" . WRESTLE.CMD "$OUT/wwf" -D "WIDESCREEN=${WIDESCREEN:-0}" )
strings -n 20 <(python3 - "$OUT/wwf.lo" "$OUT/wwf.hi" <<'EOF'
import sys
a = open(sys.argv[1], 'rb').read(); b = open(sys.argv[2], 'rb').read()
d = bytearray(len(a) * 2); d[0::2] = a; d[1::2] = b; sys.stdout.buffer.write(d)
EOF
) | grep -m1 "REV" | sed 's/^/   version: /' || true

# --- 4. graphics ---------------------------------------------------------------
echo "== graphics image"
IRWS=()
for n in main misc bam bret doink lex razor shawn taker yoko; do
  f=$(ls "$IMGW" | grep -i "^$n\.irw$" | head -1)
  [ -n "$f" ] || { echo "missing $n.irw"; exit 1; }
  IRWS+=("$IMGW/$f")
done
python3 "$TOOLS/irw2gfx_wolf.py" "$OUT/wwf_gfx.bin" "${IRWS[@]}"
head -c 16777216 "$OUT/wwf_gfx.bin" > "$OUT/wwf_gfx.tmp" && mv "$OUT/wwf_gfx.tmp" "$OUT/wwf_gfx.bin"

# --- 5. per-chip ROM files (MAME 'wwfmania' names) ---------------------------
python3 "$TOOLS/split_roms.py" "$OUT/wwf.lo" "$OUT/wwf.hi" "$OUT/wwf_gfx.bin" "$OUT/roms"

echo
echo "Done:"; ls -la "$OUT"/wwf.lo "$OUT"/wwf.hi "$OUT"/wwf_gfx.bin "$OUT"/roms
