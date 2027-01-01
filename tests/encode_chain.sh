#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
inputs=()
mix=""
out=""
n=0
cue() {
    n=$((n+1))
    inputs+=(-i "sfx/$2.ogg")
    mix+="[$n:a]volume=$3,adelay=$1:all=1[c$n];"
    out+="[c$n]"
}
cue 1833 knock 0.85
cue 2280 domino_1 0.3
cue 4633 domino_1 0.48
cue 5067 domino_2 0.58
cue 5467 domino_3 0.68
cue 5833 domino_4 0.75
cue 6167 enemy_hit 0.87
cue 6460 enemy_crack 0.72
cue 7267 break_pawn 0.98
cue 7267 stage_thud 0.7
cue 7680 ting 0.58
cue 8200 crown_resolve 0.38
ffmpeg -v error -y -framerate 30 -i "$1/%03d.png" "${inputs[@]}" \
    -filter_complex "$mix$out amix=inputs=$n:normalize=0,alimiter=limit=0.89:level=false,apad,atrim=duration=10,afade=t=out:st=9.5:d=0.5[a]" \
    -map 0:v -map '[a]' -c:v libx264 -b:v 350k -b:a 64k -movflags +faststart -pix_fmt yuv420p "$2"
