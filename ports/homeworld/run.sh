#!/bin/sh
# Homeworld (Gardens of Kadesh) on the Pinedra GPU (the Pinedra core loaded). Arguments go to the game,
# after the port's own (/vanilla: the original 16 simulation updates a second; /window: on the Pinedra
# GPU a window is the screen). The game data (Homeworld.big, Update.big, HW_Comp.vce, HW_Music.wxd: the
# English game, patched to 1.05) lie in the game's data folder (settings.sh's pnd_data,
# /media/fat/games/pinedra/homeworld unless Pinedra Collection moved it); the game keeps its settings,
# saved games and screenshots in settings/ there.
cd "$(dirname "$0")"
PKG=$PWD
export LD_LIBRARY_PATH=/media/fat/pinedra/lib
[ -f /media/fat/pinedra/settings.sh ] && . /media/fat/pinedra/settings.sh "${PND_GAME:-homeworld}"
D=${pnd_data:-$PWD}
[ "${pnd_data_ok-1}" ] || exit 1
for f in Homeworld.big Update.big; do
    ls "$D" 2> /dev/null | grep -qix "$f" || { echo "run.sh: no $f in $D (Pinedra Collection's Get the game)" >&2; exit 1; }
done
export HW_Data="$D"
mkdir -p "$D/settings"
# the desktop SDL reports: the largest picture the core shows (the video menu offers the game's sizes
# that fit in it: 640 x 480, 800 x 600, 1024 x 768)
export PND_MODE=1920x1080
# the size: Pinedra Collection's at every start, the largest of the game's three that fits in it
# (640 x 480 without); the game's own video menu changes it for one session
w=${pnd_w:-640} h=${pnd_h:-480}
if [ "$w" -ge 1024 ] && [ "$h" -ge 768 ]; then size=/1024
elif [ "$w" -ge 800 ] && [ "$h" -ge 600 ]; then size=/800
else size=/640
fi
exec "$PKG/homeworld" /vanilla /window $size /settingspath "$D/settings" "$@"
