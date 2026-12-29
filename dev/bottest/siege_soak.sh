#!/bin/bash
# siege_soak.sh <folder> <rounds> [minutes a round] (dev): t_siege_soak.py again and again, each time with fresh games; logs and dumps of every round kept
cd "$(dirname "$0")"; mkdir -p "$1"; touch "$1/.start"
for i in $(seq 1 "$2"); do
  { bash fresh.sh | tail -1; python -I -u main_pair.py Chapter2_1 2>&1 | tail -1
    QUICK=1 timeout 700 python -I -u -X utf8 route_walk.py 24 --stop-at c02_1_BarnMain=400 2>&1 | grep "STOP\|^== " | cut -c1-120 | tail -3
    timeout 1500 python -I -X utf8 -u t_siege_soak.py "$1" $i ${3:-5}; } > "$1/r$i.txt" 2>&1
  for d in "" 2; do cp "/c/RE8-coop-test$d/re2_framework_log.txt" "$1/log$i-test$d.txt"
    D="/c/RE8-coop-test$d/reframework_crash.dmp"; [ "$D" -nt "$1/.start" ] && cp "$D" "$1/crash$i-test$d.dmp"; done; touch "$1/.start"
  echo "$(date +%T) $i: $(tail -4 "$1/r$i.txt" | tr '\n' '|')" | tee -a "$1/summary.txt"
done
