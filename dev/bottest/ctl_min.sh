#!/bin/bash
# ctl_min.sh (dev): the minimise test, then the doll storm on the released coop8_enemies.lua and on the present one, the same seeds
cd "$(dirname "$0")"; E=../../reframework/autorun/coop8_enemies.lua; K=results/enemies_new.lua
cmp "$E" "$K" || { echo "the kept copy differs, stopping"; exit 1; }
{ bash fresh.sh | tail -1; python -I tps_continue.py A 3 | tail -1; python -I load_slot.py B 3 | tail -1; timeout 90 python -I -X utf8 -u t_minimize.py; } > results/minimize_1229.txt 2>&1
tail -1 results/minimize_1229.txt
trap 'cp "$K" "$E"' EXIT
git -C ../.. show HEAD:reframework/autorun/coop8_enemies.lua > "$E"; echo "== released script"
bash dstorm.sh results/dcmp_old wrong 11 12 13 14 15 16
bash dstorm.sh results/dcmp_oldb "" 11 12 13
cp "$K" "$E"; cmp "$E" "$K" && echo "== present script back"
bash dstorm.sh results/dcmp_new wrong 11 12 13 14 15 16
bash dstorm.sh results/dcmp_newb "" 11 12 13
python -I start_pair.py --down | tail -1
