#!/bin/bash
# dolls_rec.sh <folder> <rounds> (dev): t_rose_dolls.py recorded, a varying delay before each move, on fresh games; stops at the first failed move, logs kept
cd "$(dirname "$0")"; D="$1"; mkdir -p "$D"
for i in $(seq 1 "$2"); do { bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_2_5 | tail -1; timeout 400 python -I -X utf8 -u t_rose_dolls.py rec; } > "$D/r$i.txt" 2>&1
  for d in "" 2; do cp "/c/RE8-coop-test$d/re2_framework_log.txt" "$D/log$i-test$d.txt"; done; echo "$i $(tail -1 "$D/r$i.txt")" >> "$D/summary.txt"
  grep -q "^FAIL" "$D/r$i.txt" && break; done; cat "$D/summary.txt"; ls results/rec18_dolls* 2>/dev/null
