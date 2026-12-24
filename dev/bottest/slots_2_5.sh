#!/bin/bash
# slots_2_5.sh (dev only): every place in the factory that takes an item, used by one of two linked players (~7 min): results/soft/run/e_*.txt
cd "$(dirname "$0")"; O=results/soft/run; mkdir -p $O
grep -q "in:st" results/soft/kinds_Chapter2_5.txt || timeout 200 python -I -u slot_list.py B Chapter2_5 "^st15_" | grep "^=="
[ "$1" = again ] || python -I -u main_pair.py Chapter2_5 -242.8 -110.4 211.0 2>&1 | tail -1
python -I reload.py AB gimmicks hostworld | tail -1
t() { n=$1; shift; timeout 110 python -I -u t_slot.py "$@" > $O/e_$n.txt 2>&1; echo "$n: $(tail -1 $O/e_$n.txt | cut -c1-200)"; grep "^FAIL" $O/e_$n.txt | cut -c1-260; }
t mold1 "^sm80_060_MoldingMachine" -242.8 -110.4 211.0 room=auto on node=InteractCheck
t relief "^sm81_098_ReliefDoor" -244.8 -110.4 214.4 room=auto on first=B keeps
t gate1 "^sm80_277_Gate_00_KeyOpen@%-231" -231.2 -107.4 226.1 room=auto on
t gate2 "^sm80_277_Gate_00_KeyOpen@%-272" -272.3 -39.8 236.9 room=auto on first=B
t power "^sm80_253_PowerSupply" -259.8 -111.2 200.3 room=auto on node=InteractCheck2
t geek "^sm82_013_GimmikBoxBase_00_Geek" -243.1 -110.4 233.4 room=auto on first=B
