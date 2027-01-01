#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
d=6
case "$3" in
pond) a=enemy_crack; b=water; x=1500; y=2010;;
elec) a=water; b=elec; x=440; y=4033;;
lava) a=enemy_crack; b=fire; x=1250; y=2800;;
mix) a=fire; b=boss_impact; x=255; y=4567; d=8;;
*) exit 1;;
esac
ffmpeg -v error -y -framerate 30 -i "$1/%03d.png" -stream_loop -1 -i "sfx/room_$3.ogg" -i "sfx/$a.ogg" -i "sfx/$b.ogg" -filter_complex "[1:a]volume=.46,atrim=duration=$d[room];[2:a]asetrate=28000,aresample=44100,volume=.55,adelay=$x:all=1[one];[3:a]asetrate=26000,aresample=44100,aecho=0.8:0.8:220|495:0.48|0.25,volume=.61,adelay=$y:all=1[two];[room][one][two]amix=inputs=3:normalize=0,atrim=duration=$d,afade=t=out:st=$((d-1)):d=1[a]" -map 0:v -map '[a]' -c:v libx264 -pix_fmt yuv420p -crf 20 -ar 44100 -c:a aac -b:a 80k -movflags +faststart "$2"
if [[ $3 == mix ]]; then
    ffmpeg -v error -y -i "$2" -i sfx/stage_thud.ogg -i sfx/crown_resolve.ogg -f lavfi -i anoisesrc=color=brown:duration=1.38:seed=7 -filter_complex '
    [1:a]asetrate=27000,aresample=44100,asplit=2[t1][t2];
    [t1]aecho=0.8:0.8:270|535|801|1068|1334|1600:0.8|0.75|0.64|0.6|0.45|0.37,volume=.33,adelay=520:all=1[path];
    [t2]volume=.7,adelay=4567:all=1[slam];
    [2:a]asetrate=29000,aresample=44100,volume=.24,adelay=5390:all=1[crown];
    [3:a]lowpass=f=410,afade=in:d=1.35,volume=.52,adelay=3190:all=1[rush];
    [0:a][path][slam][crown][rush]amix=inputs=5:normalize=0,alimiter=limit=.94:level=false,afade=out:st=7.28:d=0.72,atrim=duration=8[a]' -map 0:v -map '[a]' -c:v copy -c:a aac -b:a 96k -ar 44100 -movflags +faststart "$2.new.mp4"
    mv "$2.new.mp4" "$2"
fi
if [[ $3 == elec || $3 == lava ]]; then
    delay=4050
    [[ $3 == lava ]] && delay=2110
    ffmpeg -v error -y -i "$2" -i sfx/stage_thud.ogg -f lavfi -i anoisesrc=color=brown:seed=451:d=6 -filter_complex "
    [0:a]volume=.74[base];
    [1:a]asetrate=27500,aresample=44100,lowpass=f=680,aecho=.8:.74:240|553:.42|.21,volume=.78,adelay=$delay:all=1[hit];
    [2:a]highpass=f=42,lowpass=f=175,volume=1.1,afade=in:d=2.2[air];
    [base][hit][air]amix=inputs=3:normalize=0,alimiter=limit=.91:level=false,afade=out:st=5.35:d=0.65,atrim=duration=6[a]" -map 0:v -map '[a]' -c:v copy -c:a aac -b:a 112k -movflags +faststart "$2.new.mp4"
    mv "$2.new.mp4" "$2"
fi
