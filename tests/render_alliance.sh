#!/usr/bin/env bash
# bash tests/render_alliance.sh <new preview directory>
set -eu
cd "$(dirname "$0")/.."
mkdir -p "${1:?preview directory required}"
out=$(realpath "$1")
d=$(mktemp -d "${TMPDIR:-/tmp}/mate-film.XXXXXXXX")
export XDG_DATA_HOME="$d/profile"
for part in court revolt defeat ending; do
    export INTRO_DIR="$d/$part"
    mkdir -p "$INTRO_DIR"
    godot --audio-driver Dummy --rendering-driver opengl3 --resolution 480x270 --fixed-fps 30 \
        -s tests/two_crowns.gd -- --test-mode "--$part"
done
bash tests/encode_two_crowns.sh "$d/court" "$d/a.mp4"
bash tests/encode_revolt.sh "$d/revolt" "$d/b.mp4"
bash tests/encode_defeat.sh "$d/defeat" "$d/c.mp4"
ffmpeg -v error -y -i "$d/a.mp4" -i "$d/b.mp4" -i "$d/c.mp4" -filter_complex '[0:v][0:a][1:v][1:a][2:v][2:a]concat=n=3:v=1:a=1[v][a]' -map '[v]' -map '[a]' -c:v libx264 -threads 3 -preset medium -b:v 216k -pix_fmt yuv420p -c:a aac -b:a 48k -movflags +faststart "$out/First.mp4"
ffmpeg -loglevel error -y -framerate 30 -i "$d/ending/%03d.png" -i sfx/break_boss.ogg -i sfx/crown_resolve.ogg -i sfx/ting.ogg -f lavfi -i anoisesrc=color=brown:duration=16:seed=20 -filter_complex '[1:a]volume=.62,adelay=700:all=1[k];[2:a]volume=.48,adelay=1350:all=1[c];[3:a]asetrate=21000,aresample=44100,aecho=0.8:0.72:500:0.4,volume=0.32,adelay=7640:all=1[ch];[4:a]lowpass=f=480,volume=0.11,afade=t=in:d=2,afade=t=out:st=13:d=3[wind];[wind][k][c][ch]amix=inputs=4:normalize=0,atrim=duration=16[a]' -map 0:v -map '[a]' -c:v libx264 -pix_fmt yuv420p -b:v 280k -b:a 56k -movflags +faststart "$out/Ending.mp4"
