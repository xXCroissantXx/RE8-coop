#!/bin/bash
# boss_paused.sh <folder> [chapter:minutes ...] (dev only): chapter by chapter with the guest's game counted as paused all the time: every boss and enemy still comes out? (as Miranda didn't, 2026-12-30)
O=$1; shift; mkdir -p "$O"; cd "$(dirname "$0")"
for c in ${@:-Chapter3_2:7 Chapter2_7:7 Chapter3_1:9 Chapter2_4:9 Chapter2_3:9 slot4:14 Chapter10_1:9 Chapter10_3:7 Chapter10_4:7}; do n=${c%%:*}
  bash fresh.sh < /dev/null | tail -1 > "$O/$n.txt"; FULL= PAUSED=A timeout 1000 python -I -X utf8 -u t_boss_tour.py "$n" "${c##*:}" >> "$O/$n.txt" 2>&1 < /dev/null
  cp /c/RE8-coop-test2/re2_framework_log.txt "$O/$n.A.log"
  echo "$(date +%T) $n: $(grep "^FAIL\|bosses seen\|TTOUR\|Trace\|came out:" "$O/$n.txt" | cut -c1-230 | tr '\n' '|')" >> "$O/summary.txt"
done; echo PAUSED-DONE >> "$O/summary.txt"
