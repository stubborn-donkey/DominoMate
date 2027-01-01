#!/usr/bin/env bash
# Input directory contains the seven reviewed MP4s. Render localized captions at runtime.
set -eu
cd "$(dirname "$0")/.."
mkdir -p intro/films
for film in first normal pond elec lava mix ending; do
    filter="drawbox=x=0:y=237:w=480:h=33:c=black:t=fill"
    if [[ $film == first ]]; then
        filter+=",drawbox=x=0:y=0:w=480:h=270:c=black:t=fill:enable='gte(n,1008)'"
    fi
    ffmpeg -v error -y -i "$1/$film.mp4" -vf "$filter" -pix_fmt yuv420p -c:v libtheora -q:v 5 -c:a libvorbis -q:a 3 -ar 44100 "intro/films/$film.ogv"
done
