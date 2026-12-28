"""python try.py FRAMESDIR PHASE : which rule for the turn towards the left hand steadies the fades and never whips"""
import sys, numpy as np
sys.path.insert(0,"C:/Users/disha/AsurasPath/.claude/worktrees/friendly-meitner-835dc0/tools/blender/boss_rigs/anselm/weapon"); import seat as S
ph=int(sys.argv[2]); import io,contextlib
with contextlib.redirect_stdout(io.StringIO()): f=S.Form(ph)
one={1:("Flourish","PrayerBeads","WheelOfHeaven"),2:("Flourish","Transform","CrimsonEmbrace")}[ph]
def turn(w,rule,t,two):
    w=dict(w); G=w["Glaive"].copy(); G[:3,3]+=f.off(w,"RightHand"); w["Glaive"]=G
    if not two or rule is None: return w
    held,loose,l0,l1,t0,t1=rule; at=w["RightHand"][:3,:3]@f.palm["RightHand"]+w["RightHand"][:3,3]; b=w["LeftHand"][:3,:3]@f.palm["LeftHand"]+w["LeftHand"][:3,3]
    k=None
    for _ in range(2):
        o=f.off(w,"LeftHand"); a=b-o-at; c=b-at
        if k is None: k=np.clip((loose-np.linalg.norm(o)*1.3)/(loose-held),0,1)*(np.clip((np.linalg.norm(a)*1.3-l0)/(l1-l0),0,1) if l1 else 1)*np.clip((t1-t)/(t1-t0+1e-9),0,1)
        if k<=0: break
        a,c=a/np.linalg.norm(a),c/np.linalg.norm(c); v=np.cross(a,c); l=np.linalg.norm(v)
        if l<1e-6: break
        q=k*np.arctan2(l,a@c); v=v/l; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); R=np.eye(3)+np.sin(q)*K+(1-np.cos(q))*K@K; G=G.copy(); G[:3,3]=at+R@(G[:3,3]-at); G[:3,:3]=R@G[:3,:3]; w["Glaive"]=G
    return w
ang=lambda A,B: np.degrees(np.arccos(np.clip((np.trace(A[:3,:3].T@B[:3,:3])-1)/2,-1,1)))
seqs=[]
for fd in (.1,.2):
    for n in f.clips:
        F=S.CB.sequence(ph,[("Idle",.6,0.,0.),(n,None,0.,0.)],fd)[0]; seqs.append((n+" in %.1f"%fd,F[17:32],n not in one))
        L=len(f.bare[n]); F=S.CB.sequence(ph,[(n,None,0.,0.),("Idle",.6,0.,0.)],fd)[0]; k=len(F)-18; 
        if n not in("Death","Idle"): seqs.append((n+" out %.1f"%fd,F[k-1:k+14],True))
        if L>20 and n!="Death":
            for cut in (.4,.9):
                if L>cut*30+4: F=S.CB.sequence(ph,[(n,cut,0.,0.),("HitLightFront",None,0.,0.)],fd)[0]; k=int(round(cut*30)); seqs.append((n+" hit@%.1f %.1f"%(cut,fd),F[k-1:k+14],n not in one))

from scipy.spatial.transform import Rotation as Ro
def run(F,rule,two,cap):
    """the turn wanted each frame is followed at no more than cap degrees a frame"""
    out=[F[0]]; have=Ro.identity()
    for i,w in enumerate(F[1:]):
        a=turn(w,None,0,False); b=turn(w,rule,i/30,two); want=Ro.from_matrix(b["Glaive"][:3,:3]@a["Glaive"][:3,:3].T); d=(want*have.inv()).as_rotvec(); m=np.degrees(np.linalg.norm(d)); have=Ro.from_rotvec(d*min(1,cap/max(m,1e-9)))*have
        R=have.as_matrix(); at=w["RightHand"][:3,:3]@f.palm["RightHand"]+w["RightHand"][:3,3]; G=a["Glaive"].copy(); G[:3,3]=at+R@(G[:3,3]-at); G[:3,:3]=R@G[:3,:3]; a["Glaive"]=G; out.append(a)
    return out
grid=[("right only",None,99)]+[("%s %d"%(n,c),r,c) for n,r in (("old",(1,2,0,0,.2,.2001)),("D",(.6,1.2,.8,1.6,.1,.25)),("E",(1,2,.6,1.4,.15,.25))) for c in (5,8,12)]
base={}
for name,rule,cap in grid:
    lf=[];wh=[];late=[]
    for (tag,F,two) in seqs:
        W=run(F,rule,two,cap); step=[ang(W[i]["Glaive"],W[i+1]["Glaive"]) for i in range(1,len(W)-1)]
        held=np.linalg.norm(f.off(F[-1],"LeftHand"))*1.3<.2 and two; lf.append((sum(np.linalg.norm(f.off(w,"LeftHand"))*1.3 for w in W[1:8])/7 if held else 0,tag)); b=base.setdefault(tag,(step,W)); wh.append((max(x-y for x,y in zip(step,b[0])),tag)); late.append((max(ang(x["Glaive"],y["Glaive"]) for x,y in zip(W[9:],b[1][9:])),tag))
    lf.sort(reverse=True); wh.sort(reverse=True); late.sort(reverse=True); print("%-10s left mean gap: sum %.1f, >.3: %d | whip >8: %d, worst %s | turned after .27 s: >3 deg %d, worst %s %.0f"%(name,sum(x[0] for x in lf),sum(x[0]>.3 for x in lf),sum(x[0]>8.01 for x in wh)," ".join("%s %.0f,"%(t,x) for x,t in wh[:2]),sum(x[0]>3 for x in late),late[0][1],late[0][0]))
