#!/bin/bash
# full_chain.sh (dev only, nobody at the PC): the installed package with player 1's game in full screen, as on the owner's PC: split, killed while split, back
cd "$(dirname "$0")"; export COOP8_PACK=1; P="python -I -X utf8"
stop() { powershell -NoProfile -Command "Get-Process re8 -ErrorAction SilentlyContinue | ? { \$_.Path -like 'C:\\RE8-split-test\\*' } | Stop-Process -Force"; sleep 5; }
stop; $P split_pack.py ini FullScreen 180; $P split_pack.py start | tail -1
for p in add remove add kill; do echo "== $p"; timeout 300 $P t_split_add.py $p; sleep 2; done
echo "== again"; $P split_pack.py start | tail -1; $P t_split_add.py again
