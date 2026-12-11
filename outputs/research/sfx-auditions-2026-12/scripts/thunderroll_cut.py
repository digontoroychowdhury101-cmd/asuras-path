"""Skarn_ThunderRoll: cut a 2.45 s rolling tail from each 25 s ElevenLabs take, then shape and level it. Deterministic.

Usage: python -I scripts/thunderroll_cut.py <libs> raw/skarn_thunder auditions/skarn_thunder
<libs> holds numpy, scipy, soundfile and pyloudnorm. The raw takes are downloads, so run isolated (-I).
The window search wants: a peak 0.3-0.8 s in, a head 2-10 dB under it (already rolling, still swelling), crest <= 13 dB
over the first 0.4 s (no crack), and a falling end. Then 30 Hz high-pass, a 60 ms entry, a 1.6 s die-away,
-18 LUFS with the peak at or below -3 dBFS.
"""
import sys,glob,os
sys.path.insert(0,sys.argv[1])
import numpy as np, soundfile as sf, pyloudnorm as pl
from scipy.signal import butter,sosfiltfilt,resample_poly
L=2.45; out=sys.argv[3]; os.makedirs(out,exist_ok=True)
for p in sorted(glob.glob(os.path.join(sys.argv[2],'*.mp3'))):
    x,sr=sf.read(p,always_2d=True); m=x.mean(1); n=int(L*sr); h=int(0.05*sr)
    m=sosfiltfilt(butter(4,30,'hp',fs=sr,output='sos'),m)
    env=np.array([np.sqrt(np.mean(m[i:i+h]**2))+1e-9 for i in range(0,len(m)-h,h)]); db=20*np.log10(env)
    k=int(L/0.05); best=None
    for s in range(0,len(db)-k):
        w=db[s:s+k]; pk=w.max(); ip=int(w.argmax())
        if not (6<=ip<=16) or pk<db.max()-12: continue      # peak 0.3-0.8 s in, and among the loud part of the take
        head=w[:3].mean()-pk; tail=w[-8:].mean()-pk
        if head<-10 or head>-2: continue                     # already rolling, but still swells
        seg=m[s*h:s*h+n]; cr=20*np.log10(np.abs(seg[:int(0.4*sr)]).max()/np.sqrt(np.mean(seg[:int(0.4*sr)]**2)))
        if cr>13: continue                                   # no crack at the head
        sc=pk-0.6*max(0,tail+10)                             # loud, and already falling by the end
        if best is None or sc>best[0]: best=(sc,s,ip,head,tail,cr)
    if best is None: print(os.path.basename(p),'no window'); continue
    sc,s,ip,head,tail,cr=best; seg=m[s*h:s*h+n].copy(); t=np.arange(n)/sr
    seg*=np.minimum(1,t/0.06)                                # 60 ms soft entry
    fo=np.clip((L-t)/1.6,0,1)**1.5; seg*=fo                  # dies away over the last 1.6 s
    g=10**((-18-pl.Meter(sr).integrated_loudness(seg))/20); seg*=g
    tp=20*np.log10(np.abs(resample_poly(seg,4,1)).max())
    if tp>-3: seg*=10**((-3-tp)/20)
    name=os.path.basename(p)[:-4]+'.ogg'; sf.write(os.path.join(out,name),seg,sr,format='OGG',subtype='VORBIS')
    y,_=sf.read(os.path.join(out,name)); lu=pl.Meter(sr).integrated_loudness(y); tp2=20*np.log10(np.abs(y).max())
    assert abs(len(y)/sr-L)<0.02
    print(f"{name} from {s*0.05:.2f}s peak@{ip*0.05:.2f}s head{head:+.0f}dB tail{tail:+.0f}dB crest{cr:.1f} -> {lu:.1f} LUFS peak {tp2:.1f} dBFS {os.path.getsize(os.path.join(out,name))} B")
