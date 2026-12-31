#!/bin/bash
# exec_scene.sh <out folder> [late] (dev only): the scene into the Executioner's arena (c101e200) played to its end, not skipped (late: skipped 25 s in): is the arena's floor there?
cd "$(dirname "$0")"; R=$1; mkdir -p "$R"
W="env CH=Chapter10_1 SKIP=1 QUICK=1 timeout 900 python -I -u -X utf8 route_walk.py"
L() { python -I -X utf8 v8bots.py lua $1 "$2" < /dev/null | tail -n +2; }
bash fresh.sh < /dev/null | tail -1; python -I -u -X utf8 ch10_pair.py Chapter10_1 < /dev/null | tail -1
$W 120 --stop-at c10_1_Main=1800 > "$R/walk.txt" 2>&1 < /dev/null; tail -3 $R/walk.txt | cut -c1-160
for c in A B; do echo "1800 $c $(L $c @snip/env_state.lua)"; done
L A 'return SR and SR.send_next("c10_1_Main") or "no SR"'
t0=$(date +%s); for i in $(seq 40); do sleep 4; a=$(L A 'return tostring(coop8_event_running(os.clock())).." "..tostring((coop8_story_flows() or {}).c10_1_Main)'); b=$(L B 'return tostring(coop8_event_running(os.clock())).." "..tostring((coop8_story_flows() or {}).c10_1_Main)')
  echo "$(($(date +%s)-t0)) s A $a $(L A @snip/env_state.lua | cut -c1-150) | B $b $(L B @snip/env_state.lua | cut -c1-150)"
  [ "$2" = late ] && [ $i = 6 ] && L A "return tostring(coop8_skip_scene('bot'))"
  case "$a|$b" in *false*2100*"|"*false*2100*) break;; esac; done
sleep 12; for c in A B; do echo "== $c $(L $c @snip/env_state.lua)"; L $c @snip/_floor.lua | grep -v "pl3000\|SoundVis" | cut -c1-200 | head -8; python -I winshot.py $c $R/$c.png 0.6 > /dev/null; done
