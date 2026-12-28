"""The relaxed shares into Anselm's parted file; nothing else changes. python finish.py 1|2 -> Shen_P?_Parted.glb written again, read back"""
import sys, os; sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib"); from lab import *; from write_all import write_all
ph = sys.argv[1]; F = "Shen_P%s_Parted.glb" % ph; s = load_skin(F); W = np.load("relaxed_%s.npz" % ph)["W"]; assert len(W) == len(s["P"]); nm = list(s["names"]); pc = []
for c in dict.fromkeys(s["chunk"]): m = np.nonzero(s["chunk"] == c)[0]; f = s["chunk"][s["T"][:, 0]] == c; pc.append((str(c), s["P"][m].astype(float), s["N"][m].astype(float), s["UV"][m], s["T"][f] - m[0], W[m]))
write_all("C:/Users/disha/AsurasPath/assets/build/grandmaster_shen/Shen_P%s_Game.glb" % ph, "new.glb", [dict(name=n, parent=nm[p] if p >= 0 else None, rest=s["rest"][k]) for k, (n, p) in enumerate(zip(nm, s["parent"]))], pc, len(nm)); os.replace("new.glb", F)
