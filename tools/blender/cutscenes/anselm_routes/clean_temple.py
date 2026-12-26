import numpy as np, re, ast
d=dict(np.load('temple/out/temple.npz')); v,f=d['stone_v'],d['stone_f']
box=[]
for l in open('temple/out/objects.txt'):
    n,t,a,b,_=ast.literal_eval(l)
    if re.search('fog|haze|Ground',n): box.append((n,4 if n=='Ground' else 8,np.array(a+b)))
bad=np.zeros(len(v),bool)
W=lambda n,fn: fn([v[i:len(v)-n+i+1] for i in range(n)],axis=0)
for n in (8,4):
    lo,hi=W(n,np.min).round(),W(n,np.max).round(); B=np.hstack([lo,hi])
    for name,k,b in box:
        if k==n:
            h=np.flatnonzero((np.abs(B-b)<.6).all(1)); print(name,h[:4]); bad[h[0]:h[0]+n]=True
keep=~bad[f].any(1); print(bad.sum(),(~keep).sum())
f=f[keep]; u,i=np.unique(f,return_inverse=True); d['stone_v'],d['stone_f']=v[u],i.reshape(-1,3).astype(np.int32)
np.savez_compressed('scenes/temple.npz',**d)
v=d['stone_v']; print('height by run, columns x -45..45 step 10 (highest under 130)')
for y in range(-90,-10,3):
    print(y,[ (lambda s: round(float(s.max()),1) if len(s) else None)(v[(abs(v[:,1]-y)<1.5)&(abs(v[:,0]-x)<5)&(v[:,2]<130)][:,2]) for x in range(-45,46,10)])
print('edge at x~5 fine'); 
for y in np.arange(-56,-28,1): print(y,[(lambda s: round(float(s.max()),1) if len(s) else None)(v[(abs(v[:,1]-y)<.6)&(abs(v[:,0]-x)<2.5)&(v[:,2]<130)][:,2]) for x in range(-30,31,5)])
