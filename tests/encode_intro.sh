#!/usr/bin/env bash
# tests/intro_reel.gd에서 촬영한 PNG 126장을 게임 효과음과 함께 인코딩
set -eu
cd "$(dirname "$0")/.."
frames=${1:?프레임 디렉터리를 지정하세요}
output=${2:-intro/intro.ogv}
inputs=()
filters=""
tracks=""
n=0
cue() {
    n=$((n+1))
    inputs+=(-i "sfx/$2.ogg")
    filters+="[$n:a]volume=$3,adelay=$1:all=1[a$n];"
    tracks+="[a$n]"
}
# 컷 직전부터 짧게 공기가 스치는 소리를 넣는다.
swoosh() {
    n=$((n+1))
    inputs+=(-f lavfi -i "anoisesrc=color=pink:duration=0.28:seed=$1")
    filters+="[$n:a]highpass=f=160,lowpass=f=$2,afade=t=in:d=0.18:curve=qua,afade=t=out:st=0.18:d=0.1,volume=0.52,adelay=$1:all=1[a$n];"
    tracks+="[a$n]"
}
cue 185 knock 0.65
swoosh 565 1050
cue 760 domino_1 0.82
swoosh 1100 1450
cue 1300 domino_3 0.84
cue 1800 domino_5 0.97
swoosh 2270 2150
cue 2500 box_thud 0.68
cue 2600 ting 0.36
swoosh 2800 1900
cue 3000 boss_impact 1.05
cue 3000 stage_thud 0.7
cue 3000 break_boss 0.68
cue 3200 ting 0.32
swoosh 3570 1600
filters+="$tracks amix=inputs=$n:normalize=0,alimiter=limit=0.92:level=false,apad,atrim=duration=4.2,afade=t=out:st=3.85:d=0.35[mix]"
ffmpeg -v error -y -framerate 30 -start_number 0 -i "$frames/%03d.png" "${inputs[@]}" \
    -filter_complex "$filters" -map 0:v -map '[mix]' -frames:v 126 -pix_fmt yuv420p \
    -c:v libtheora -q:v 9 -c:a libvorbis -q:a 5 -ar 44100 "$output"
ffmpeg -v error -y -i "$output" -frames:v 1 -update 1 "$(dirname "$output")/first.png"
