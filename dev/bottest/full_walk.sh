#!/bin/bash
# full_walk.sh <new results folder> [main] [rose] (dev only): the whole main story, then Shadows of Rose, walked by two linked games on this code, each chapter
# from fresh games (~3-4 h). Scenes play out in full (a story step pushed in the middle of one hung a game, 2026-12-24).
cd "$(dirname "$0")"; O=$1; shift; mkdir -p "$O"; W="${*:-main rose}"
if [[ " $W " == *" main "* ]]; then
  WALK_OUT="$O" WALK_FRESH=1 WALK_TIME=2400 WALK_ARGS=--no-push-in-scene SCENE_WAIT=300 \
    bash walk_main.sh Chapter1 Chapter2_1 Chapter2_2 Chapter2_6 Chapter2_3 Chapter2_4 Chapter2_5 Chapter2_7 Chapter3_1 Chapter3_2 > "$O/main.txt" 2>&1
fi
if [[ " $W " == *" rose "* ]]; then
  bash sweep_rose.sh "$O/rose" 70 Chapter10_1 Chapter10_2_1 Chapter10_2_2 Chapter10_2_3 Chapter10_2_4 Chapter10_2_5 Chapter10_3 Chapter10_4 > "$O/rose.txt" 2>&1
fi
python -I start_pair.py --down | tail -1
cut -c1-400 "$O"/main.txt "$O"/rose.txt 2>/dev/null
grep -lE "coop8_\w+\] .*rror|attempt to" /c/RE8-coop-test/re2_framework_log.txt /c/RE8-coop-test2/re2_framework_log.txt
