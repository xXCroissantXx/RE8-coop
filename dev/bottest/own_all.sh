#!/bin/bash
# own_all.sh (dev only): collision, own supplies and drawers on fresh games (~5 min): results/soft/{press,own_items,drawer_ammo,drawer_open}.txt
cd "$(dirname "$0")"
bash suite_setup.sh | tail -2 | cut -c1-120
for t in drawer_open own_items drawer_ammo press; do      # (drawers first: a far warp leaves their house unloaded)
  timeout 200 python -I -X utf8 -u t_$t.py > results/soft/$t.txt 2>&1; echo "== $t"; grep "PASS\|FAIL\|Traceback\|Error\|/[0-9]" results/soft/$t.txt | cut -c1-200 | tail -14; done
