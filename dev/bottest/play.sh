#!/bin/bash
# play.sh <chapter> <max steps> <out name> (dev only): fresh games, the chapter's start, played by the player bots (play_walk.py) -> results/play/<out>.txt, both logs kept
cd "$(dirname "$0")"; mkdir -p results/play; O=results/play/$3; date +%T > $O.txt
bash fresh.sh | tail -1 >> $O.txt; python -I -u -X utf8 main_pair.py "$1" 2>&1 | tail -2 | cut -c1-200 >> $O.txt
timeout ${T:-1500} python -I -u -X utf8 play_walk.py "$2" >> $O.txt 2>&1
[ -n "$COOP8_PAIR2" ] && L="3 4" || L="2 1"; for g in $L; do d=/c/RE8-coop-test$g; [ "$g" = 1 ] && d=/c/RE8-coop-test; cp $d/re2_framework_log.txt $O.log$g.txt; done
date +%T >> $O.txt; echo PLAY-DONE >> $O.txt; tail -12 $O.txt | cut -c1-300
