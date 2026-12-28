#!/bin/bash
# walk_main.sh (dev only): two linked games walk whole chapters of the main story, step by step (route_walk.py; ~10 min a chapter):
#   bash walk_main.sh Chapter2_3 Chapter2_4 ...     -> results/soft/walk_<chapter>.txt; WALK_TIME=2400: seconds a chapter; WALK_ARGS=--no-push-in-scene: long scenes play out
# WALK_OUT=<folder>, WALK_FRESH=1 (fresh.sh before each: a game still at the last walk's end pulls the other one there)
cd "$(dirname "$0")"; O=${WALK_OUT:-results/soft}; mkdir -p "$O"
for ch in "$@"; do
  [ -n "$WALK_FRESH" ] && bash fresh.sh | tail -1
  python -I -u main_pair.py $ch 2>&1 | tail -1
  QUICK=1 timeout ${WALK_TIME:-1200} python -I -u -X utf8 route_walk.py 70 $WALK_ARGS > $O/walk_$ch.txt 2>&1
  echo "$ch: $(grep -c '^== ' $O/walk_$ch.txt) steps; $(tail -1 $O/walk_$ch.txt | cut -c1-600)"
  [ "$(tasklist //FI 'IMAGENAME eq re8.exe' //NH | grep -c re8.exe)" -ge 2 ] || { echo "a game is gone after $ch"; ls -la --time-style=+%H:%M /c/RE8-coop-test*/reframework_crash.dmp; bash fresh.sh | tail -2; }
done
