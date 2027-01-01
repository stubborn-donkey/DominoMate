#!/usr/bin/env bash
# INTRO_DIR=/tmp/revolt godot --resolution 480x270 --fixed-fps 30 -s tests/two_crowns.gd -- --test-mode --revolt
set -eu
cd "$(dirname "$0")/.."
ffmpeg -v error -y -framerate 30 -i "$1/%03d.png" \
 -f lavfi -i anoisesrc=color=brown:duration=15.8:seed=26 \
 -i sfx/boss_impact.ogg -i sfx/enemy_crack.ogg -i sfx/elec.ogg -i sfx/stage_thud.ogg \
 -filter_complex '
 [1:a]highpass=f=48,lowpass=f=320,volume=0.24,afade=t=in:d=3.75[air];
 [2:a]asetrate=29000,aresample=44100,volume=0.5,adelay=4255:all=1[hit];
 [3:a]asetrate=23000,aresample=44100,aecho=0.8:0.8:310|650|960:0.7|0.52|0.33,volume=0.68,adelay=4670:all=1[split];
 [4:a]asetrate=16000,aresample=44100,aecho=0.8:0.7:360|760:0.64|0.44,volume=0.34,adelay=6430:all=1[arc];
 [5:a]aecho=0.8:0.8:866|1733|2600|3466|4333:0.9|0.84|0.8|0.74|0.68,volume=0.56,adelay=10567:all=1[steps];
 [3:a]asplit=2[d0][d1];
 [d0]volume=.44,adelay=11400:all=1[d3];
 [d1]asetrate=38000,aresample=44100,volume=.5,adelay=13400:all=1[d4];
 [air][hit][split][arc][steps][d3][d4]amix=inputs=7:normalize=0,alimiter=limit=0.86:level=false,atrim=duration=15.8,afade=t=out:st=15.175:d=0.625[m]' \
 -map 0:v -map '[m]' -c:v libx264 -b:v 350k -b:a 64k -pix_fmt yuv420p -movflags +faststart "$2"
