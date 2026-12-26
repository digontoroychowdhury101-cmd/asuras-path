import sys,os
os.environ['SHEN_SHOT_SUFFIX']='_routes'
sys.path.insert(0,'C:/Users/disha/AsurasPath/tools/animation/opening_cast'); import cloth_bake as c
from pathlib import Path
c.OUT=Path(__file__).resolve().parent
for p,n in ((1,'DeathblowVictim'),(1,'PostureBreak'),(1,'Transform'),(2,'Transform')): c.bake_shot('c%d_%s'%(p,n),p,[(n,None,0.0,0.0)])
