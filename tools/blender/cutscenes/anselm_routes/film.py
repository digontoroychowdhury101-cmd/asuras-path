"""Books a route's film as two halves (even and odd pictures) at 24 a second: film.py wake|change ROUTE SECONDS"""
import sys,os,json,subprocess
s,r,sec=sys.argv[1],sys.argv[2],float(sys.argv[3]); n=round(sec*24); src=f"best_{s}"
for h in (0,1):
    d=f"film_{s}{h}"; os.makedirs(d,exist_ok=True); j=json.load(open(f"{src}/job.json"))
    for f in j["files"]:
        if not os.path.exists(f"{d}/{f}"): os.link(f"scenes/{f}",f"{d}/{f}")
    open(f"{d}/job.py","w",encoding="utf8").write(open(f"{src}/job.py",encoding="utf8").read())
    last=max(i for i in range(n) if i%2==h)
    j.update(what=f"Anselm, {'awakening' if s=='wake' else 'change'}: grey film, half {h+1} of 2",args=["film",s,r,f"24:{h}/2"],expect=[f"out/{r}_{last:03d}.jpg"],minutes=24)
    json.dump(j,open(f"{d}/job.json","w"),indent=1)
    t="C:/Users/disha/AsurasPath/tools/blender_job.py"; subprocess.run([sys.executable,t,"check",d],check=True); subprocess.run([sys.executable,t,"book",d,"--chat","cutscenes"],check=True)
