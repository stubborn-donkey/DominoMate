#!/usr/bin/env bash
# tests/intro_reel.gd에서 촬영한 PNG 126장을 게임 효과음과 함께 인코딩
# 소리만 바꿀 때는 프레임 디렉터리 대신 기존 영상을 넣는다: bash tests/encode_intro.sh intro/intro.ogv /tmp/new.ogv
set -eu
cd "$(dirname "$0")/.."
frames=${1:?프레임 디렉터리나 기존 영상(.ogv)을 지정하세요}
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
cue 760 domino_1 0.49
cue 810 domino_2 0.52
swoosh 1100 1450
cue 1300 domino_3 0.50
cue 1360 box_thud 0.35
cue 1800 domino_5 0.58
cue 1820 stage_thud 0.44
swoosh 2160 880
swoosh 2270 2150
cue 2500 box_thud 0.68
swoosh 2800 1900
# '띵'은 킹과 부딪히는 순간(90번째 프레임 = 3초)에 한 번만 낸다.
cue 3000 ting 0.4
cue 3000 boss_impact 1.05
cue 3000 stage_thud 0.7
cue 3000 break_boss 0.68
swoosh 3570 1600
filters+="$tracks amix=inputs=$n:normalize=0,alimiter=limit=0.92:level=false,apad,atrim=duration=4.2,afade=t=out:st=3.85:d=0.35[mix]"
if [ -f "$frames" ]; then
    video=(-i "$frames")
    codec=(-c:v copy)   # 그림은 다시 압축하지 않고 그대로 옮긴다
else
    video=(-framerate 30 -start_number 0 -i "$frames/%03d.png")
    codec=(-frames:v 126 -pix_fmt yuv420p -c:v libtheora -q:v 9)
fi
ffmpeg -v error -y "${video[@]}" "${inputs[@]}" \
    -filter_complex "$filters" -map 0:v -map '[mix]' "${codec[@]}" \
    -c:a libvorbis -q:a 5 -ar 44100 "$output"
ffmpeg -v error -y -i "$output" -frames:v 1 -update 1 "$(dirname "$output")/first.png"
