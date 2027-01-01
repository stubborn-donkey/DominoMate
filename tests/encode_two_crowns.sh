#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
INTRO_DIR=${1:?Godot PNG directory}
ffmpeg -v error -y -framerate 30 \
    -i "$INTRO_DIR/%03d.png" \
    -i sfx/door.ogg -f lavfi \
    -i anoisesrc=color=brown:duration=7:seed=23 \
    -i sfx/ting.ogg \
    -i sfx/stage_thud.ogg \
    -filter_complex '[1:a]asetrate=26500,aresample=44100,adelay=260:all=1,volume=0.65[d];[2:a]highpass=f=65,lowpass=f=320,afade=t=in:d=4.8,afade=t=out:st=5.5:d=1.5,adelay=6500:all=1,volume=0.22[b];[3:a]asetrate=12500,aresample=44100,aecho=0.8:0.68:420:0.46,volume=0.54[t];[4:a]adelay=2070:all=1,volume=0.15[h];[d][b][t][h]amix=inputs=4:normalize=0,apad,atrim=duration=13.5,afade=t=out:st=13.05:d=0.45[m]' \
    -map 0:v \
    -map '[m]' -c:v libx264 -crf 23 -b:a 64k -preset slow -pix_fmt yuv420p -movflags +faststart "${2:-/tmp/TwoCrowns.mp4}"
