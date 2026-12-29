#!/bin/bash
# dstorm.sh <folder> <mode: "" | wrong> <seeds...> (dev): t_doll_storm.py on fresh games, logs kept
cd "$(dirname "$0")"; D="$1"; M="$2"; shift 2; mkdir -p "$D"
for i in "$@"; do { bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_2_5 | tail -1; timeout 300 python -I -X utf8 -u t_doll_storm.py $i $M; } > "$D/r$i.txt" 2>&1
  for d in "" 2; do cp "/c/RE8-coop-test$d/re2_framework_log.txt" "$D/log$i-test$d.txt"; done; echo "$i $(tail -1 "$D/r$i.txt")" >> "$D/summary.txt"; done; cat "$D/summary.txt"
