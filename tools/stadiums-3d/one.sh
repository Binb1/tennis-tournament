#!/bin/sh
# one.sh name picture [samples] [out]: one picture of one stadium, 3200 wide, in masters/<name>-<picture>.png
# picture: live-full, live-up, map, day-full, day-up. WIDE=1600: smaller. PART="x y w h" (numbers of a picture 1600 wide): only that piece.
cd "$(dirname "$0")"; n=$1; p=$2; s=${3:-384}; o=${4:-masters/$n-$p.png}; w=${WIDE:-3200}; py="${PYTHON:-python3} -B"
mkdir -p masters work $n/work
case $p in map) l=live q=map;; *) l=${p%-*} q=${p#*-};; esac
f=$n/work/$n-$l-$q; log=work/log-$n-$p.txt
case $n in
  laver) f=$n/work/laver-ao-$l-$q; $py hd.py $n laver.py ao $l $w $s $q > $log 2>&1;;
  chatrier|montecarlo|rome) $py hd.py $n $n.py $q $l $w $s > $log 2>&1;;
  *) $py hd.py $n $n.py $l $w $s $q > $log 2>&1;;
esac
grep -E "Error|line [0-9]|rendered|word|map:" $log
if [ $q = map ]; then $py -c "import sys; from PIL import Image; Image.open(sys.argv[1]).save(sys.argv[2])" $f.webp $o; else cp $f.png $o; fi
