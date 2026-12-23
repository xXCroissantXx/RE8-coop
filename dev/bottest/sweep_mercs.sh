# The Mercenaries, whole stages one after another by two games (dev only; in memory only, the bots' save guard on):
#   bash sweep_mercs.sh <results folder> <stage 0-11> [more stages]
cd "$(dirname "$0")"; out="$1"; shift; mkdir -p "$out"; fresh=1
for n in "$@"; do
  if [ $fresh = 1 ]; then bash fresh.sh | tail -1; timeout 150 python -I -u t_mercs_start.py "$n" > "$out/start_$n.txt" 2>&1; echo "$n start: $(tail -1 "$out/start_$n.txt" | cut -c1-140)"; a=""
  else a="--stage $n"; fi
  timeout 300 python -I -u t_mercs_whole.py AB $a > "$out/stage_$n.txt" 2>&1
  l="$(tail -1 "$out/stage_$n.txt" | cut -c1-160)"; echo "$(date +%T) $n: $l ($(grep -c ^PASS "$out/stage_$n.txt") pass, $(grep -c ^FAIL "$out/stage_$n.txt") fail)"
  case "$l" in *PASS*) fresh=0;; *) fresh=1;; esac
done
