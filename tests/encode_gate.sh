#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
ffmpeg -v error -y -framerate 30 -i "$1/%03d.png" -i sfx/enemy_crack.ogg -i sfx/door.ogg -i sfx/boss_impact.ogg -f lavfi -i anoisesrc=color=brown:duration=5:seed=60 -filter_complex '[1:a]aecho=0.8:0.8:200|480:0.53|0.3,volume=.46,adelay=110:all=1[c];[2:a]asetrate=26000,aresample=44100,volume=.51,adelay=2010:all=1[d];[3:a]asetrate=36000,aresample=44100,volume=.74,adelay=3566:all=1[b];[4:a]lowpass=f=360,volume=.22[w];[c][d][b][w]amix=inputs=4:normalize=0,atrim=duration=5,afade=t=out:st=4.3:d=0.7[a]' -map 0:v -map '[a]' -c:v libx264 -pix_fmt yuv420p -b:v 300k -c:a aac -b:a 64k -movflags +faststart "$2"
