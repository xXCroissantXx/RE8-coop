#!/bin/bash
# keydoors.sh (dev only): the doors with a key outside the castle, used by one of two linked players (~5 min): results/soft/run/k_*.txt
cd "$(dirname "$0")"; O=results/soft/run
k() { n=$1; shift; timeout 110 python -I -u t_keydoors.py "$@" > $O/k_$n.txt 2>&1; echo "$n: $(tail -1 $O/k_$n.txt | cut -c1-160)"; grep "^FAIL\|handle\|rror" $O/k_$n.txt | cut -c1-330; }
[ "$1" = here ] || python -I -u main_pair.py Chapter2_6 20.6 -42.3 145.4 2>&1 | tail -1
k music "^ItemUseCheck@20" 20.6 -42.3 145.4 1233743624 on first=B
k luiza "^ItemUseCheck@28" 28.8 -32.3 66.0 847933194 on
k church "^ItemUseCheck@40" 40.6 -32.5 82.0 418018598 on first=B
[ "$1" = here ] && exit
python -I -u main_pair.py Chapter2_4 -9.0 -70.0 260.1 2>&1 | tail -1
k iron "^ItemUseCheck@%-9" -9.0 -70.0 260.1 847933194 on
