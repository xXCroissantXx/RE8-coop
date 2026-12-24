#!/bin/bash
# dragon_run.sh <out name>: fresh games, the castle up to Lady Dimitrescu's last form, the fight to its end
O=results/bosses/$1.txt
bash fresh.sh > "$O" 2>&1
timeout 900 python -I -X utf8 -u dragon.py watch >> "$O" 2>&1
timeout 560 python -I -X utf8 -u dragon_fight.py enter >> "$O" 2>&1
