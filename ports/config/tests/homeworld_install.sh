#!/bin/bash
# homeworld_install.sh - the host check of Homeworld's install rules (install.c): the plans Config
# makes for the installed game's folder copied whole (with the CD's MOVIES folder beside it, in the
# CD's capitals), for the two needed files alone, for a folder without Update.big, for speech and
# music that do not lie beside Homeworld.big (not taken), and into a game directory that has the
# files already; then the first plan run as Config runs it. The stand-in files are empty or sparse:
# no game data. Status 0 when every plan is as meant.
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/hwinst.XXXXXX")
trap 'rm -rf "$T"' EXIT
${CC:-cc} -O1 -w -o "$T/insttest" tests/insttest.c tr1psx.c -lpthread || { echo "homeworld_install: insttest does not build"; exit 1; }
mkdir "$T/tools"
bad=0
plan() { "$T/insttest" "$T/$1" homeworld homeworld "$T/tools" $2 > "$T/$1.out" 2>&1; }
# check NAME FILES COMPLETE MISSING
check() {
    local head
    head=$(head -1 "$T/$1.out")
    case "$head" in "plan: $2 files, "*"complete $3, missing '$4',"*) echo "$1: $2 files, complete $3${4:+, missing $4}";;
        *) echo "FAILED: $1: $head"; bad=1;; esac
}
# has NAME "SRC -> DST": the plan moves SRC (below the install folder) to DST (below the root)
has() { grep -qxF "  /install/$2 -> /homeworld/$3" "$T/$1.out" || { echo "FAILED: $1: no $2 -> $3"; bad=1; }; }
# not NAME PATTERN: the plan takes no file whose source matches PATTERN
not() { ! grep "^  /install/.* -> " "$T/$1.out" | grep -q -- "$2" || { echo "FAILED: $1: takes $2"; bad=1; }; }
MOVIES="SIERRA.BIK RELIC.BIK 00_01.BIK 01_02.BIK 02_03.BIK 03_04.BIK 04_05.BIK 05_06.BIK 06_07.BIK 07_08.BIK
        08_09.BIK 09_10.BIK 10_11.BIK 11_12.BIK 12_13.BIK 13_14.BIK 14_15.BIK 15_16.BIK 16_17.BIK"
# the installed game's folder: its four files and others the port does not use, in the installer's case
game_folder() {
    mkdir -p "$1/Homeworld/Data" "$1/MOVIES"
    truncate -s 400M "$1/Homeworld/Homeworld.big"; truncate -s 4M "$1/Homeworld/Update.big"
    truncate -s 90M "$1/Homeworld/HW_Comp.vce"; truncate -s 90M "$1/Homeworld/HW_Music.wxd"
    for f in Homeworld.exe readme.txt Data/stray.big; do echo x > "$1/Homeworld/$f"; done
    for m in $MOVIES; do truncate -s 4M "$1/MOVIES/$m"; done
}

# 1 the installed folder whole, the CD's MOVIES beside it: the four files under their names, the 19
#   films into Movies/ in lower case, nothing else
mkdir -p "$T/folder/homeworld"; game_folder "$T/folder/install"
plan folder; check folder 23 1 ""
has folder Homeworld/Homeworld.big Homeworld.big; has folder Homeworld/Update.big Update.big
has folder Homeworld/HW_Comp.vce HW_Comp.vce; has folder Homeworld/HW_Music.wxd HW_Music.wxd
has folder MOVIES/SIERRA.BIK Movies/sierra.bik; has folder MOVIES/16_17.BIK Movies/16_17.bik
not folder Homeworld.exe; not folder readme.txt; not folder stray.big
# 2 the two needed files alone, loose in the install folder, in lower case
mkdir -p "$T/alone/install" "$T/alone/homeworld"
truncate -s 400M "$T/alone/install/homeworld.big"; truncate -s 4M "$T/alone/install/update.big"
plan alone; check alone 2 1 ""
has alone homeworld.big homeworld.big; has alone update.big update.big
# 3 a folder without Update.big (the game not patched to 1.05): not complete
mkdir -p "$T/unpatched/install/Homeworld" "$T/unpatched/homeworld"
truncate -s 400M "$T/unpatched/install/Homeworld/Homeworld.big"
plan unpatched; check unpatched 1 0 "update.big"
# 4 speech and music that do not lie beside Homeworld.big: not taken
mkdir -p "$T/stray/install/Homeworld" "$T/stray/install/elsewhere" "$T/stray/homeworld"
truncate -s 400M "$T/stray/install/Homeworld/Homeworld.big"; truncate -s 4M "$T/stray/install/Homeworld/Update.big"
truncate -s 90M "$T/stray/install/elsewhere/HW_Comp.vce"; truncate -s 90M "$T/stray/install/elsewhere/HW_Music.wxd"
plan stray; check stray 2 1 ""
not stray HW_Comp.vce; not stray HW_Music.wxd
# 5 a game directory that has the files: nothing to do, nothing written over
mkdir -p "$T/there/homeworld/Movies"; game_folder "$T/there/install"
for f in Homeworld.big Update.big HW_Comp.vce HW_Music.wxd; do echo x > "$T/there/homeworld/$f"; done
for m in $MOVIES; do echo x > "$T/there/homeworld/Movies/${m,,}"; done
plan there; check there 0 1 ""
# 6 the first plan run as Config runs it: every file in its place, under its name, its size kept
plan folder install
tail -1 "$T/folder.out" | grep -qx "state 2, error ''" || { echo "FAILED: the install: $(tail -1 "$T/folder.out")"; bad=1; }
for f in Homeworld.big:419430400 Update.big:4194304 HW_Comp.vce:94371840 HW_Music.wxd:94371840 Movies/sierra.bik:4194304; do
    [ "$(stat -c %s "$T/folder/homeworld/${f%:*}" 2> /dev/null)" = "${f#*:}" ] || { echo "FAILED: the install: ${f%:*}"; bad=1; }
done
[ "$(ls "$T/folder/homeworld/Movies" | wc -l)" = 19 ] || { echo "FAILED: the install: not 19 films"; bad=1; }
[ ! -e "$T/folder/install/Homeworld/Homeworld.big" ] || { echo "FAILED: the install: Homeworld.big still in the install folder"; bad=1; }
echo "install: $(tail -1 "$T/folder.out")"
# the page's words
sed -n '/^1: /,$p' "$T/alone.out" | sed 's/^/  /'
[ $bad = 0 ] && echo "homeworld_install: ok" || echo "homeworld_install: FAILED"
exit $bad
