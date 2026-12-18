# graph.sh KEY  -> G_<KEY>.pkl walk graph (whole dungeon, no page/crop) for route paths
D=$HOME/mnt/Data; C=$(for f in $(ls -t $D/config/*/*/*); do grep -q "^root = " $f && { echo $f; break; }; done); cd $HOME/mnt/AddOns/_retired/mapwork  # C = newest build config (the game patches)
K=$1; unset PLAN_CROP PLAN_ZMIN PLAN_PAGE PLAN_CUTS
case $K in
 Stockade) W="108631 0 0 0 0"; CELL=0.5; SP=sp/Stockade.json;;
 BFD) W="109197 0 0 0 0"; CELL=0.75; SP=sp/BFD.json;;
 WC) W="7952328 0 0 0 0"; CELL=0.75; SP=sp/WC.json;;
 RFC) W="109483 0 0 0 0"; CELL=0.5; SP=$HOME/terrain/rfc_sp.json;;
 Maraudon) W="109415 0 0 0 0"; CELL=0.75; SP=sp/Maraudon.json;;
 Uldaman) W="109782 0 0 0 0"; CELL=0.75; SP=sp/Uldaman.json;;
 BRD) W="8446058 0 0 0 0"; CELL=1.0; SP=sp/BRD.json;;
 DM) W="109280 0 0 0 0"; CELL=0.75; SP=sp/DireMaul.json;;
 Gnomer) W="109621 0 0 0 0"; CELL=0.75; SP=sp/Gnomeregan.json;;
 ST) W="5742583 0 0 0 0"; CELL=0.75; SP=sp/SunkenTemple.json;;
 BRS) W="7952332 0 0 0 0"; CELL=0.75; SP=sp/BRS.json;;
 Scholo) W="111490 141.7 105.7 148.1 1.0"; CELL=0.75; SP=sp/Scholomance.json;;
 SFK) W="109971 -234.1 2094.5 77.3 68.5"; CELL=0.75; SP=sp/SFK.json;;
 DMines) W="108483 -156.4 -651.6 29.8 269"; CELL=0.75; SP=sp/Deadmines.json;;
 RFK) W="109523 1952.2 1587.9 87.7 227"; CELL=0.75; SP=sp/RFK.json;;
 RFD) W="109503 2402.3 1208.3 62.0 0"; CELL=0.75; SP=sp/RFD.json;;
 SM1) W="7958652 1558.7 1020.1 0 0"; CELL=0.75; SP=sp/none.json;;
 SM2) W="7958654 1459.3 -295.8 0 0"; CELL=0.75; SP=sp/none.json;;
 SM3) W="7958650 704.3 1295.9 0 0"; CELL=0.75; SP=sp/none.json;;
 SM4) W="7958653 125.2 -174.2 0 0"; CELL=0.75; SP=sp/none.json;;
esac
time PLAN_GRAPH=G_$K.pkl PLAN_NZ=0.64 timeout 170 python3 $HOME/terrain/plan.py $D $C $W $CELL /tmp/g_$K $SP 2>&1 | tail -2
ls -la G_$K.pkl
