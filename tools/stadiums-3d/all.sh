#!/bin/sh
# all.sh picture [names]: the same picture of all the stadiums, one after the other. picture: live-full, live-up, map, day-full, day-up
cd "$(dirname "$0")"; p=$1; shift
for n in ${@:-laver chatrier centre ashe indianwells miami montecarlo madrid rome canada cincinnati shanghai paris}; do t=$(date +%s); ./one.sh $n $p; echo "$n $p $(($(date +%s) - t)) s"; done; echo finished $p
