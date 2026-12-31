#!/bin/bash
# dolls.sh <puzzles...> (dev only): fresh games at Rose's House Beneviento, the blackout step by itself (blackout.sh), then the doll puzzles played by two (t_dolls.py)
cd "$(dirname "$0")"; bash blackout.sh 210 34; O=results/play/dolls.txt; tail -4 results/play/blackout.txt > $O
for c in A B; do timeout 15 python -I -X utf8 v8bots.py lua $c "local f=sdk.get_managed_singleton('app.FadeManager') f:call('requestFadeIn',tostring(f:call('getLastRequestedFadeOutLabel'))) return 1"; timeout 15 python -I -X utf8 pb.py load $c; done > /dev/null 2>&1; sleep 4
for p in "$@"; do timeout 260 python -I -u -X utf8 t_dolls.py $p; done >> $O 2>&1; echo DOLLS-DONE
