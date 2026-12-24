#!/bin/bash
# slots_2_3.sh (dev only): every place in Beneviento's house that takes an item, used by one of two linked players (~5 min): results/soft/run/b_*.txt
cd "$(dirname "$0")"; O=results/soft/run; mkdir -p $O
python -I -u main_pair.py Chapter2_3 -286.0 -23.0 2.0 2>&1 | tail -1
python -I reload.py AB gimmicks | tail -1
t() { n=$1; shift; timeout 100 python -I -u t_slot.py "$@" > $O/b_$n.txt 2>&1; echo "$n: $(tail -1 $O/b_$n.txt)"; grep "^FAIL" $O/b_$n.txt | cut -c1-230; }
t fuse "^InteractFuseSet" -284.5 -23.0 -4.0 "room=^st14_0" on node=FuseSetInteractStart
t board "^InteractOpenSwitchBoard" -284.5 -23.0 -4.0 on node=InteractCheck first=B
t projector "^st04_ProjectorPuzzle" -285.8 -23.0 1.3
t crestdoor "^CrestItemUse" -318.0 -23.0 -2.5 first=B
t musicbox "^sm80_152_MusicBox" -299.1 -23.0 -7.8
t duct "^sm80_149_Duct" -291.3 -23.0 4.1 first=B keeps
t corpse "^ChestInteract" -310.5 -23.0 9.4 keeps
t wash "^sm80_159_WashStand" -304.5 -23.0 10.6 first=B
