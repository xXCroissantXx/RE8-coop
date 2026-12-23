# both games fresh from the main menu, Rose's castle up to a story step, then the walk (dev only): bash chain_castle.sh <node> [most steps]
cd "$(dirname "$0")"
date +%T; bash fresh.sh | tail -3; date +%T
python -I -u ch10_pair.py Chapter10_1; date +%T
python -I -u ff.py c10_1_Main "$1"; date +%T
SKIP=1 QUICK=1 python -I -u route_walk.py ${2:-60}; date +%T
