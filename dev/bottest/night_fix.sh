#!/bin/bash
# night_fix.sh <folder> (dev): after a change to coop8_enemies.lua: both suites, the doll (ordinary and stormed, same seeds as dcmp_*), four players' three, the logs' double words
cd "$(dirname "$0")"; O="$1"; mkdir -p "$O"
for c in A B; do bash suite_setup.sh > "$O/setup_$c.txt" 2>&1; python -I -u run_tests.py $c > "$O/suite_$c.txt" 2>&1; for d in "" 2; do cp "/c/RE8-coop-test$d/re2_framework_log.txt" "$O/suite_$c-test$d.txt"; done; grep "^FAIL\|TIMEOUT\|^== " "$O/suite_$c.txt" | tail -8; done
bash dstorm.sh "$O/storm" "" 11 12 13 1 3 6 8; bash dstorm.sh "$O/wrong" wrong 11 12 13
for i in 1 2 3 4; do { bash fresh.sh | tail -1; timeout 200 python -I -u ch10_pair.py Chapter10_2_5 | tail -1; timeout 400 python -I -X utf8 -u t_rose_dolls.py; } > "$O/dolls_$i.txt" 2>&1; for d in "" 2; do cp "/c/RE8-coop-test$d/re2_framework_log.txt" "$O/storm/logd$i-test$d.txt"; done; echo "dolls $i $(tail -1 "$O/dolls_$i.txt")"; done
python -I -X utf8 doll_words.py "$O/storm/log*" "$O/wrong/log*"
export COOP8_THREE=1; { bash three.sh | tail -2; timeout 400 python -I -X utf8 -u t_three.py; timeout 300 python -I -X utf8 -u t_three_fight.py; python -I start_pair.py --down | tail -1; } > "$O/three.txt" 2>&1; grep "^FAIL\|^== \|unchanged" "$O/three.txt"
