#!/bin/bash
# play_rose.sh <tag> <chapter>:<max steps> ... (dev only): play_all.sh for Shadows of Rose's chapters (ch10_pair.py starts them); lines in results/play/<tag>.txt
cd "$(dirname "$0")"; mkdir -p results/play; tag=$1; shift
for x in "$@"; do ch=${x%%:*}; n=${x##*:}; [ -e results/play/$tag.stop ] && break
    o=${tag}_${ch#Chapter}; O=results/play/$o; date +%T > $O.txt
    bash fresh.sh | tail -1 >> $O.txt; timeout 300 python -I -u -X utf8 ch10_pair.py "$ch" 2>&1 | tail -2 | cut -c1-200 >> $O.txt
    { echo "$ch"; timeout 60 python -I -X utf8 shelf_try.py A "" _area_switches.lua; } > results/soft/areas_$ch.txt 2>&1
    CH=$ch timeout ${T:-1500} python -I -u -X utf8 play_walk.py "$n" >> $O.txt 2>&1
    [ -n "$COOP8_PAIR2" ] && L="3 4" || L="2 1"; for g in $L; do d=/c/RE8-coop-test$g; [ "$g" = 1 ] && d=/c/RE8-coop-test; cp $d/re2_framework_log.txt $O.log$g.txt; done
    echo "$(date +%T) $ch: $(grep -c '\] USED' $O.txt) used, $(grep -c '\] DIFF' $O.txt) diff, $(grep -c '\] STUCK' $O.txt) stuck, $(grep -c '\] ODD' $O.txt) odd, $(grep -c '\] MISS' $O.txt) miss | $(tail -1 $O.txt | cut -c1-160)" >> results/play/$tag.txt
done
echo ALL-DONE >> results/play/$tag.txt
