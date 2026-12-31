#!/bin/bash
# exec_apart.sh <out folder> [skip] (dev only): the scene into the Executioner's arena with A standing in the main hall as a walking player does (its room loaded) and B still down in the
# prison: do both end on the arena's floor? skip: the scene skipped 3 s in. Then the fight.
cd "$(dirname "$0")"; R=$1; mkdir -p "$R"
W="env CH=Chapter10_1 SKIP=1 QUICK=1 timeout 900 python -I -u -X utf8 route_walk.py"
L() { python -I -X utf8 v8bots.py lua $1 "$2" < /dev/null | tail -n +2; }
room() { L $1 "GOROOM='$2' return 1" > /dev/null; L $1 @snip/_bossroom.lua; sleep 9; L $1 "return B.warp($3)" > /dev/null; sleep 3; L $1 "sdk.get_managed_singleton('app.EnvSceneManager'):call('endOverrideCurrentRoom') return 'let go'"; }
bash fresh.sh < /dev/null | tail -1; python -I -u -X utf8 ch10_pair.py Chapter10_1 < /dev/null | tail -1
$W 120 --stop-at c10_1_Main=1800 > "$R/walk.txt" 2>&1 < /dev/null; tail -3 $R/walk.txt | cut -c1-160
for c in A B; do L $c "coop8_config.follow2 = false return 1" > /dev/null; done
room B st21_064_PrisonA_In1B "-79.0,-11.7,-44.7"; room A st21_016_MainHall_In2F "-60.5,-8.4,-26.6"; sleep 3
for c in A B; do echo "1800 $c $(L $c @snip/env_state.lua)"; done
L A 'return SR and SR.send_next("c10_1_Main") or "no SR"'
S='return tostring(coop8_event_running(os.clock())).." "..tostring((coop8_story_flows() or {}).c10_1_Main)'
t0=$(date +%s); for i in $(seq 60); do sleep 3; a=$(L A "$S"); b=$(L B "$S")
  echo "$(($(date +%s)-t0)) s A $a $(L A @snip/env_state.lua | cut -c1-150) | B $b $(L B @snip/env_state.lua | cut -c1-150)"
  case $i in 4|7|10) for c in A B; do python -I winshot.py $c $R/s${i}_$c.png 0.6 > /dev/null; done;; esac
  [ "$2" = skip ] && [ $((i % 3)) = 1 ] && L A "return tostring(coop8_event_running(os.clock()) and coop8_skip_scene('bot'))"
  case "$a|$b" in false*2100*"|"false*2100*) n=$((n+1)); [ $n -ge 5 ] && break;; esac; done
for c in A B; do echo "== $c $(L $c @snip/env_state.lua)"; L $c @snip/_floor.lua | grep -v "pl3000\|SoundVis" | cut -c1-110 | sed -n 1,4p; python -I winshot.py $c $R/$c.png 0.6 > /dev/null; done
grep -a "coop8_areas\|coop8_story. scene\|far off" /c/RE8-coop-test/re2_framework_log.txt | tail -14 | cut -c12-200
RESUME=1 timeout 460 python -I -X utf8 -u t_exec_boss.py > $R/boss.txt 2>&1 < /dev/null; grep "PASS\|FAIL\|walk on" $R/boss.txt | cut -c1-200
