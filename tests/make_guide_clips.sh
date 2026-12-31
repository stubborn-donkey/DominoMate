#!/bin/bash
# 가이드 예시 장면 다시 찍기: tests/make_guide_clips.sh fire water ...
# 끝나면 나오는 FRAMES 숫자를 guide_book.gd 의 FRAMES 에 적고, godot --headless --import 를 한 번 돌림
cd "$(dirname "$0")/.." || exit 1
export XDG_DATA_HOME=$(mktemp -d)
for c in "$@"; do
  timeout 100 xvfb-run -a "${GODOT:-godot}" --rendering-driver opengl3 --audio-driver Dummy --resolution 480x270 --fixed-fps 30 \
    -- --test-mode --lang=ko --clip=$c --clip-out="$PWD/art/guide/$c.png" 2>&1 | grep -E "FRAMES|SCRIPT ERROR|Parse Error"
done
