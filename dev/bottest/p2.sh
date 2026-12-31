#!/bin/bash
# p2.sh <command...> (dev only): the command with the second pair of test games (copies 3 and 4) as A and B
cd "$(dirname "$0")"; export COOP8_PAIR2=1; exec "$@"
