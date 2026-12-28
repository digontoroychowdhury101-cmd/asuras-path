# Anselm's stretch numbers over all his moves, both forms. No Blender.
cd /c/Users/disha/AsurasPath/work/boss_rigs/anselm && for p in 1 2; do nice -n 19 ../../.venv/Scripts/python.exe -B -W ignore -u ../../../.claude/worktrees/friendly-meitner-835dc0/tools/blender/boss_rigs/anselm/sweep.py $p 4 || exit 1; done
