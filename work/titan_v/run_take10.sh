#!/usr/bin/env bash
# Take 9 (17 Dec): new P2 Idle + MeteorPounce, P2 turns both ways, FeralClaws from the idle, then pre-save checks and Save to Roblox.
export PYTHONUTF8=1
M=/c/Users/disha/AsurasPath; cd $M; LOG=$M/work/titan_v/take10.log; ID=85adc2c5; TAG=drtk10
bash work/orch_v/lane_take.sh $ID $TAG "Titan Drust take 9 on the new P2 clips: origin sync, P2 turns both ways + pounce + FeralClaws filmed, then pre-save checks and Save to Roblox (~20 min)" >> $LOG 2>&1; rc=$?
echo "lane_take rc=$rc $(date +%H:%M:%S)" >> $LOG; [ $rc = 0 ] || exit $rc
if ! bash work/titan_v/load_ok.sh >> $LOG 2>&1; then echo "LOAD HIGH: take handed back" >> $LOG; rc=7
else
  S=$M/work/titan_v/snapF; rm -rf "$S"; mkdir -p "$S"; git fetch -q origin; git archive origin/ux/onboarding-overhaul | tar -x -C "$S"
  echo "from origin $(git rev-parse --short origin/ux/onboarding-overhaul) $(date +%H:%M:%S)" >> $LOG
  timeout 1500 python work/titan_v/film_drust10.py >> $LOG 2>&1; rc=$?
  echo "film rc=$rc $(date +%H:%M:%S)" >> $LOG
fi
bash work/orch_v/lane_take_done.sh $ID $TAG >> $LOG 2>&1
exit $rc
