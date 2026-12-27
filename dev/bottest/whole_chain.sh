#!/bin/bash
# whole_chain.sh (dev only): waits until nobody has been at the PC for 2 minutes, then the installed package: one screen for menus and scenes, split in play
cd "$(dirname "$0")"; export COOP8_PACK=1; P="python -I -X utf8"
$P -c "
import sys, os, time; sys.path.insert(0, os.getcwd())
import start_pair as sp
t = time.time()
while sp.idle_seconds() < 120:
    if time.time() - t > 3 * 3600: sys.exit(1)
    time.sleep(10)
print('idle', time.strftime('%H:%M:%S'))" || { echo "somebody was there for 3 hours: not run"; exit 1; }
$P split_pack.py start | tail -1
for p in ${1:-add pick question remove add}; do echo "== $p"; timeout 300 $P t_split_add.py $p; sleep 2; done
echo "== game"; timeout 700 $P t_split_game.py ${2:-new continue}
echo "== left"; timeout 400 $P t_split_add.py left
echo "== inplay"; timeout 500 $P t_split_add.py inplay
echo "== the other two modes"; $P -c "
import sys, os; sys.path.insert(0, os.getcwd())
import ch_start; print('menu', ch_start.menu('A'))"
timeout 300 $P t_split_add.py add; timeout 700 $P t_split_game.py merc rose
