#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
# 18 s storm bed, muted wind at the loop seam and two distant rolls.
ffmpeg -v error -y -f lavfi -i anoisesrc=color=pink:seed=77:d=18:r=24000 -f lavfi -i anoisesrc=color=brown:seed=88:d=5:r=24000 -filter_complex '
[0:a]highpass=f=180,lowpass=f=1100,tremolo=f=0.18:d=0.61,volume=.43,afade=in:d=0.25,afade=out:st=17.72:d=0.28[wind];
[1:a]highpass=f=43,lowpass=f=196,tremolo=f=3.1:d=0.46,afade=in:d=0.17,afade=out:st=0.48:d=4.5,asplit=2[u][v];
[u]adelay=2950:all=1[a];[v]asetrate=19600,aresample=24000,volume=.64,adelay=10700:all=1[b];
[wind][a][b]amix=inputs=3:normalize=0,alimiter=limit=.87:level=false[out]' -map '[out]' -c:a libvorbis -q:a 4 sfx/room_elec.ogg
