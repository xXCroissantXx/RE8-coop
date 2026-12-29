#!/bin/bash
# lift_repeat.sh <out folder> <rounds> (dev only): the ride one after the other, as in the runs of 2026-12-28 12:45 where the friend's car stood still; logs and both games' state kept
cd "$(dirname "$0")"; mkdir -p "$1"
for i in $(seq 1 $2); do for r in "bene;-241.7,-35.9,44.2;To2F;Chapter2_3" "res;-6.5,-45.3,240.0;ToB1F;Chapter2_4"; do IFS=';' read -r n p b to <<< "$r"; f="$1/$n$i"
    { bash fresh.sh | tail -1; timeout 200 python -I -X utf8 main_pair.py Chapter2_6 | tail -1 | cut -c1-100; python -I -X utf8 v8bots.py lua B "return B.warp(${p%%,*}, $(echo $p | cut -d, -f2) + 0.2, ${p##*,})"; sleep 7; python -I -X utf8 v8bots.py lua B "@snip/_lift_buttons.lua" | head -2
      timeout 330 python -I -X utf8 -u t_lift_area.py $p $b $to after; for k in A B A B; do python -I -X utf8 v8bots.py lua $k "@snip/_still.lua"; sleep 1; done; } > "$f.txt" 2>&1
    cp /c/RE8-coop-test/re2_framework_log.txt "$f.B.log"; cp /c/RE8-coop-test2/re2_framework_log.txt "$f.A.log"
    echo "$(date +%T) $n$i: $(grep '^LIFT_AREA' "$f.txt") $(grep '^FAIL' "$f.txt" | cut -c1-160 | tr '\n' '|')" >> "$1/repeat.txt"; done; done
