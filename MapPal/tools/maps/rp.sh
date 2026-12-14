# rp.sh name spawns cell cuts pages "fdid cx cy cz yaw" [extra env already exported]
D=$HOME/mnt/Data; C=$D/config/c9/2e/c92e92629e8cc3b3e5c28db0b6429cc4; O="$HOME/mnt/AddOns/_retired/mapwork"; S=$O/sp
N=$1; SP=$2; CELL=$3; CUTS=$4; PAGES=$5; shift 5
for k in $PAGES; do
  PLAN_NZ=0.8 PLAN_UNDER=1 PLAN_CUTS=$CUTS PLAN_PAGE=$k timeout 170 python3 $HOME/terrain/plan.py $D $C $@ $CELL "$O/P_$N$k" $S/$SP.json 2>/tmp/err_$k | tail -1 > "$O/P_$N$k.json"
  echo $N $k; head -c 120 "$O/P_$N$k.json"; python3 -c "import json;print(json.load(open('$O/P_$N$k.json'))['plinks'])"; grep -i "error\|spawns on" /tmp/err_$k | cut -c1-80
done
