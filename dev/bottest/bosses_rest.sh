#!/bin/bash
# bosses_rest.sh (dev only): Miranda's end with the shot made, then the bosses not yet beaten by two players: results/bosses/<name>.txt
cd "$(dirname "$0")"; mkdir -p results/bosses
one(){ echo "== $1 $(date +%T)"; bash fresh.sh | tail -1 | cut -c1-100; FULL=1 timeout ${3:-900} python -I -X utf8 -u $2 > results/bosses/$1.txt 2>&1; grep "PASS\|FAIL\|Trace\|Error\|bosses seen" results/bosses/$1.txt | cut -c1-200; for g in 2 ""; do cp /c/RE8-coop-test$g/re2_framework_log.txt results/bosses/$1_log$g.txt; done; }
for n in "$@"; do case $n in
 miranda) one miranda_hit "t_miranda_end.py hit";;
 urias) one urias "t_phases.py armour";;
 angie) one angie "t_boss_tour.py Chapter2_3 12";;
 moreau) one moreau "t_boss_tour.py Chapter2_4 14" 1000;;
 castle) one castle "t_boss_tour.py slot4 20" 1400;;
 rose1) one rose1 "t_boss_tour.py Chapter10_1 12";;
 rose3) one rose3 "t_boss_tour.py Chapter10_3 10";;
 rose4) one rose4 "t_boss_tour.py Chapter10_4 10";;
esac; done
