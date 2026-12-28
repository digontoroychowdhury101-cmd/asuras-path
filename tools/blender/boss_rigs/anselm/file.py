"""Write Anselm's game file from parted_?.npz. python file.py 1|2 -> Shen_P?_Parted.glb, read back and compared"""
import sys; sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib"); from lab import *; from write_all import write_all
ph = sys.argv[1]; SRC = "C:/Users/disha/AsurasPath/assets/build/grandmaster_shen/Shen_P%s_Game.glb" % ph; d = load_skin(SRC); nm = list(d["names"]); z = np.load("parted_%s.npz" % ph); pieces = []
for n, name in enumerate(z["names"]): u, i = np.unique(z["T"][z["piece"] == n], return_inverse=True); W = np.zeros((len(u), len(nm)), np.float32); np.add.at(W, (np.arange(len(u))[:, None], z["k"][u]), z["w"][u]); N = z["N"][u]; pieces.append((str(name), z["P"][u].astype(float), N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9), z["U"][u], i.reshape(-1, 3), W))
write_all(SRC, "Shen_P%s_Parted.glb" % ph, [dict(name=n, parent=nm[p] if p >= 0 else None, rest=d["rest"][k]) for k, (n, p) in enumerate(zip(nm, d["parent"]))], pieces, len(nm))
