#!/bin/bash
# fort_all.sh <folder> [step parts...] (dev; e.g. x 500 fight under: walked by the story's triggers to that step first): the stronghold from fresh games to its end, both players (~9 min); every part's output in the folder
D=$1; TO=${2:-200}; shift; [ $# -gt 0 ] && shift; T="${*:-gate door hall fight zipline under}"; mkdir -p "$D"; P="python -I -u -X utf8"
bash fresh.sh > "$D/00_fresh.txt" 2>&1
$P main_pair.py Chapter2_6 > "$D/01_pair.txt" 2>&1
$P sh_hub.py 1100 > "$D/02_hub.txt" 2>&1
for c in A B; do $P v8bots.py lua $c "return B.warp(31.6,-30.7,66.6)" >/dev/null; done; sleep 6
$P v8bots.py lua A "sdk.get_managed_singleton('app.LevelFlowManager'):call('sendNextNode', 'c02_6_SideAdvBranchCastle') return 1" >/dev/null; sleep 3
QUICK=1 timeout 240 $P route_walk.py 20 --only c02_6_SideAdvBranchCastle --stop-at c02_6_SideAdvBranchCastle=$TO --no-push-in-scene > "$D/03_walk.txt" 2>&1
for t in $T; do timeout 170 $P t_fort.py $t > "$D/$t.txt" 2>&1; done
timeout 170 $P fort_urias.py > "$D/urias.txt" 2>&1
timeout 170 $P t_fort.py out > "$D/out.txt" 2>&1
grep -h "^FORT\|^URIAS" "$D"/*.txt; grep -h "^FAIL\|Traceback" "$D"/*.txt | cut -c1-300
for d in 2 ""; do grep -i "rror" /c/RE8-coop-test$d/re2_framework_log.txt | grep -i "coop8\|script" | cut -c12-200 | sort -u | tail -5; done; ls -la --time-style=+%F_%T /c/RE8-coop-test*/reframework_crash.dmp | cut -c20-
