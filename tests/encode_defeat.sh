#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
ffmpeg -v error -y -framerate 30 -i "$1/%03d.png" -f lavfi -i anoisesrc=color=brown:duration=8:seed=72 -i sfx/domino_1.ogg -filter_complex '[1:a]highpass=f=92,lowpass=f=720,volume=0.19,afade=t=in:d=1,afade=t=out:st=2.6:d=1[wind];[2:a]asetrate=35000,aresample=44100,volume=0.6,adelay=7430:all=1[low];[wind][low]amix=inputs=2:normalize=0,afade=t=out:st=7:d=1[a]' -map 0:v -map '[a]' -c:v libx264 -b:v 288k -b:a 48k -movflags +faststart -pix_fmt yuv420p "$2"
