# four_mercs.sh (2026-12-23): The Mercenaries by four from fresh games, with the PC's memory written down beside it
cd "$(dirname "$0")"; export COOP8_FOUR=1
rm -f results/four_mem.stop results/four_mem.txt
powershell -NoProfile -ExecutionPolicy Bypass -File memlog.ps1 -Out results/four_mem.txt -Stop results/four_mem.stop &
bash four_menu.sh; timeout 420 python -I -u t_mercs_three.py "$@"
touch results/four_mem.stop; wait
