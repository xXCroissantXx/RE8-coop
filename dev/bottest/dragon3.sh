#!/bin/bash
# dragon3.sh <out file>: three fresh games, A and B through the castle to Lady Dimitrescu's last form, C drops in, the hits of all three (~15 min)
cd "$(dirname "$0")"; export COOP8_THREE=1 COOP8_HOST_B=1; O=$1
{ python -I start_pair.py --down | tail -1
for c in A B C; do python -I title_only.py $c | tail -1; done
timeout 900 python -I -X utf8 -u dragon.py watch
timeout 400 python -I -X utf8 -u t_dragon_three.py && WHO=ABC timeout 560 python -I -X utf8 -u dragon_fight.py enter; python -I start_pair.py --down | tail -1; } > "$O" 2>&1
