import sys,random,json,subprocess,os
s,p=sys.argv[1:3]; key={}
for k in range(3):
    o=[f"{p}{i}" for i in range(1,7)]; random.Random(f"{s}{k}{os.urandom(4)}").shuffle(o); d=f"blind/{s}{k+1}"; os.makedirs(d,exist_ok=True); key[f"{s}{k+1}"]=o
    for n,r in enumerate(o,1): subprocess.run([sys.executable,"sheet.py",f"{s}/out",f"{d}/{n}.jpg",f"Route {n}={r}"],check=True,stdout=subprocess.DEVNULL)
json.dump(key,open(f"blind/{s}_key_private.json","w")); print("ok")
