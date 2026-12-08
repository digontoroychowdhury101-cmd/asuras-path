"""(2026-11-13) Grandmaster Shen: his arms' skin at the shoulder seam and armpit, as the review x-ray sees it, cleared after joint_polish.

The validator and joint_polish judge an arm in his torso on the arm's skin samples that lay clear of the torso in the bind pose
(shen_lib.arm_torso_world, dense). The review x-ray (tools/blender/shen_import/review.py, SHEN_REVIEW_CLASH=UpperTorso with both arms) judges
every arm vertex of the real mesh in UpperTorso's distance field, the seam's skin included, and it plays each clip inside a shot that fades in
from Idle and back out to Idle (shots_fade.py: 0.2 s smoothstep, joint by joint). Seven phase 2 clips were past its 0.18 there with the
validator clean (windows-pass REPORT section 16). Clip.seam opts a clip in; this pass then also counts:
  - the x-ray's own measure (XRay below: review.py's rules on the same mesh data, xray_p<phase>.npz from tools/blender/shen_import/xray_dump.py;
    checked equal to review.py's logged depths), per arm, at its depth less x_delta;
  - the review shot's fade poses (Idle 0.6 s, the clip, Idle 0.8 s at 30 fps: the fade in draws clip frames 1-5 mixed with Idle, the fade out
    mixes the clip's last drawn frame into Idle), on the frame each is drawn from. Idle comes from review_idle_p<phase>.npz (write_idle()).
Stages, in Clip.seam's order:
  ("nudge", {x_delta, sigmas, target, mags, degs, slides})   every run of frames past the wall on one arm is cleared by the cheapest eased change found among: the arm's elbow swung
                  about its shoulder-wrist line, the fist (with the haft and both grips) moved along ARM_TORSO_DIRS, the lead hand's place
                  on the haft (lsl). Kept only if both arms meet TARGET over the run and are no deeper elsewhere, the arm-in-weapon, reach,
                  grip and wrist limits are joint_polish's, no upper arm turns more in a frame than max(30 deg, the bake's) + 1, no pop the
                  clip kept under its limit passes it, and the frames outside the change solve exactly as before.
  ("polish", {"slide": bool, "x_delta": float, "margin": float, "turn_cap": bool, "frames": (a, b)})   joint_polish's windows (SLSQP, POLISH_PAD 2 here), on the same
                  measures, with the lead hand's place as a ninth control when slide; with frames, only the frames from a to b past the wall open a window.
Either stage takes "cloth": True (2026-11-13): the x-ray then also counts the arm skin's cloth-bone weights (the left sleeve and ribbon, the
beard and coat edges: Cl_ bones, xray2_p<phase>.npz from xray_dump.py --cloth), each Cl_ bone riding its cloth point's anchor limb
(ShenClothData) as no cloth is simulated here. review.py deforms those weights with the game's cloth, so the Sk_-only measure misread
DeathblowVictim's left armpit at clip frame 19 (0.168 for the render's 0.180); this reads it 0.184, deeper than the render, on that shot.
And "gate": eps (2026-11-13): a vertex counts when any UpperTorso vertex within its nearest one's distance + eps is over 0.8 on Sk_UpperTorso,
not only the nearest. review.py counts by the nearest alone; with eps a window cannot clear a frame by moving a vertex a few thousandths
until a lighter torso vertex is nearest (a DeathblowVictim trial did, and rendered 0.181 where the solve read 0.167). Only the 16
nearest torso vertices are looked at (often more lie within eps), so this narrows that escape without closing it; the render's x-ray
(review.py, nearest alone) stays the judge.
  ("swing", {"side": "Left", "degs": {frame: deg}})   the arm's elbow turned deg about its shoulder-wrist line on each frame, from the
                  frames as they solve before it: a start on the far side of a ridge the polish cannot cross (DeathblowVictim's f19).
Nothing else in the bake changes, and a clip without Clip.seam bakes exactly as before.
"""
import copy
import math
import os
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
FALL = {"Sk_LFing1": "Sk_LeftHand", "Sk_LFing2": "Sk_LeftHand"}     # the left fingers ride the hand here (the cloth step turns them in game)
SEAM_PAD = 2
NUDGE_TARGET = 0.16
NUDGE_DEGS = (6.0, 12.0)
NUDGE_MAGS = (0.03, 0.06, 0.1)
NUDGE_SLIDES = (0.1, 0.2, 0.3, -0.1)
NUDGE_MAXPASS = 12
NUDGE_SIGMAS = (1.5, 2.5, 4.0)
STEP_FREE = 30.0
REVIEW_FPS, REVIEW_FADE, REVIEW_IDLE_IN = 30, 0.2, 0.6


class XRay:
    """review.py's arm x-ray: arm vertices inside UpperTorso's distance field past 0.03, only where the nearest UpperTorso vertex is over 0.8
    on Sk_UpperTorso, not counting vertices already inside in the bind pose; armature skinning with the weights normalised."""

    def __init__(self, phase, cloth=False, gate=0.0):
        from scipy.spatial import cKDTree
        d = np.load(ROOT / ("work/shen_import/xray%s_p%d.npz" % ("2" if cloth else "", phase)))
        self.P, self.G = d["P"], d["G"]
        W = d["W"]
        self.W = W / np.maximum(W.sum(1, keepdims=True), 1e-9)
        self.bones = [str(b) for b in d["bones"]]
        self.anchor = cloth_anchors(phase) if cloth else {}
        used = self.W.sum(0) > 0
        self.used = [i for i in range(len(self.bones)) if used[i]]
        sdf = np.load(ROOT / ("work/shen_import/sdf_p%d.npz" % phase))
        self.grid, self.lo, self.st = sdf["UpperTorso_grid"], sdf["UpperTorso_origin"], float(sdf["UpperTorso_step"])
        self.kd = cKDTree(d["TP"])
        self.tw = d["TW"]
        self.base = self._hit(self.P)[1]
        self.gate_eps = float(gate)     # after the bind pose's own count, which stays review.py's

    gate_eps = 0.0

    def subset(self, keep):
        o = copy.copy(self)
        o.P, o.G, o.W, o.base = self.P[keep], self.G[keep], self.W[keep], self.base[keep]
        used = o.W.sum(0) > 0
        o.used = [i for i in range(len(self.bones)) if used[i]]
        return o

    def side_depth(self, bones, fallback=None):
        d, hit = self.depth(bones, fallback, per_vertex=True)
        out = {}
        for s, m in (("Left", self.G < 3), ("Right", self.G >= 3)):
            h = hit & m
            out[s] = float(d[h].max()) if h.any() else 0.0
        return out

    def _depth(self, Q):
        q = (Q - self.lo) / self.st
        hi = np.array(self.grid.shape) - 1
        i0 = np.clip(np.floor(q).astype(int), 0, hi - 1)
        f = np.clip(q - i0, 0.0, 1.0)
        d = np.zeros(len(Q))
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    wgt = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                    d += wgt * self.grid[i0[:, 0] + dx, i0[:, 1] + dy, i0[:, 2] + dz]
        d[np.any((q < 0) | (q > hi), axis=1)] = 1.0
        return -d

    def _hit(self, Q):
        d = self._depth(Q)
        hit = d > 0.03
        idx = np.nonzero(hit)[0]
        if len(idx) and self.gate_eps > 0:
            dist, nn = self.kd.query(Q[idx], k=16)
            ok = ((dist <= dist[:, :1] + self.gate_eps) & (self.tw[nn] > 0.8)).any(1)
            hit[idx[~ok]] = False
        elif len(idx):
            _, nn = self.kd.query(Q[idx])
            hit[idx[self.tw[nn] <= 0.8]] = False
        return d, hit

    def posed(self, bones, fallback=None):
        X = np.zeros_like(self.P)
        for i in self.used:
            b = self.bones[i]
            if b in bones:
                R, t = bones[b]
            elif b in self.anchor:
                R, t = bones[self.anchor[b]]
            else:
                R, t = bones[fallback[b]]
            w = self.W[:, i]
            m = w > 0
            X[m] += w[m, None] * (self.P[m] @ R.T + t)
        return X

    def depth(self, bones, fallback=None, per_vertex=False):
        X = self.posed(bones, fallback)
        R, t = bones["Sk_UpperTorso"]
        d, hit = self._hit((X - t) @ R)
        hit &= ~self.base
        if per_vertex:
            return d, hit
        return (float(d[hit].max()) if hit.any() else 0.0), int(hit.sum())


_XRAY = {}


def xray(phase, cloth=False, gate=0.0):
    if (phase, cloth, gate) not in _XRAY:
        _XRAY[phase, cloth, gate] = XRay(phase, cloth, gate)
    return _XRAY[phase, cloth, gate]


def cloth_anchors(phase):
    """{Cl_<sheet>_<c>_<r>: Sk_<anchor limb>} from src/shared/ShenClothData.luau (each cloth point's anchor)."""
    import re
    text = (ROOT / "src/shared/ShenClothData.luau").read_text(encoding="utf-8")
    body = re.split(r"\nData\[(\d)\] = ", text)
    body = dict(zip(body[1::2], body[2::2]))[str(phase)]
    found = re.findall(r'sheet="(\w+)",c=(\d+),r=(\d+),at=\{[^}]*\},pin=\w+,anchor="(\w+)"', body)
    assert len(found) == body.count('sheet="'), "ShenClothData.luau's cloth point format changed; cloth_anchors needs updating"
    return {"Cl_%s_%s_%s" % (sh, c, r): "Sk_" + a for sh, c, r, a in found}


def bones_of(world):
    return {"Sk_" + p: (M[:3, :3], M[:3, 3]) for p, M in world.items()}


def np_world(w):
    return {k: np.asarray(v, float) for k, v in w.items()}


def _cb():
    import cloth_bake
    return cloth_bake


def _smooth(t):
    x = t / REVIEW_FADE
    return x * x * (3 - 2 * x)


def _at(worlds, length, t, loop):
    q = (t % length) if loop else min(t, length)
    f = q * REVIEW_FPS
    i0 = min(int(f), len(worlds) - 1)
    i1 = min(i0 + 1, len(worlds) - 1)
    fr = f - int(f)
    if fr < 1e-9:
        return worlds[i0]
    return _cb().lerp_pose(worlds[i0], worlds[i1], fr)


def write_idle(phase, baked):
    """Save Idle's baked worlds (a list of [t, local, world, ...] as Clip.bake returns) for the review fades: review_idle_p<phase>.npz."""
    names = list(baked[0][2].keys())
    np.savez(ROOT / ("work/shen_import/review_idle_p%d.npz" % phase), names=np.array(names),
             worlds=np.array([[np.asarray(o[2][k], float) for k in names] for o in baked]), times=np.array([float(o[0]) for o in baked]))


def _idle(phase):
    d = np.load(ROOT / ("work/shen_import/review_idle_p%d.npz" % phase))
    names = [str(x) for x in d["names"]]
    return [{k: d["worlds"][i, j] for j, k in enumerate(names)} for i in range(len(d["times"]))], float(d["times"][-1])


def review_extras(phase, length, n_frames):
    """{frame: [pose(world) -> world]}: the review shot's fade poses, on the clip frame each is drawn from."""
    cb = _cb()
    iw, ilen = _idle(phase)
    n = int(round(length * REVIEW_FPS))
    k_max = int(round(REVIEW_FADE * REVIEW_FPS))
    specs = [("in", k, _smooth(k / REVIEW_FPS), k / REVIEW_FPS) for k in range(1, k_max)] + \
            [("out", k, _smooth(k / REVIEW_FPS), (n - 1) / REVIEW_FPS) for k in range(1, k_max)]
    last_in = _at(iw, ilen, (int(round(REVIEW_IDLE_IN * REVIEW_FPS)) - 1) / REVIEW_FPS, True)
    out = {}
    for kind, k, u, t in specs:
        f = int(round(t * REVIEW_FPS))
        assert abs(t * REVIEW_FPS - f) < 1e-6 and f < n_frames
        if kind == "in":
            out.setdefault(f, []).append(lambda w, u=u: cb.fade_pose(last_in, np_world(w), u, phase))
        else:
            idle_k = _at(iw, ilen, k / REVIEW_FPS, True)
            out.setdefault(f, []).append(lambda w, u=u, idle_k=idle_k: cb.fade_pose(np_world(w), idle_k, u, phase))
    return out


class _Counting:
    """While active: shen_lib.arm_torso_world(..., dense=True) also counts the x-ray (xr, per arm, less delta)."""

    def __init__(self, L, xr, delta):
        self.L, self.xr, self.delta = L, xr, delta

    def __enter__(self):
        L, xr, delta = self.L, self.xr, self.delta
        self.orig = orig = L.arm_torso_world

        def counted(rg, world, pose=None, dense=False):
            r = orig(rg, world, pose, dense)
            if dense:
                x = xr.side_depth(bones_of(world), FALL)
                r = {s: max(r[s], x[s] - delta) for s in r}
            return r
        L.arm_torso_world = counted
        return self

    def __exit__(self, *a):
        self.L.arm_torso_world = self.orig


def _final(L, clip, ctrl, times):
    """Clip.bake()'s last solve, on a copy."""
    ctrl = copy.deepcopy(ctrl)
    out = []
    clip._side = {}
    for t, c in zip(times, ctrl):
        local, world, diag = clip.solve(c)
        out.append([t, local, world, diag, c])
    clip._side = None
    return out


def _subset(xr, base, extras, threshold):
    keep = np.zeros(len(xr.P), bool)
    for i, o in enumerate(base):
        for w in [o[2]] + [f_(o[2]) for f_ in extras.get(i, ())]:
            d, _h = xr.depth(bones_of(w), FALL, per_vertex=True)
            keep |= (d > threshold) & ~xr.base
    return xr.subset(keep)


def run(L, clip, ctrl, times):
    """Clip.seam's stages on ctrl (as joint_polish leaves it), in place. Returns a report per stage."""
    phase = 2 if "_P2_" in clip.name else 1
    report = []
    for stage, opts in clip.seam:
        base = _final(L, clip, ctrl, times)
        extras = review_extras(phase, base[-1][0], len(base))
        cloth, gate = bool(opts.get("cloth", False)), float(opts.get("gate", 0.0))
        if stage == "swing":
            report.append(("swing", swing_stage(L, clip, ctrl, opts)))
        elif stage == "nudge":
            xr = _subset(xray(phase, cloth, gate), base, extras, -0.1)
            with _Counting(L, xr, float(opts.get("x_delta", 0.0))):
                report.append(("nudge", nudge_stage(L, clip, ctrl, times, extras, opts)))
        elif stage == "polish":
            xr = _subset(xray(phase, cloth, gate), base, extras, -0.05)
            with _Counting(L, xr, float(opts.get("x_delta", 0.0))):
                report.append(("polish", polish_stage(L, clip, ctrl, times, extras, bool(opts.get("slide", False)), float(opts.get("margin", L.POLISH_MARGIN)),
                                                      bool(opts.get("turn_cap", False)), opts.get("frames"))))
        else:
            raise ValueError(stage)
    clip._seam = report
    return report


def swing_stage(L, clip, ctrl, opts):
    """The side's elbow pole (lpole/lelb, rpole) turned degs[frame] about that frame's shoulder-wrist line, as the frames solve before it."""
    rg = clip.rig
    side = opts["side"]
    _sides, worlds, _d, _m, _e = L._polish_sweep(clip, ctrl)
    out = {}
    for i, deg in sorted(opts["degs"].items()):
        w = worlds[i]
        sh = (w[side + "UpperArm"] @ np.append(rg.JOINT[side + "UpperArm"], 1))[:3]
        wr = (w[side + "Hand"] @ np.append(rg.JOINT[side + "Hand"], 1))[:3]
        k = ("rpole" if "rpole" in ctrl[i] else "relb") if side == "Right" else ("lpole" if "lpole" in ctrl[i] else "lelb")
        ctrl[i][k] = tuple(L.rodrigues(L.unit(wr - sh) * math.radians(deg)) @ np.asarray(ctrl[i][k], float))
        out[i] = deg
    print("shen_seam swing %s %s" % (side, out), flush=True)
    return dict(side=side, degs=out)


def polish_stage(L, clip, ctrl, times, extras, slide, margin, turn_cap=False, frames=None):
    from scipy.optimize import minimize
    n = len(ctrl)
    rg = clip.rig
    wall = L.ARM_TORSO_REST + L.TORSO_WALL

    def frame_depth(i, world):
        d = max(L.arm_torso_world(rg, world, dense=True).values())
        for f_ in extras.get(i, ()):
            d = max(d, max(L.arm_torso_world(rg, f_(world), dense=True).values()))
        return d

    def sweep():
        sides, worlds, depth, mids, entry = L._polish_sweep(clip, ctrl)
        return sides, worlds, [frame_depth(i, w) for i, w in enumerate(worlds)], mids, entry
    sides, worlds, depth, mids, entry = sweep()
    bad = sorted({i for i in range(1, n - 1) if depth[i] > wall} | {j for i in range(n - 1) if mids[i] > wall for j in (i, i + 1) if 0 < j < n - 1})
    if frames is not None:
        bad = [i for i in bad if frames[0] <= i <= frames[1]]
    runs = []
    for i in bad:
        if runs and i - runs[-1][1] <= 2 * SEAM_PAD:
            runs[-1][1] = i
        else:
            runs.append([i, i])
    report = []
    for a, b in runs:
        if report:
            sides, worlds, depth, mids, entry = sweep()
        A, B = max(0, a - SEAM_PAD), min(n - 1, b + SEAM_PAD)
        first = len(report)
        kw = dict(extras=extras, slide=slide, **({"turn_cap": True} if turn_cap else {}))
        report.append(L._polish_window(clip, ctrl, times, A, B, sides, worlds, depth, mids, entry, wall - margin, minimize, **kw))
        print("shen_seam polish %s" % report[-1], flush=True)
        if not report[-1]["kept"]:
            report.append(L._polish_window(clip, ctrl, times, A, B, sides, worlds, depth, mids, entry, wall - margin, minimize, elbows_only=True, **kw))
            print("shen_seam polish %s" % report[-1], flush=True)
        if not any(r["kept"] for r in report[first:]):
            sides, worlds, depth, mids, entry = sweep()
            report.append(L._polish_window(clip, ctrl, times, A, B, sides, worlds, depth, mids, entry, wall - margin, minimize, seed=True, **kw))
            print("shen_seam polish %s" % report[-1], flush=True)
    return report


def _upper_turns(worlds):
    out = []
    for i in range(1, len(worlds)):
        r = {}
        for s in ("Right", "Left"):
            A = worlds[i - 1]["UpperTorso"][:3, :3].T @ worlds[i - 1][s + "UpperArm"][:3, :3]
            B = worlds[i]["UpperTorso"][:3, :3].T @ worlds[i][s + "UpperArm"][:3, :3]
            r[s] = math.degrees(math.acos(float(np.clip((np.trace(A.T @ B) - 1) / 2, -1, 1))))
        out.append(r)
    return out


def nudge_stage(L, clip, ctrl, times, extras, opts=None):
    opts = opts or {}
    rg = clip.rig
    n = len(ctrl)
    wall = L.ARM_TORSO_REST + L.TORSO_WALL
    log = []
    for side in ("Right", "Left"):
        sides, worlds, _d, _m, _e = L._polish_sweep(clip, ctrl)

        def tor(i, world):
            t = L.arm_torso_world(rg, world, dense=True)[side]
            for f_ in extras.get(i, ()):
                t = max(t, L.arm_torso_world(rg, f_(world), dense=True)[side])
            return t
        depth = [tor(i, w) for i, w in enumerate(worlds)]
        mids = [L.arm_torso_world(rg, L.joint_mix(rg, worlds[i], worlds[i + 1], 0.5), dense=True)[side] for i in range(n - 1)]
        bad = sorted({i for i in range(1, n - 1) if depth[i] > wall} | {j for i in range(n - 1) if mids[i] > wall for j in (i, i + 1) if 0 < j < n - 1})
        runs = []
        for i in bad:
            if runs and i - runs[-1][1] <= 3:
                runs[-1][1] = i
            else:
                runs.append([i, i])
        for a, b in runs:
            sides, worlds, _d, _m, _e = L._polish_sweep(clip, ctrl)
            res = _nudge(L, clip, ctrl, times, extras, sides, worlds, _upper_turns(worlds), side, a, b, opts)
            log.append((side, a, b, res))
            print("shen_seam nudge %s f%d-%d: %s" % (side, a, b, res), flush=True)
    return log


def _nudge(L, clip, ctrl, times, extras, sides, worlds, turns0, side, a, b, opts):
    sigmas = tuple(opts.get("sigmas", NUDGE_SIGMAS))
    rg = clip.rig
    n = len(ctrl)
    key = "rpole" if side == "Right" else None
    ctrl0 = [dict(c) for c in ctrl]
    part_s, part_w = (side + "UpperArm", side + "Hand")
    target = float(opts.get("target", NUDGE_TARGET))

    def axis(i):
        w = worlds[i]
        sh = (w[part_s] @ np.append(rg.JOINT[part_s], 1))[:3]
        wr = (w[part_w] @ np.append(rg.JOINT[part_w], 1))[:3]
        return L.unit(wr - sh)
    contact = {i for i in range(n) if any(abs(times[i] - t) < L.TILT_NEAR_CONTACT for t in clip.contacts)}

    def apply(i, deg, v, dl=0.0):
        c = dict(ctrl0[i])
        if abs(dl) > 1e-9:
            c["lsl"] = float(c["lsl"]) + dl
        if abs(deg) > 1e-9:
            k = key or ("lpole" if "lpole" in c else "lelb")
            if k not in c:
                return None
            c[k] = tuple(L.rodrigues(axis(i) * math.radians(deg)) @ np.asarray(c[k], float))
        if v is not None and i not in contact and float(np.abs(v).max()) > 1e-9:
            c["rp"] = tuple(np.asarray(c["rp"], float) + worlds[i]["UpperTorso"][:3, :3] @ v)
        return c

    def measure(i, c):
        clip._side = dict(sides[i])
        local, world, diag = clip.solve(dict(c))
        clip._side = None
        tr = L.arm_torso_world(rg, world, dense=True)
        for f_ in extras.get(i, ()):
            t2 = L.arm_torso_world(rg, f_(world), dense=True)
            tr = {s_: max(tr[s_], t2[s_]) for s_ in tr}
        return dict(tor=tr, clash=float(L.held_clash(clip, c)), arm_reach=float(diag.get("arm_reach", 0.0)), left_grip=float(diag.get("left_grip", 0.0)),
                    left_reach=float(diag.get("left_reach", 0.0)), wrist=float(L.ZR.angle_of(local["RightHand"][:3, :3])),
                    lwrist=float(L.ZR.angle_of(local["LeftHand"][:3, :3]))), world
    other = "Left" if side == "Right" else "Right"
    base = {}

    def check(i, m, in_run):
        bm = base[i]
        own_lim = target if in_run else max(target, bm["tor"][side])
        return [k for k, bad in (("own%.3f" % m["tor"][side], m["tor"][side] > own_lim), ("other", m["tor"][other] > max(target, bm["tor"][other]) + 1e-6),
                                 ("clash%.3f/%.3f" % (m["clash"], bm["clash"]), m["clash"] > max(L.CLASH_GRAZE, bm["clash"]) + 0.005),
                                 ("reach", m["arm_reach"] > max(0.02, bm["arm_reach"]) + 0.02), ("lgrip", m["left_grip"] > max(0.05, bm["left_grip"]) + 0.02),
                                 ("lreach", m["left_reach"] > max(0.05, bm["left_reach"]) + 0.02),
                                 ("wrist%.0f/%.0f" % (m["wrist"], bm["wrist"]), m["wrist"] > max(95.0, bm["wrist"])),
                                 ("lwrist", m["lwrist"] > max(95.0, bm["lwrist"]))) if bad]
    degs = [0.0] + [sg * d for d in opts.get("degs", NUDGE_DEGS) for sg in (1, -1)]
    slides = [0.0] + list(opts.get("slides", NUDGE_SLIDES))
    vecs = [None] + [L.ARM_TORSO_DIRS[j] * mg for mg in opts.get("mags", NUDGE_MAGS) for j in range(len(L.ARM_TORSO_DIRS))]
    cands = sorted(((abs(d) / 30.0 + (0.0 if v is None else float(np.linalg.norm(v)) / 0.1) + abs(dl) / 0.3, d, v, dl) for d in degs for v in vecs for dl in slides
                    if abs(d) > 0 or v is not None or abs(dl) > 0), key=lambda r: r[0])
    tried, screened = 0, 0
    for i in range(max(1, a - 12), min(n - 1, b + 13)):
        base[i] = measure(i, ctrl0[i])[0]
    run_ = list(range(a, b + 1))
    passing = []
    for cost, d, v, dl in cands:
        if len(passing) >= NUDGE_MAXPASS:
            break
        screened += 1
        fine = True
        for i in run_:
            c = apply(i, d, v, dl)
            if c is None or check(i, measure(i, c)[0], True):
                fine = False
                break
        if fine:
            passing.append((cost, d, v, dl))
    solved0 = L._solved(clip, ctrl, times)
    p0 = L.bake_pops(clip, solved0)
    for cost, d, v, dl in passing:
        for sigma in sigmas:
            tried += 1
            span = int(math.ceil(2.5 * sigma))
            frames = [i for i in range(max(1, a - span), min(n - 1, b + span + 1))]
            prof = {i: 1.0 if a <= i <= b else math.exp(-0.5 * ((i - (a if i < a else b)) / sigma) ** 2) for i in frames}
            ok, trial, W2 = True, {}, {}
            for i in frames:
                c = apply(i, d * prof[i], None if v is None else v * prof[i], dl * prof[i])
                m, w = measure(i, c)
                if check(i, m, a <= i <= b):
                    ok = False
                    break
                trial[i], W2[i] = c, w
            if not ok:
                continue
            Wall = [W2.get(i, worlds[i]) for i in range(n)]
            lo, hi = max(0, frames[0] - 1), min(n - 1, frames[-1] + 1)
            if any(max(L.arm_torso_world(rg, L.joint_mix(rg, Wall[i], Wall[i + 1], 0.5), dense=True).values()) > target + 0.01 for i in range(lo, hi)):
                continue
            t1 = _upper_turns(Wall)
            if any(t1[i][s_] > max(STEP_FREE, turns0[i][s_]) + 1.0 for i in range(lo, hi) for s_ in ("Right", "Left")):
                continue
            new = [dict(c) for c in ctrl]
            for i in frames:
                new[i] = trial[i]
            solved1 = L._solved(clip, new, times)
            outside = [i for i in range(n) if i not in frames and any(not np.allclose(np.asarray(solved0[i][2][p]), np.asarray(solved1[i][2][p]), atol=1e-7) for p in solved0[i][2])]
            p1 = L.bake_pops(clip, solved1)
            popped = [k for k in L.POP_LIMIT if p1[k][0] > max(p0[k][0], L.POP_LIMIT[k]) + 1e-6]
            if outside or popped:
                continue
            for i in frames:
                ctrl[i].clear()
                ctrl[i].update(trial[i])
            return dict(kept=True, sigma=sigma, deg=d, fist=None if v is None else np.round(v, 3).tolist(), slide=dl, frames=(frames[0], frames[-1]), screened=screened,
                        tried=tried, depth=(round(max(base[i]["tor"][side] for i in run_), 3), round(max(measure(i, trial[i])[0]["tor"][side] for i in run_), 3)))
    return dict(kept=False, screened=screened, passing=len(passing), tried=tried, depth0=round(max(base[i]["tor"][side] for i in run_), 3))


# ---------------------------------------------------------------------------------------------------- xswing (2026-12-08)
# Clip.xswing {"target": x}: after the bake's last solve, wherever the review x-ray (XRay above, on the frame and on the review shot's fades
# drawn from it) reads an arm deeper than target less XSWING_MARGIN, that arm's elbow is turned about its shoulder-wrist line. The shoulder
# and the hand stay where they were, so the weapon, both grips, the contacts, the legs and the markers do not move, and only the upper arm's
# and the hand's local rotations change: a rotation at the shoulder and at the wrist, nothing translated or scaled (the creator's joint-chain
# rule of 5 Dec). The turn on each frame is one of XSWING_STEP degree steps up to XSWING_MAX, chosen over each run past the line and
# XSWING_PAD frames either side together (a dynamic programme: the depth past the line first, then the turn's size, its change from frame to
# frame and that change's change, so it eases in and out), never more than XSWING_RATE from one frame to the next. A turn is refused where it
# takes the validator's measure of that arm in his torso past max(the wall, what it was), on the frame or halfway to a neighbour, the wrist
# past max(XSWING_WRIST, what it was), the arm further into the weapon (past CLASH_GRAZE), or the upper arm turning more in a frame than
# max(STEP_FREE, what it did) + 1. An arm whose turns leave validate() with a problem it did not have, or any of its arm measures past
# max(the limit, what it was), is put back as it was.
XSWING_STEP = 5.0       # degrees between the elbow turns tried on a frame
XSWING_MAX = 60.0       # the most an elbow turns about its shoulder-wrist line
XSWING_RATE = 10.0      # the most that turn changes between two frames
XSWING_PAD = 6          # frames a turn has to ease in before a run past the line, and out after it
XSWING_MARGIN = 0.008   # under the clip's line at the bake: the export's thinned keys (decimate, TOL_DEG 0.6) read a few thousandths deeper
XSWING_WRIST = 95.0     # a wrist the turn may take this far, or no further than it was (validate allows WRIST_LIMIT)


def swing_world(L, rg, world, side, deg):
    """world with the side's upper arm and forearm turned deg about the shoulder-wrist line: the elbow swings, the shoulder and the hand stay
    where they were (relocal reads the upper arm's and the hand's new local rotations back)."""
    if abs(deg) < 1e-9:
        return world
    ua, la, hd = side + "UpperArm", side + "LowerArm", side + "Hand"
    S = (world[ua] @ np.append(rg.JOINT[ua], 1))[:3]
    P = (world[hd] @ np.append(rg.JOINT[hd], 1))[:3]
    R = L.rodrigues(L.unit(P - S) * math.radians(deg))
    M = np.eye(4)
    M[:3, :3] = R
    M[:3, 3] = S - R @ S
    out = dict(world)
    out[ua] = M @ np.asarray(world[ua], float)
    out[la] = M @ np.asarray(world[la], float)
    return out


def relocal(L, rg, local, world, side):
    """local with the side's upper arm and hand read back from world as rg.pivoted composes them: rotations about their joints."""
    out = dict(local)
    for bone, parent in ((side + "UpperArm", rg.PARENT[side + "UpperArm"]), (side + "Hand", side + "LowerArm")):
        j = np.asarray(rg.JOINT[bone], float)
        M = L.homog(None, -j) @ np.linalg.inv(np.asarray(world[parent], float)) @ np.asarray(world[bone], float) @ L.homog(None, j)
        assert float(np.abs(M[:3, 3]).max()) < 1e-6, (bone, M[:3, 3])
        out[bone] = L.homog(M[:3, :3])
    return out


def _held(rg, w):
    G = w["Glaive"]
    place = (G[:3, :3], G[:3, 3] + G[:3, :3] @ rg.WGRIP)
    return rg.WDENSE @ G[:3, :3].T + place[1], place, (w["UpperTorso"][:3, :3], (w["UpperTorso"] @ np.append(rg.JOINT["UpperTorso"], 1))[:3])


def _arm(L, rg, w, side, held):
    """What an elbow turn can change: the arm's skin in his torso (validate's dense measure), its wrist, the arm in the weapon (held_clash's)."""
    ua, la, hd = side + "UpperArm", side + "LowerArm", side + "Hand"
    j = [(w[k] @ np.append(rg.JOINT[k], 1))[:3] for k in (ua, la, hd)]
    P, place, chest = held
    return (L.arm_torso_world(rg, w, dense=True)[side], float(L.ZR.angle_of(w[la][:3, :3].T @ w[hd][:3, :3])),
            float(L.arm_clash(rg, side, j[0], j[1], j[2], P, w[ua][:3, :3], w[la][:3, :3], place, w[hd][:3, :3], chest)))


def _turn(wa, wb, side):
    A = wa["UpperTorso"][:3, :3].T @ wa[side + "UpperArm"][:3, :3]
    B = wb["UpperTorso"][:3, :3].T @ wb[side + "UpperArm"][:3, :3]
    return math.degrees(math.acos(float(np.clip((np.trace(A.T @ B) - 1) / 2, -1, 1))))


def _xswing_window(L, clip, worlds, side, a, b, line, xdepth, fixed=()):
    """The turn on frames a..b (none before a or after b, nor on the frames in fixed): (degrees per frame, deepest past the line before,
    after)."""
    rg = clip.rig
    n = len(worlds)
    g = np.arange(-XSWING_MAX, XSWING_MAX + 1e-9, XSWING_STEP)
    K = len(g)
    z = int(np.argmin(np.abs(g)))
    wall = L.ARM_TORSO_REST + L.TORSO_WALL
    frames = list(range(a, b + 1))
    m = len(frames)
    node = np.full((m, K), np.inf)
    over = np.zeros((m, K))
    sw = [[None] * K for _ in range(m)]
    for r, i in enumerate(frames):
        held = _held(rg, worlds[i])
        d0, wr0, c0 = _arm(L, rg, worlds[i], side, held)
        for k in range(K):
            if k != z and i in fixed:
                continue
            w = swing_world(L, rg, worlds[i], side, g[k])
            if k != z:
                d, wr, c = _arm(L, rg, w, side, held)
                if d > max(wall, d0) + 1e-6 or wr > max(XSWING_WRIST, wr0) + 1e-6 or c > max(L.CLASH_GRAZE, c0) + 0.005:
                    continue
            over[r, k] = max(0.0, xdepth(i, w) - line)
            node[r, k] = 1e6 * over[r, k] ** 2 + (g[k] / 45.0) ** 2
            sw[r][k] = w

    def step(wa_list, wb_list, i):
        """Cost of each turn pair between frames i - 1 and i (inf where refused)."""
        P = np.full((len(wa_list), len(wb_list)), np.inf)
        mid0 = L.arm_torso_world(rg, L.joint_mix(rg, worlds[i - 1], worlds[i], 0.5), dense=True)[side]
        turn0 = _turn(worlds[i - 1], worlds[i], side)
        for k1, wa in enumerate(wa_list):
            if wa is None:
                continue
            for k2, wb in enumerate(wb_list):
                if wb is None:
                    continue
                d1 = g[k1] if len(wa_list) == K else 0.0
                d2 = g[k2] if len(wb_list) == K else 0.0
                if abs(d2 - d1) > XSWING_RATE + 1e-9:
                    continue
                if abs(d1) > 1e-9 or abs(d2) > 1e-9:
                    if L.arm_torso_world(rg, L.joint_mix(rg, wa, wb, 0.5), dense=True)[side] > max(wall, mid0) + 1e-6:
                        continue
                    if _turn(wa, wb, side) > max(STEP_FREE, turn0) + 1.0:
                        continue
                P[k1, k2] = 0.5 * ((d2 - d1) / 10.0) ** 2
        return P

    A = ((g[None, None, :] - 2.0 * g[None, :, None] + g[:, None, None]) / 5.0) ** 2     # A[k1, k2, k3]: the turn's change of change
    V = np.full((K, K), np.inf)
    if a > 0:
        V[z, :] = node[0] + step([worlds[a - 1]], sw[0], a)[0] + (g / 5.0) ** 2
    else:
        V[np.arange(K), np.arange(K)] = node[0]     # nothing before the clip's first frame: taken as turned as it is
    back = []
    for r in range(1, m):
        T = V[:, :, None] + A
        best = T.argmin(0)
        V = np.take_along_axis(T, best[None], 0)[0] + step(sw[r - 1], sw[r], frames[r]) + node[r][None, :]
        back.append(best)
    if b < n - 1:
        F = V + step(sw[m - 1], [worlds[b + 1]], b + 1)[:, 0][None, :] + A[:, :, z] + (g[None, :] / 5.0) ** 2
    else:
        F = V
    k1, k2 = np.unravel_index(int(np.argmin(F)), F.shape)
    if not np.isfinite(F[k1, k2]):
        return np.zeros(m), float(over[:, z].max()), float(over[:, z].max())
    seq = [0] * m
    seq[m - 1] = int(k2)
    if m >= 2:
        seq[m - 2] = int(k1)
    for r in range(m - 1, 1, -1):
        seq[r - 2] = int(back[r - 1][seq[r - 1], seq[r]])
    return g[seq], float(over[:, z].max()), float(max(over[r, k] for r, k in enumerate(seq)))


PIN_LINE = 0.15     # (2026-12-08) the review x-ray a pinned end's arms are turned clear of (clear_pinned): one line for every clip sharing the pose


def _pin_fades(phase):
    """(2026-12-08) The review's fades between a pinned pose and Idle, as review_extras draws them from a clip's ends: the pose fading out to
    Idle (from a last frame) and Idle's fade-in pose fading into it (into a first frame), each step of REVIEW_FADE. world -> world."""
    cb = _cb()
    iw, ilen = _idle(phase)
    last_in = _at(iw, ilen, (int(round(REVIEW_IDLE_IN * REVIEW_FPS)) - 1) / REVIEW_FPS, True)
    out = []
    for k in range(1, int(round(REVIEW_FADE * REVIEW_FPS))):
        u = _smooth(k / REVIEW_FPS)
        idle_k = _at(iw, ilen, k / REVIEW_FPS, True)
        out.append(lambda w, u=u, idle_k=idle_k: cb.fade_pose(w, idle_k, u, phase))
        out.append(lambda w, u=u: cb.fade_pose(last_in, w, u, phase))
    return out


def clear_pinned(L, clip, c):
    """(2026-12-08) shen_lib.pin_reference's controls c (phase 2: the x-ray's data is phase 2's), each arm's elbow pole turned about its
    shoulder-wrist line (as swing_stage turns it) by the least of the XSWING_STEP steps up to XSWING_MAX that takes that arm's review x-ray to
    PIN_LINE, or to the shallowest it reaches: on the pose and on its fades to and from Idle (_pin_fades), since the game fades the pose both
    ways (PostureBreak ends into Idle; Deathblow Victim fades in from Idle when the blow lands after PostureBreak has ended). A turn that takes
    the validator's measure of the arm in his torso past max(the wall, before), the wrist past max(XSWING_WRIST, before) or the arm further
    into the weapon is refused. Depends on c alone, so every clip pinned to the same pose gets the same turn. Returns (controls, {side:
    (degrees, x-ray before, after)})."""
    rg = clip.rig
    if rg.phase != 2:
        return c, {}
    xr = xray(2)
    wall = L.ARM_TORSO_REST + L.TORSO_WALL
    fades = _pin_fades(2)

    def depth(w, side):
        return max([xr.side_depth(bones_of(w), FALL)[side]] + [xr.side_depth(bones_of(f_(w)), FALL)[side] for f_ in fades])

    def world_of(cc):
        keep = clip._side
        clip._side = {}
        try:
            return np_world(clip.solve(dict(cc))[1])
        finally:
            clip._side = keep
    out = dict(c)
    report = {}
    for side in ("Left", "Right"):
        w0 = world_of(out)
        x0 = depth(w0, side)
        if x0 <= PIN_LINE:
            continue
        ua, hd = side + "UpperArm", side + "Hand"
        key = ("rpole" if "rpole" in out else "relb") if side == "Right" else ("lpole" if "lpole" in out else "lelb")
        axis = L.unit((w0[hd] @ np.append(rg.JOINT[hd], 1))[:3] - (w0[ua] @ np.append(rg.JOINT[ua], 1))[:3])
        d0, wr0, c0 = _arm(L, rg, w0, side, _held(rg, w0))
        best = (x0, 0.0, None)
        for deg in sorted(np.arange(-XSWING_MAX, XSWING_MAX + 1e-9, XSWING_STEP), key=lambda d: (abs(d), d)):
            if abs(deg) < 1e-9:
                continue
            trial = dict(out)
            trial[key] = tuple(L.rodrigues(axis * math.radians(deg)) @ np.asarray(out[key], float))
            w = world_of(trial)
            d, wr, cl = _arm(L, rg, w, side, _held(rg, w))
            if d > max(wall, d0) + 1e-6 or wr > max(XSWING_WRIST, wr0) + 1e-6 or cl > max(L.CLASH_GRAZE, c0) + 0.005:
                continue
            x = depth(w, side)
            if x < best[0] - 1e-6:
                best = (x, float(deg), trial)
            if x <= PIN_LINE:
                break
        if best[2] is not None:
            out = best[2]
        report[side] = (best[1], round(x0, 3), round(best[0], 3))
    print("shen_seam clear_pinned %s: %s" % (clip.name, report), flush=True)
    return out, report


_ARM_STATS = ("arm_in_torso_%s", "arm_in_torso_entry_%s", "wrist_%s", "weapon_in_arm_%s", "in_weapon_arm_%s")


def _arm_stats_ok(L, before, after, side):
    s = side.lower()
    wall = L.ARM_TORSO_REST + L.TORSO_WALL
    lim = {"arm_in_torso_%s": wall, "arm_in_torso_entry_%s": wall, "wrist_%s": XSWING_WRIST, "weapon_in_arm_%s": L.CLASH_GRAZE + 0.005,
           "in_weapon_arm_%s": 0.005}
    bad = [k % s for k in _ARM_STATS if after.get(k % s, 0.0) > max(lim[k], before.get(k % s, 0.0)) + 1e-6]
    k = "arm_in_torso_between_" + s
    if after.get(k, (0.0, 0))[0] > max(wall, before.get(k, (0.0, 0))[0]) + 1e-6:
        bad.append(k)
    return bad


def xswing(L, clip, out, opts):
    """Clip.xswing on the bake's last solve (out: [t, local, world, diag, c] per frame), in place. Returns a report per arm."""
    import re
    rg = clip.rig
    phase = rg.phase
    line = float(opts["target"]) - float(opts.get("margin", XSWING_MARGIN))
    n = len(out)
    worlds = [np_world(o[2]) for o in out]
    extras = review_extras(phase, float(out[-1][0]), n)
    full = xray(phase)
    turns = {}
    report = {}
    fixed = {0 for e in clip.pin_ends if e == "start"} | {n - 1 for e in clip.pin_ends if e == "end"}     # a pinned end stays as pinned
    for side in ("Left", "Right"):
        xr = full.subset(full.G < 3 if side == "Left" else full.G >= 3)

        def xdepth(i, w, xr=xr, side=side):
            v = xr.side_depth(bones_of(w), FALL)[side]
            for f_ in extras.get(i, ()):
                v = max(v, xr.side_depth(bones_of(f_(w)), FALL)[side])
            return v
        x0 = [xdepth(i, worlds[i]) for i in range(n)]
        bad = [i for i in range(n) if x0[i] > line]
        runs = []
        for i in bad:
            if runs and i - runs[-1][1] <= 2 * XSWING_PAD + 1:
                runs[-1][1] = i
            else:
                runs.append([i, i])
        th = np.zeros(n)
        wins = []
        for a0, b0 in runs:
            a, b = max(0, a0 - XSWING_PAD), min(n - 1, b0 + XSWING_PAD)
            prof, o0, o1 = _xswing_window(L, clip, worlds, side, a, b, line, xdepth, fixed)
            th[a:b + 1] = prof
            wins.append(dict(frames=(a, b), past=(round(o0, 3), round(o1, 3)), most=float(np.abs(prof).max())))
        x1 = [xdepth(i, swing_world(L, rg, worlds[i], side, th[i])) if abs(th[i]) > 1e-9 else x0[i] for i in range(n)]
        turns[side] = th
        report[side] = dict(line=round(line, 3), before=round(max(x0), 3), after=round(max(x1), 3), windows=wins,
                            turns={i: float(th[i]) for i in range(n) if abs(th[i]) > 1e-9}, deepest_after=int(np.argmax(x1)))

    def apply(sides):
        new = []
        for i, o in enumerate(out):
            w, loc = dict(o[2]), dict(o[1])
            for s in sides:
                if abs(turns[s][i]) > 1e-9:
                    w = swing_world(L, rg, np_world(w), s, turns[s][i])
                    loc = relocal(L, rg, loc, w, s)
            new.append([o[0], loc, w, o[3], o[4]])
        return new

    norm = lambda p: re.sub(r"[-+]?\d+(\.\d+)?", "#", p)     # noqa: E731  a problem's kind, its numbers left out
    stats0, problems0 = L.validate(clip, out)
    keep = [s for s in ("Left", "Right") if report[s]["turns"]]
    while keep:
        trial = apply(keep)
        stats1, problems1 = L.validate(clip, trial)
        new_problems = sorted({norm(p) for p in problems1} - {norm(p) for p in problems0})
        worse = {s: _arm_stats_ok(L, stats0, stats1, s) for s in keep}
        if not new_problems and not any(worse.values()):
            for i in range(n):
                out[i][1], out[i][2] = trial[i][1], trial[i][2]
            break
        # put back the arm whose measures got worse (both, if neither alone is named)
        drop = [s for s in keep if worse[s]] or list(keep)
        for s in drop:
            report[s]["refused"] = dict(problems=new_problems, worse=worse[s])
        keep = [s for s in keep if s not in drop]
    for s in ("Left", "Right"):
        report[s]["kept"] = s in keep
        print("shen_seam xswing %s %s: %s" % (clip.name, s, {k: v for k, v in report[s].items() if k != "turns"}), flush=True)
        if report[s]["turns"]:
            print("  turns %s" % " ".join("f%d:%+.0f" % (i, d) for i, d in sorted(report[s]["turns"].items())), flush=True)
    clip._xswing = report
    return report


if __name__ == "__main__":
    # py tools/animation/opening_cast/shen_seam.py idle PHASE : bake Idle with the repo code and write review_idle_p<phase>.npz (the review fades' Idle)
    import sys
    sys.path.insert(0, str(ROOT / "tools/animation/opening_cast"))
    sys.path.insert(0, str(ROOT / "tools/animation/general_zhao"))
    os.chdir(ROOT)
    assert sys.argv[1] == "idle", sys.argv
    import shen_clips
    ph = int(sys.argv[2])
    clip = next(c for c in shen_clips.library() if c.name == "GrandmasterShen_P%d_Idle" % ph)
    write_idle(ph, clip.bake())
    print("review_idle_p%d.npz written" % ph)
