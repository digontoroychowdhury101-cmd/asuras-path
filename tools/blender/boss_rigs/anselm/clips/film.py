"""The 20 second test of Anselm's new skeleton, movement only: a hand opens and closes finger by finger, holds alone, the shaft turns and slides through it, goes from hand to hand, shrug, look over the shoulder, deep lunge, kneel and rise.
The body comes from professional clips (Great Sword Pack), the hands go to the shaft by bending shoulder and elbow, the cloth is the game's own.
python film.py BODY.npz CLOTH.json OUT.npz [cloth]   -> every joint and the polearm, 30 pictures a second; prints the checks"""
import json, os, subprocess, sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent), str(HERE.parent / "hand")]
import fbx
from carry import Man, moves, stand, leg, frame, unit, about, swing_twist, PARENT, FINGERS
from right import turns
from swing import lua, SCALE, MAIN
from lab import rot
PACK = MAIN + "/work/found/mixamo_great_sword/Great Sword Pack.zip"; HANDS = MAIN + "/work/boss_rigs/anselm/skeleton/hand/hands_form1_fist.npz"; GLAIVE = MAIN + "/work/boss_rigs/anselm/skeleton/hand/glaive.npz"; FPS = 30; ROOM, BLADE = .15, 2.6; HANG, EASE = 1, .5; REACH, OWN = 1.42, dict(Right=1, Left=0)      # his arm is 1.53 long; a straight one looks locked
# clip, from, to (seconds in the clip): all of them begin and end in the pack's own waiting stance
BODY = [("great sword idle (4).fbx", 0, 3.7), ("great sword idle (3).fbx", 0, 3.6), ("great sword idle.fbx", 0, 2.0), ("great sword idle (5).fbx", 0, 3.6), ("great sword slash (2).fbx", 0, 3.53), ("great sword casting.fbx", 1.9, 4.8)]
OPEN = np.array([-10, -10, -15, 0] + [-15, -32, -18, 0] * 4 + [0.0])
smooth = lambda x: (lambda t: t * t * (3 - 2 * t))(np.clip(x, 0, 1))


at_floor = lambda man: man.at["RightToes"][1] - .09


def polar(R): u, _, v = np.linalg.svd(R); return u @ np.diag([1, 1, np.sign(np.linalg.det(u @ v))]) @ v


def slerp(A, B, f):
    """from turn A to turn B the short way"""
    q = A.T @ B; a = np.arccos(np.clip((np.trace(q) - 1) / 2, -1, 1)); v = np.array((q[2, 1] - q[1, 2], q[0, 2] - q[2, 0], q[1, 0] - q[0, 1])); n = np.linalg.norm(v); return A if n < 1e-9 else A @ about(v / n, a * f)


def track(keys, t):
    """[(time, value)] -> value at t, soft between two keys, still on them"""
    T = [k[0] for k in keys]; i = int(np.clip(np.searchsorted(T, t, "right") - 1, 0, len(T) - 2)); f = smooth((t - T[i]) / (T[i + 1] - T[i])); return (1 - f) * np.asarray(keys[i][1], float) + f * np.asarray(keys[i + 1][1], float)


class Shaft:
    """the polearm at rest in his right fist, and where each hand belongs on it. s = how far up from there, towards the blade; phi = turned round it"""
    def __init__(self, man, z):
        g = np.load(GLAIVE); self.P, self.T, self.line = g["P"], g["T"], g["line"]; L = self.line; self.far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]
        palm = np.mean([man.at["RightHand"], *(man.at["Right%s1" % f] for f in FINGERS[1:])], 0); self.s0 = min(np.linspace(0, self.far[-1], 400), key=lambda s: np.linalg.norm(self.point(s) - palm)); self.p0, self.u0 = self.point(self.s0), self.way(self.s0)
        A, B = z["Right_heads"] * (-1, 1, 1), z["Left_heads"]; a, b = A.mean(0), B.mean(0); u, _, v = np.linalg.svd((A - a).T @ (B - b)); r = (u @ np.diag([1, 1, np.sign(np.linalg.det(u @ v))]) @ v).T; print("left hand is the right one mirrored to within %.4f" % np.linalg.norm((A - a) @ r.T + b - B, axis=1).max()); m = np.array([-1, 1, 1.0]); p, u = z["seat"]; out = z["out"] - u * (z["out"] @ u); self.at = {"Right": (p, u), "Left": (r @ (p * m - a) + b, r @ (u * m))}; self.out = {"Right": out, "Left": r @ (out * m)}; self.usual = float(z["thick"][2])      # hand/fist.py: where the shaft lies in the fist
        a, d = L[:-1], np.diff(L, axis=0); t = np.clip(((self.P[:, None] - a) * d).sum(2) / (d * d).sum(1), 0, 1); q = np.linalg.norm(self.P[:, None] - a - t[..., None] * d, axis=2); k = q.argmin(1); n = np.arange(len(k)); s, q = self.far[k] + t[n, k] * np.linalg.norm(d[k], axis=1), q[n, k]; self.steps = np.arange(0, self.far[-1], .04); w = np.array([np.percentile(q[(np.abs(s - e) < .04) & (q < .3)], 90) if ((np.abs(s - e) < .04) & (q < .3)).sum() > 5 else np.nan for e in self.steps]); ok = ~np.isnan(w); self.wide = np.interp(self.steps, self.steps[ok], w[ok]); self.along = z["along"]; p, u, o = *z["seat"], unit(out); self.push = np.linalg.norm(out); X = z["Right_X"][z["Right_B"][:, 0] > .8] - p; self.skin = X @ u, X @ o, X @ np.cross(u, o)
        near = np.hypot(*self.skin[1:]) < .35; self.skin = [c[near] for c in self.skin]; self.sits = {f: np.array([self.seat(s, f) for s in self.steps]) for f in (False, True)}; self.close = {f: self.closing(z, p, u, f) for f in (False, True)}
        q = unit(man.at["RightMiddle1"] - man.at["RightHand"]); man.along = dict(Right=q, Left=r @ (q * m)); self.palm = {s: np.mean([man.at[s + f + "1"] for f in FINGERS[1:]], 0) for s in ("Right", "Left")}

    def point(self, s): i = int(np.clip(np.searchsorted(self.far, s) - 1, 0, len(self.far) - 2)); f = (s - self.far[i]) / (self.far[i + 1] - self.far[i]); return self.line[i] * (1 - f) + self.line[i + 1] * f

    def seat(self, s, flip):
        """how thick an even pole would be on which the palm lies just as it does here, on this shaft with its rings"""
        a, x, y = self.skin; wood = np.interp(s + a * (-1 if flip else 1), self.steps, self.wide); r = np.arange(.06, .18, .002); return r[np.argmin([abs(np.percentile(np.hypot(x - (e - self.usual) * self.push, y) - wood, 3) + .005) for e in r])]

    def closing(self, z, p, u, flip):
        """for each finger, the even thickness at whose closing its own skin just meets this shaft"""
        names = [str(n) for n in z["names"]]; H, X, B, par = z["Right_heads"], z["Right_X"], z["Right_B"], z["parent"]; tries = np.linspace(.05, .17, 25); out = np.zeros((len(self.steps), 5)); sits = np.clip(self.sits[flip], .05, .17); palms = np.linspace(.05, .17, 9); gone = {}
        for a in palms:
            for b in tries:
                T = finger_turns(z, "Right", np.ones(5), (a, np.full(5, b))); G = {0: (np.eye(3), H[0])}
                for k in range(1, 16): R, t = G[par[k]]; G[k] = (R @ T[names[k]], t + R @ (H[k] - H[par[k]]))
                for f in range(5):
                    v = np.flatnonzero(B[:, 2 + 3 * f] + B[:, 3 + 3 * f] > .7)[::2]; q = sum(B[v, k, None] * ((X[v] - H[k]) @ G[k][0].T + G[k][1]) for k in range(1 + 3 * f, 4 + 3 * f)) / B[v, 1 + 3 * f:4 + 3 * f].sum(1)[:, None]; gone[a, b, f] = q - p
        for i, s in enumerate(self.steps):
            a = palms[np.abs(palms - sits[i]).argmin()]; c = self.out["Right"] * (self.sits[flip][i] - self.usual)
            for f in range(5): out[i, f] = tries[np.argmin([abs(np.percentile(np.linalg.norm(q - c - np.outer(l, u), axis=1) - np.interp(s + l * (-1 if flip else 1), self.steps, self.wide), 3) + .005) for q in (gone[a, b, f] for b in tries) for l in [q @ u]])]
        return out

    def thick(self, s, flip=False): return float(np.interp(s, self.steps, self.sits[flip]))

    def under(self, s, flip=False): return self.thick(s, flip), np.array([np.interp(s, self.steps, c) for c in self.close[flip].T])      # the palm's, and each finger's own

    def way(self, s): return unit(self.point(s + .15) - self.point(s - .15))

    def hand(self, side, s, phi):
        """the hand's 4x4 on its rest pose, when the shaft itself is at rest"""
        p, u = self.at[side]; q, w = self.point(self.s0 + s), self.way(self.s0 + s); p = p + self.out[side] * (self.thick(self.s0 + s) - self.usual); c = np.cross(u, w); n = np.linalg.norm(c); R = about(w, phi) @ (about(c / n, np.arctan2(n, u @ w)) if n > 1e-9 else np.eye(3) if u @ w > 0 else about(unit(np.cross(u, (1, 0, 0))), np.pi)); m = np.eye(4); m[:3, :3] = R; m[:3, 3] = q - R @ p; return m


def wrist_of(man, side, L, H):
    """turned: 0 = thumb towards the bend of the elbow (a hammer hold), good to about 80 each way; bent: the hand against the forearm, good to about 60"""
    at = man.at; f = L @ unit(at[side + "Hand"] - at[side + "LowerArm"]); h = (L @ man.frames[side + "LowerArm"])[:, 0]; r = H @ unit(at[side + "Index1"] - at[side + "Little1"]); a = H @ man.along[side]; return float((np.arctan2(np.cross(h, r) @ f, h @ r) + np.pi / 2 + np.pi) % (2 * np.pi) - np.pi), float(np.arccos(np.clip(a @ f, -1, 1)))


def arm(man, G, X, side, goal, swivel):
    """shoulder and elbow bend until the wrist is on the goal -> new joints of this arm, how far the wrist is off, how much it is twisted and bent"""
    n = [side + x for x in ("UpperArm", "LowerArm", "Hand")]; a, e, h = (man.at[x] for x in n); S = X[n[0]]; w = goal[:3, :3] @ h + goal[:3, 3]; d = unit(w - S); E = S + about(d, swivel) @ X[side + "Elbow"]; el, wr = leg(S, E, None, w, np.linalg.norm(e - a), np.linalg.norm(h - e))
    hinge = np.cross(el - S, wr - el); hinge = hinge if np.linalg.norm(hinge) > 1e-6 else np.cross(el - S, (0, 0, -1.0)); U, L = frame(el - S, hinge) @ man.frames[n[0]].T, frame(wr - el, hinge) @ man.frames[n[1]].T; H = goal[:3, :3]; twist, bend = wrist_of(man, side, L, H); return dict(zip(n, (U, L, H))), dict(zip(n, (S, el, wr))), float(np.linalg.norm(wr - w)), twist, bend


def finger_turns(z, side, amount, wood=(.12, np.full(5, .12))):
    a = np.repeat(amount, 4); a = np.r_[a, amount[0]]; k = z["thick"]; palm = np.array([[np.interp(wood[0], k, z["closed"][:, b, c]) for c in range(21)] for b in range(len(z["fine"]))]); of = np.r_[np.repeat(np.arange(5), 4), 0]; closed = np.array([np.interp(wood[1][of[c]], z["fine"], palm[:, c]) for c in range(21)]); return turns(OPEN + a * (closed - OPEN), z[side + "_axes"], z[side + "_side"])


def cloth(c, limbs, wind=1.0, swap=()):
    """limbs: (frames, 16, 3, 4) moves on the rest pose -> (frames, bones, 3, 4), from the game's ClothSim. wind: share of the game's own; swap: (old, new) pieces of its code, to try a change before it is made"""
    sim = (HERE.parents[4] / "src/shared/ClothSim.luau").read_text(encoding="utf8")
    for a, b in swap: assert sim.count(a) == 1, a; sim = sim.replace(a, b)
    rows = [" ".join("%.5f" % v for g in f for v in (*(g[:, 3] * SCALE), *g[:, :3].ravel())) for f in limbs]; code = "local Sim=(function()\n" + sim + "\nend)()\nlocal def=" + lua({k: c[k] for k in ("particles", "links", "colliders", "hits", "limbs", "sheets", "grip", "skin")}) + "\nlocal s=Sim.new(def,%r)\ns.floorY=%s\nlocal rows={}\n" % (SCALE, "%.4f" % c["floorY"] if "floorY" in c else "nil")
    if "calm" in c: code += "local calm,k=%s,%r for i,v in calm do s.rx[i],s.ry[i],s.rz[i]=v[1]*k,v[2]*k,v[3]*k end for l=1,s.L do local a,b=calm[s.la[l]],calm[s.lb[l]] s.lr[l]=math.min(s.lr[l],math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2)*k) end for i=1,s.n do local t=string.sub(def.particles[i].sheet,1,5) if t=='Coat' or t=='Under' then for q,f in s.hitFirm[i] do if not f then s.hitRad[i][q]*=%r end end end end\n" % (lua(c["calm"]), SCALE, c.get("give", 1))      # a robe that hangs: another resting shape than the sculpt's
    code += ("for line in string.gmatch([==[\n%s\n]==],'[^\\n]+') do local r={} for v in string.gmatch(line,'%%S+') do r[#r+1]=tonumber(v) end rows[#rows+1]=r end\n" % "\n".join(rows)) + "local w,h,m=table.clone(Sim.DefaultWind),1/60,{} for k,v in w do w[k]=v*" + "%g" % wind + " end\nSim.reset(s,rows[1])\nfor _=1,90 do Sim.step(s,rows[1],h,w,3) end\nfor f=1,#rows do local a,b=rows[math.max(f-1,1)],rows[f] for i=1,#a do m[i]=(a[i]+b[i])/2 end Sim.step(s,m,h,w,3) Sim.step(s,b,h,w,3) local o={} for k=1,#s.bones do local g=s.bones[k] o[#o+1]=string.format('%d %.5f %.5f %.5f',g.bone or k,s.x[g.i],s.y[g.i],s.z[g.i]) for q=1,9 do o[#o+1]=string.format('%.5f',s.R[(k-1)*9+q]) end end print(table.concat(o,' ')) end"
    path = "%s/_film_%d.luau" % (os.environ.get("TEMP", "."), os.getpid()); open(path, "w", encoding="utf8").write(code); r = subprocess.run([MAIN + "/work/bin/luau/luau.exe", path], capture_output=True, text=True); os.unlink(path); assert r.returncode == 0, r.stderr[-800:]
    return np.array([l.split() for l in r.stdout.strip().split("\n")], float).reshape(len(limbs), -1, 13)


def body(man):
    """the clips one behind the other, each begun where the last one stopped, 0.3 s of the one flowing into the next"""
    parts = []; off = np.zeros(3)
    for name, a, b in BODY:
        m = moves(man, fbx.load(PACK, name), FPS); i, j = int(a * FPS), min(int(b * FPS), len(m["turns"]) - 1); shift = off
        if parts: last = parts[-1][-1]; shift = (last[1] - m["root"][i]) * (1, 0, 1)
        parts.append([(m["turns"][f], m["root"][f] + shift, m["goal"][f] + shift, name) for f in range(i, j + 1)])
    out = parts[0]; n = 9
    for p in parts[1:]:
        A = out[-1]
        for f in range(n): w = smooth((f + 1) / (n + 1)); B = p[f]; p[f] = ({k: polar((1 - w) * A[0][k] + w * B[0][k]) for k in B[0]}, (1 - w) * A[1] + w * B[1], (1 - w) * A[2] + w * B[2], B[3])
        out = out + p[1:]
    return out


def feet(man, B, body_file, lift=.12):
    """a standing foot keeps its spot, a stepping one is lifted clear, toes bend rather than go through the floor. His boots are thicker than the performer's feet"""
    z = np.load(body_file); names = [str(n) for n in z["names"]] + [str(n) for n in z["order"]]; B = [(dict(b[0]), b[1], b[2].copy(), b[3]) for b in B]; N = len(B)
    for j, s in enumerate(("Right", "Left")):
        sole = {}
        for n, c in ((s + "Foot", "Sk_%sFoot" % s), (s + "Toes", s + "Toes")): q = z["P"][z["W"][:, names.index(c)] > .6]; sole[n] = np.c_[q[q[:, 1] < q[:, 1].min() + .04], np.ones((q[:, 1] < q[:, 1].min() + .04).sum())][::7]
        floor = min(q[:, 1].min() for q in sole.values()); flat = sole[s + "Foot"][:, 1].min() - sole[s + "Toes"][:, 1].min(); side = man.frames[s + "Foot"][:, 0]
        def low(i, n, R=None): G, X, _ = stand(man, R or B[i][0], *B[i][1:3]); return (sole[n] @ G[n][1, :]).min(), X[s + "Toes"]
        tip = lambda a: low(0, s + "Toes", {**B[0][0], s + "Toes": about(B[0][0][s + "Foot"] @ side, a) @ B[0][0][s + "Toes"]})[0]; up_ = 1 if tip(.4) > tip(-.4) else -1; bend = np.zeros(N)
        turned = lambda i, a: {**B[i][0], s + "Toes": about(B[i][0][s + "Foot"] @ side, up_ * a) @ B[i][0][s + "Toes"]}
        for i in range(N):      # the toes first: bent up as far as the ball of the foot needs, softly in time
            want = low(i, s + "Foot")[0] - flat - .01; best = -9
            for a in np.radians(np.arange(0, 51, 2)):
                y = low(i, s + "Toes", turned(i, a))[0]
                if y > best + .002: best, bend[i] = y, a
                if y >= want: break
        bend = np.convolve(np.pad(np.array([bend[max(i - 2, 0):i + 3].max() for i in range(N)]), 2, "edge"), np.ones(5) / 5, "valid")
        for i in range(N): B[i][0][s + "Toes"] = turned(i, bend[i])[s + "Toes"]
        at = np.array([low(i, s + "Toes")[1] for i in range(N)]); bottom = np.array([min(low(i, s + "Foot")[0], low(i, s + "Toes")[0]) for i in range(N)]) - floor; v = np.linalg.norm(np.diff(at[:, [0, 2]], axis=0, prepend=at[:1, [0, 2]]), axis=1); v = np.maximum(v, np.r_[v[1:], 0]); still = (v < .035) & (bottom < .12)
        runs = []; i = 0
        while i < N:
            k = i
            while k < N and still[k] == still[i]: k += 1
            if still[i] and (k - i >= 4 or i == 0 or k == N): runs.append((i, k))
            i = k
        off, up = np.zeros((N, 3)), np.zeros(N)
        for a, b in runs: off[a:b] = (at[a:b].mean(0) - at[a:b]) * (1, 0, 1); up[a:b] = -bottom[a:b]
        for (_, a), (b, _) in zip(runs[:-1], runs[1:]):
            for i in range(a, b): u = (i - a + 1) / (b - a + 1); w = smooth(u); off[i] = (1 - w) * off[a - 1] + w * off[b]; far = np.linalg.norm(at[b] + off[b] - at[a - 1] - off[a - 1]); up[i] = max((1 - w) * up[a - 1] + w * up[b], lift * min(far / .4, 1) * np.sin(np.pi * u) - bottom[i])
        for i in range(N): B[i][2][j] += off[i] + (0, up[i], 0)
        print("%s foot stands" % s, [(round(a / FPS, 1), round(b / FPS, 1)) for a, b in runs], "moved by at most %.2f, lifted by at most %.2f" % (np.abs(off).max(), up.max()))
    return B


# ---- what the hands do. Places are measured from his standing point; seconds from the start
STAND, LIFT = (1.22, -.42, -.95), (.04, .995, -.09)      # the butt on the floor beside him
PASS, ACROSS = (.05, .48, -1.10), (-.35, .80, -.49)      # guard in front of him, butt past his right hip: both hands reach it with straight wrists
LEFT, RIGHT, AHEAD = (-.99, .01, -.76), (1.03, .44, -1.14), lambda x: (x, .72, -.69)
SHAFT = [(0, STAND), (2.7, STAND), (3.7, PASS), (4.9, PASS), (5.6, LEFT), (6.2, LEFT), (6.9, PASS), (7.5, PASS), (8.1, RIGHT), (9.8, RIGHT), (10.5, STAND), (30, STAND)]      # the place on it that lies in the right hand at rest
WAY = [(0, LIFT), (2.7, LIFT), (3.7, ACROSS), (4.9, ACROSS), (5.6, AHEAD(.10)), (6.2, AHEAD(.10)), (6.9, ACROSS), (7.5, ACROSS), (8.1, AHEAD(-.10)), (9.8, AHEAD(-.10)), (10.5, LIFT), (30, LIFT)]
SLIDE = dict(Right=[(0, 1.05), (2.7, 1.05), (3.7, -.2), (8.3, -.2), (8.9, .5), (9.3, .1), (10.0, 1.05), (12.4, 1.05), (13.1, .25), (15.9, .25), (16.6, 1.05), (30, 1.05)], Left=[(0, .4), (8, .4), (12, -.22), (30, -.22)])
HOLD = dict(Right=[(0, 1), (4.35, 1), (4.8, 0), (6.4, 0), (7.0, 1), (30, 1)], Left=[(0, 0), (3.3, 0), (3.95, 1), (7.2, 1), (7.65, 0), (30, 0)])      # the lunge is struck with the right alone, the left arm swings out against it: the sword clip's hands sit almost on one another, a long shaft wants them apart
PLANT = -1.9
ROLL = [(0, 0), (8.2, 0), (8.8, 120), (9.3, 240), (9.9, 360), (30, 360)]
ONE = lambda t0, step, a, b: [[(0, a), (t0 + i * step, a), (t0 + i * step + .34, b), (60, b)] for i in (4, 0, 1, 2, 3)]      # index first, thumb last


def amounts(side, t, hold):
    if side == "Left":
        if t < 3.2: shut = np.array([track(k, t) for k in ONE(1.0, .24, 0, 1)]); return shut * (1 - smooth((t - 2.65) / .4)) + .30 * (1 - smooth(t / .5)) * (t < .5)
    rest = .30
    late = np.clip((hold - .55) / .45, 0, 1); order = np.array([.0, .0, .06, .12, .18]); g = smooth((late - order) / (1 - order.max()))      # the grip stays shut while the pole turns: opened a little, the index finger tips into the wood
    base = .12 if .02 < hold < .98 else rest * smooth(1 - hold); reach = smooth(hold / .3) if hold < .3 else 1; return (rest * (1 - reach) + .0 * reach) * (1 - g) + g


def build(body_file, cloth_file):
    man = Man(body_file); z = dict(np.load(HANDS)); sh = Shaft(man, z); B = feet(man, body(man), body_file); N = len(B); at = man.at; frames, shaft, off, wrist, on = [], [], np.zeros((N, 2)), np.zeros((N, 2, 2)), np.zeros((N, 2)); lunge = next(i for i, b in enumerate(B) if "slash" in b[3]); kneel = next(i for i, b in enumerate(B) if "casting" in b[3]); print("%.1f s; lunge from %.1f, kneel from %.1f" % (N / FPS, lunge / FPS, kneel / FPS)); across = sh.at["Right"][1]; keep = {}
    # the hand slides in time so that neither end of the pole goes into the floor during the strike
    clear = np.full(N, .25); a, b = sh.s0, sh.far[-1] - sh.s0 + BLADE
    for i in range(lunge, kneel):
        G = stand(man, dict(B[i][0]), *B[i][1:3])[0]["RightHand"]; y, d = (G[:3, :3] @ sh.at["Right"][0] + G[:3, 3])[1] - at_floor(man) - ROOM, (G[:3, :3] @ across)[1]; clear[i] = min(.25, y / d - a) if d > .05 else max(.25, b - y / -d) if d < -.05 else .25
    clear = np.clip(clear, -1.75, 1.1); low, high = (np.array([f(clear[max(i - 7, 0):i + 8]) for i in range(N)]) for f in (np.min, np.max)); clear = np.where(low < .25, low, high); clear = np.convolve(np.pad(clear, 4, "edge"), np.ones(9) / 9, "valid")
    still = {s: wrist_of(man, s, np.eye(3), np.eye(3))[0] for s in ("Right", "Left")}
    for i, (R, root, goal, name) in enumerate(B):
        t = i / FPS; R = dict(R); base = np.zeros(3) if i < (lunge + kneel) // 2 else (B[min(kneel + 12, N - 1)][1] - B[0][1]) * (1, 0, 1)
        up = smooth((t - 10.45) / .35) * (1 - smooth((t - 11.3) / .45)); R["RightShoulderBlade"], R["LeftShoulderBlade"] = rot((0, 0, 1), 20 * up) @ R["RightShoulderBlade"], rot((0, 0, 1), -22 * up) @ R["LeftShoulderBlade"]; R["Skull"] = rot((0, 0, 1), 9 * up) @ rot((1, 0, 0), 5 * up) @ R["Skull"]
        G, X, R = stand(man, R, root, goal); chest = G["Chest"]; own = smooth((t - lunge / FPS + .35) / .8) * (1 - smooth((t - kneel / FPS + .7) / .9))
        for s, side in (("Right", 1), ("Left", -1)): X[s + "Elbow"] = (1 - own * OWN[s]) * unit(chest[:3, :3] @ (side * .45, -1, .35) + HANG * np.array((side * .45, -1, .2))) + own * OWN[s] * unit(X[s + "LowerArm"] - X[s + "UpperArm"])      # where an elbow wants to hang; in the lunge where the performer's was
        # the polearm: carried by hand from key to key, or as the performer's right hand has it
        clip = smooth((t - lunge / FPS + .1) / .45) * (1 - smooth((t - kneel / FPS + .55) / .6)); tk = min(t, 12.9) if i < lunge else 30
        gp, w = track(SHAFT, tk) + base, unit(track(WAY, tk)); u = sh.u0; c = np.cross(u, w); K = np.eye(4); K[:3, :3] = about(unit(c), np.arctan2(np.linalg.norm(c), u @ w)); hold = {s: float(track(HOLD[s], t if i < kneel else 30)) for s in ("Right", "Left")}
        lean = 1.0 if i >= kneel - 15 else smooth((t - 11.3) / .7) if i < (lunge + kneel) // 2 else 0      # planted, the pole tips to his hand while the butt stays
        if lean: foot = base + (np.array((1.0, at_floor(man), PLANT)) if i >= kneel - 15 else np.array(STAND) - np.array(LIFT) * 2.77); aim = X["RightUpperArm"] + np.array((.42, -.3, -.85)); w = unit((1 - lean) * np.array(LIFT) + lean * unit(aim - foot)); c = np.cross(sh.u0, w); K[:3, :3] = about(unit(c), np.arctan2(np.linalg.norm(c), sh.u0 @ w)); gp = foot + w * 2.77
        def comfy(side, s):      # turn the hand round the shaft until it goes on where the forearm points
            best = None; last = keep.get((side, "phi"))
            for deg in np.arange(-180, 180, 12) if last is None else last + np.array([-168, -144, -120, -96, -72, -48, -32, -16, -8, 0, 8, 16, 32, 48, 72, 96, 120, 144, 168]):
                H = K0 @ sh.hand(side, s, np.radians(deg)); T, _, miss, tw, bend = arm(man, G, X, side, H, 0.0); jump = 0 if last is None else ((deg - last + 180) % 360 - 180) / 110; like = np.arccos(np.clip((np.trace(H[:3, :3].T @ G[side + "Hand"][:3, :3]) - 1) / 2, -1, 1)); cost = (1 - own) * (bend ** 2 + tw ** 2 * .6 + 4 * max(abs(tw) - 1.3, 0) + jump ** 2) + own * (like ** 2 + EASE * (bend ** 2 + tw ** 2))
                if best is None or cost < best[0]: best = (cost, deg)
            d = best[1] if last is None else last + (.25 + .5 * own) * ((best[1] - last + 180) % 360 - 180); keep[side, "phi"] = d; return np.radians(d)
        K[:3, 3] = gp - K[:3, :3] @ sh.p0; K0 = K; sR = float(track(SLIDE["Right"], tk)) if not lunge <= i < kneel - 15 else clear[i]; phi = {}
        if i >= kneel - 15: sR = min(1.1, np.linalg.norm(aim - foot) - 2.77)
        sL = float(track(SLIDE["Left"], t)); 
        def within(side, want, low, high):
            r = np.arange(low, high + .01, .05); d = np.array([np.linalg.norm(K0[:3, :3] @ sh.point(sh.s0 + q) + K0[:3, 3] - X[side + "UpperArm"]) for q in r]); last = keep.get((side, "s"), want); r, d = (r, d) if len(r) else (np.array([want]), np.zeros(1)); b = r[np.argmin(np.abs(r - want) + 12 * np.maximum(d - REACH, 0) + 12 * np.maximum(.62 - d, 0))]; keep[side, "s"] = last + np.clip(b - last, -.12, .12); return keep[side, "s"]
        if hold["Right"] > .5: sR = within("Right", sR, -1.6, 1.1)
        if hold["Left"] > .5: sL = within("Left", sL, *((-1.6, sR - .42) if sL < sR else (sR + .42, 1.12)))
        else: keep.pop(("Left", "s"), None)
        for s, q in (("Right", sR), ("Left", sL)): phi[s] = comfy(s, q)
        if clip > 0:
            H = G["RightHand"]; J = H @ np.linalg.inv(sh.hand("Right", sR, 0)); c1 = J[:3, :3] @ sh.point(sh.s0 + sR) + J[:3, 3]; u = J[:3, :3] @ sh.u0; line = H[:3, :3] @ across; c = np.cross(u, line); J[:3, :3] = about(unit(c), np.arctan2(np.linalg.norm(c), u @ line)) @ J[:3, :3];      # a sword lies across the knuckles, his shaft diagonally in the palm: the difference is shared
            J[:3, 3] = c1 - J[:3, :3] @ sh.point(sh.s0 + sR); K = np.eye(4); K[:3, :3] = slerp(K0[:3, :3], J[:3, :3], clip); c0, c1 = (K0[:3, :3] @ sh.p0 + K0[:3, 3], J[:3, :3] @ sh.p0 + J[:3, 3]); K[:3, 3] = (1 - clip) * c0 + clip * c1 - K[:3, :3] @ sh.p0
            for side, q in (("Left", sL), ("Right", sR)):      # the shaft comes to a hand that could not reach it
                d = X[side + "UpperArm"] - K[:3, :3] @ sh.point(sh.s0 + q) - K[:3, 3]; far = np.linalg.norm(d) - REACH; K[:3, 3] += unit(d) * max(far, 0) * hold[side]
            K0 = K; sR = within("Right", sR, -1.6, 1.1); sL = within("Left", sL, -1.6, sR - .42) if hold["Left"] > .5 else sL; phi = dict(Right=comfy("Right", sR), Left=comfy("Left", sL))
        spin = np.radians(track(ROLL, t)); Kd = K.copy(); m = np.eye(4); q = [sh.point(sh.s0 + sR + w) for w in (-.2, -.1, 0, .1, .2)]; fist = np.mean(q, 0); m[:3, :3] = about(unit(q[4] - q[0]), spin); m[:3, 3] = fist - m[:3, :3] @ fist; Kd = K @ m      # what is drawn: the shaft turned in the fist
        for j, s in enumerate(("Right", "Left")):
            side = 1 if s == "Right" else -1; show = smooth(t / .7) * (1 - smooth((t - 2.75) / .6)) if s == "Left" else 0; open_ = up if s == "Left" else 0
            place = np.array((1.14 * side - .04, -.28, -.38)) * (1 - show) + np.array((-.80, .92, -.84)) * show; place = place * (1 - open_) + np.array((-1.35, .10, -.82)) * open_; place = place * (1 - own * (s == "Left")) + np.array((-1.28, .28, .12)) * own * (s == "Left"); q = chest[:3, :3] @ place + chest[:3, 3]
            g = K @ sh.hand(s, sR if s == "Right" else sL, phi[s]); h = hold[s]; close = smooth(h / .55); back = .16 * (1 - smooth((h - .15) / .4)); palm = unit(g[:3, :3] @ (sh.palm[s] - sh.at[s][0])) if h < .99 else np.zeros(3); wg = g[:3, :3] @ at[s + "Hand"] + g[:3, 3] + palm * back; wr = (1 - close) * q + close * wg; ax = unit(at[s + "Hand"] - at[s + "LowerArm"]); faced = chest[:3, :3] @ frame((-.12, 1, -.12), (1, .1, .15)) @ man.frames["LeftHand"].T
            def bent(w):
                M_ = np.eye(4); M_[:3, 3] = wr - at[s + "Hand"]; T = arm(man, G, X, s, M_, np.radians(w)); L = T[0][s + "LowerArm"]; rel = about(ax, -side * np.radians(75) * open_); rel = slerp(rel, L.T @ faced, show); rel = slerp(rel, L.T @ g[:3, :3], close); T[0][s + "Hand"] = L @ rel; return T[0], T[1], T[2], *wrist_of(man, s, L, L @ rel)
            sw = keep.get((s, "elbow")); tries = [(w, bent(w)) for w in np.r_[np.arange(-60, 61, 20), [] if sw is None else [sw - 6, sw, sw + 6]]]; cost = [v[4] ** 2 + v[3] ** 2 + 6 * max(abs(v[3]) - 1.2, 0) + (w / (60 - 35 * own)) ** 2 + (0 if sw is None else ((w - sw) / 110) ** 2) for w, v in tries]; w = tries[int(np.argmin(cost))][0]; sw = keep[s, "elbow"] = w if sw is None else sw + np.clip(.35 * (w - sw), -9, 9)
            T, Y, miss, tw, bend = bent(sw); off[i, j] = miss; wrist[i, j] = np.degrees((tw, bend)); on[i, j] = h; R.update(T); X.update(Y); R[s + "ForearmTwist"] = R[s + "LowerArm"] @ about(ax, (tw - still[s]) / 2); X[s + "ForearmTwist"] = X[s + "LowerArm"] + R[s + "LowerArm"] @ (at[s + "ForearmTwist"] - at[s + "LowerArm"])
            F = finger_turns(z, s, np.broadcast_to(amounts(s, t, h), 5), sh.under(sh.s0 + (sR if s == "Right" else sL)))
            for f in FINGERS:
                for k in (1, 2, 3): n = "%s%s%d" % (s, f, k); p = PARENT[n]; R[n] = R[p] @ F["%s%d" % (f, k)]; X[n] = X[p] + R[p] @ (at[n] - at[p])
        frames.append({n: np.c_[R[n], X[n] - R[n] @ at[n]] for n in PARENT}); shaft.append(Kd[:3])
    return man, sh, frames, np.array(shaft), off, wrist, on, B


if __name__ == "__main__":
    man, sh, fr, shaft, off, wrist, on, B = build(*sys.argv[1:3]); N = len(fr); grip = on > .98; print("wrist off its place while holding: %.3f at most; wrist twisted %.0f, bent %.0f degrees at most, in the middle %.0f and %.0f" % (off[grip].max(), np.abs(wrist[..., 0]).max(), wrist[..., 1].max(), np.median(np.abs(wrist[..., 0])), np.median(wrist[..., 1])))
    for j, s in enumerate(("right", "left")): b = np.flatnonzero((off[:, j] > .02) & grip[:, j]); w = np.flatnonzero(np.abs(wrist[:, j]).max(1) > 85); print("  %s: worst reach %.2f, out of reach at" % (s, off[grip[:, j], j].max()), sorted({round(i / FPS) for i in b.tolist()}), "| wrist over 85 degrees at", sorted({round(i / FPS) for i in w.tolist()}))
    tip = np.einsum("fij,kj->fki", shaft[..., :3], sh.P[::40]) + shaft[:, None, :, 3]; print("polearm lowest %.2f over the floor at %.1f s" % (tip[..., 1].min() - at_floor(man), tip[..., 1].min(1).argmin() / FPS))
    step = max((np.degrees(np.arccos(np.clip((np.trace(fr[i][n][:, :3].T @ fr[i - 1][n][:, :3]) - 1) / 2, -1, 1))), n, round(i / FPS, 2)) for i in range(1, N) for n in PARENT); big = sorted(((round(float(np.degrees(np.arccos(np.clip((np.trace(fr[i][n][:, :3].T @ fr[i - 1][n][:, :3]) - 1) / 2, -1, 1))))), n, round(i / FPS, 1)) for i in range(1, N) for n in ("RightHand", "LeftHand", "RightLowerArm", "LeftLowerArm", "RightUpperArm", "LeftUpperArm", "Chest")), reverse=True); print("quickest arm turns:", big[:10]); print("biggest turn in one picture: %.0f degrees, %s at %.2f s" % step)
    np.savez_compressed(sys.argv[3], joints=np.array([[f[n] for n in PARENT] for f in fr], "f4"), order=list(PARENT), rest=np.array([man.at[n] for n in PARENT]), shaft=shaft, on=on, wrist=wrist)
    if "cloth" not in sys.argv: sys.exit()
    c = json.load(open(sys.argv[2])); MAP = {"UpperTorso": "Chest", "Head": "Skull"}; limbs = np.array([[f[MAP.get(l, l)] if l != "Glaive" else shaft[i] for l in c["limbs"]] for i, f in enumerate(fr)]); A = cloth(c, limbs); rest = {b["name"]: np.array(b["at"]) for b in c["bones"]}; b = np.load(sys.argv[1]); cols = [str(x) for x in b["names"]] + [str(x) for x in b["order"]]; D = np.zeros((N, len(cols), 3, 4), "f4"); D[:, :, :, :3] = np.eye(3); done = set()
    for n in PARENT: k = cols.index("Sk_" + n) if "Sk_" + n in cols else cols.index(n); D[:, k] = [f[n] for f in fr]; done.add(k)
    for j in range(A.shape[1]):      # what the cloth moves: turned about its own rest place
        x = c["bones"][int(A[0, j, 0])]; R = A[:, j, 4:].reshape(-1, 3, 3); D[:, cols.index(x["name"]), :, :3] = R; D[:, cols.index(x["name"]), :, 3] = A[:, j, 1:4] / SCALE - R @ np.array(x["at"]); done.add(cols.index(x["name"]))
    left = [cols[k] for k in range(len(cols)) if k not in done and b["W"][:, k].any()]; assert not left, left
    np.savez_compressed(sys.argv[3], cloth=A, bones=[x["name"] for x in c["bones"]], D=D, cols=cols, done=sorted(done), shaft=shaft, fps=FPS, on=on, stands=np.array([b_[2] for b_ in B])); print("cloth rows", A.shape, "joints set", len(done), "of", len(cols))
