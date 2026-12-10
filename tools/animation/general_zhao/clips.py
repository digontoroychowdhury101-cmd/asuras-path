"""General Zhao's clip library: key poses and every clip, with exact contact timing from the server sources.

Timing sources
- Boss specials: src/shared/BossAttackCatalog.luau (Zhao, Bull) windups and Repeats/Interval; a clip's contact times
  equal the nominal impacts at an undeferred start. Playback re-times to each cue's `impact` (BossAnimations).
- Guandao moves: src/simulation/WeaponSchema.luau through Tempo (scalar 1.4, 60 Hz): contact at StartupSeconds,
  active window to StartupSeconds + ActiveSeconds, clip length TotalSeconds.
- Transform: BossDuo's 2 s cinematic state (Characters.Cinematic(survivor, 2)); Enrage shot 1.1 s + 0.35 s blend.

Controls (clip.py): root/rootR (LowerTorso offset and turn), chest (waist), neck + look (stabilised gaze), grip/dir/edge
(RightHand frame = the guandao), s (front hand along the shaft, negative toward the blade), lf/rf (feet: x, z, lift,
yaw, pitch), elbow and knee poles. Roblox root space: +X right, +Y up, -Z forward, template scale 1.
"""
import math

import numpy as np

import rig
from clip import Clip, merged

FPS = 60
GUANDAO = {  # WeaponSchema.resolveTiming frames at 60 Hz: startup, active, recovery, total
    "Guandao_L1": (9, 4, 11, 24), "Guandao_L2": (9, 4, 12, 25), "Guandao_L3": (11, 4, 16, 31),
    "Guandao_Heavy": (23, 4, 23, 50), "Guandao_Running": (13, 4, 19, 36), "Guandao_Art": (19, 11, 24, 54),
}
LOOK = "GeneralZhao"
# Travel moves: the server holds the root until Depart, then carries it to the impact in one hop (BossMotion), so a
# clip keeps both feet planted through the anticipation, leaves the ground at Depart and lands on the contact. Same
# table as the Ox's (opening_cast/bull_clips.py DEPART); TRAVEL_CLIPS.md has the derivation.
DEPART = {"Pursuit": 0.6, "LightningSpear": 0.4, "ThunderQuickstep": 0.6, "IronCharge": 0.95}


def fk(t, lf, rf, ease="inout"):
    """One sparse feet key (owns both feet): explicit lift, so the flight is authored, not inferred."""
    return (t, {"lf": lf, "rf": rf, "_feet": True}, ease)


def sec(frames):
    return frames / FPS


def unitv(*a):
    v = np.array(a[0] if len(a) == 1 else a, float)
    return tuple(v / np.linalg.norm(v))


def aim(grip, tip):
    return unitv(np.asarray(tip, float) - np.asarray(grip, float))


def yawdir(deg, pitch=0.0):
    """Unit direction yawed `deg` left of forward (-Z) and pitched up `pitch` degrees."""
    y, p = math.radians(deg), math.radians(pitch)
    return (-math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p))


# ------------------------------------------------------------------------------------------------ key poses
GUARD_GRIP = (1.0, -0.6, -0.4)  # 0.3 further forward since the 9 Dec re-sign: the chest now leans toward the haft
GUARD = dict(root=(0.05, -0.34, 0.06), rootR=(3, -30, 0), chest=(6, -26, 0), neck=(0, 0, 0), lookW=0.9,
             grip=GUARD_GRIP, dir=aim(GUARD_GRIP, (-0.35, 1.25, -8.6)), edge=(0.3, 1, 0), roll=0,
             s=-1.6, sMin=-2.6, sMax=-0.7, lroll=0, lfree=0.0, larm=(4, 0, -6), lfore=(10, 0, 0), lhand=(0, 0, 0),
             lf=(-0.62, -0.75, 0, 12, 0), rf=(0.85, 0.72, 0, 42, 0),
             # left elbow out and a little forward, so the forearm reaches round in front of the belly to the haft
             relb=(1, -0.4, 0.8), lelb=(-1, -0.3, -0.5), lknee=(0.1, 0, -1), rknee=(0.4, 0, -1))
FEET = dict(lf=GUARD["lf"], rf=GUARD["rf"])
FREE_LEFT = dict(lfree=1.0, larm=(6, 0, -8), lfore=(14, 0, 0), lhand=(0, 0, 0))


def pose(**kw):
    return merged(GUARD, kw)


def at(base, **kw):
    return merged(base, kw)


def foot(f, dx=0.0, dz=0.0, lift=None, yaw=None, pitch=None):
    return (f[0] + dx, f[1] + dz, f[2] if lift is None else lift, f[3] if yaw is None else yaw,
            f[4] if pitch is None else pitch)


def key_name(action, oath=False):
    return "%s_P1_%s%s" % (LOOK, "Oath_" if oath else "", action)


def melee_markers(contact, active_end, trail_lead=0.06, extra=()):
    return [(max(0.0, contact - trail_lead), "TrailOn", "1"), (contact, "ImpactFX", "1"),
            (active_end, "TrailOff", "1"), (active_end, "Recovery", "")] + list(extra)


# ------------------------------------------------------------------------------------------------ footwork
def gait(length, velocity, duty, phases, lift, neutral, yaw=None, pitch_off=-16.0, samples=30):
    """In-place cycle: a planted foot travels backward at exactly `velocity` (root space, scale 1); the swing foot
    arcs forward. Returns dense lf/rf keys (linear) that loop seamlessly."""
    V = np.array(velocity, float)
    keys = {}
    for side in ("lf", "rf"):
        x0, z0, _, yw, _ = neutral[side]
        p0 = np.array([x0, z0])
        half = V * duty * length / 2
        out = []
        n = int(samples * length / 0.5)
        for i in range(n + 1):
            t = length * i / n
            u = ((t / length) + phases[side]) % 1.0
            if u < duty:
                p = p0 + half - V * (u * length)
                h, pt = 0.0, 0.0
            else:
                w = (u - duty) / (1 - duty)
                e = w * w * (3 - 2 * w)
                p = (p0 - half) + (2 * half) * e
                h = lift * math.sin(math.pi * w)
                pt = pitch_off * math.sin(math.pi * min(1.0, w * 1.6)) if w < 0.62 else 0.0
            out.append((t, {side: (float(p[0]), float(p[1]), h, yw if yaw is None else yaw, pt), "_feet": True}, "linear"))
        keys[side] = out
    return keys["lf"] + keys["rf"]


def footwork(length, steps, start, end=None, theta=None, shift=None, lift=0.32, samples=60):
    """One-shot footwork with planted feet fixed on the ground while the root turns (theta(t), degrees, +left) or
    travels (shift(t) -> (dx, dz) root displacement, scale 1). steps: {side: [(lift_t, plant_t, target_pose)]} where
    the target is the root-space foot at the clip's end root (defaults to `end` or `start`)."""
    theta = theta or (lambda t: 0.0)
    shift = shift or (lambda t: (0.0, 0.0))
    end = end or start

    def to_world(p, t):
        R = rig.ry(theta(t))
        d = shift(t)
        w = R @ np.array([p[0], 0, p[1]])
        return np.array([w[0] + d[0], w[2] + d[1]]), p[3] + theta(t)

    def to_root(w, wyaw, t):
        R = rig.ry(-theta(t))
        d = shift(t)
        r = R @ np.array([w[0] - d[0], 0, w[1] - d[1]])
        return (float(r[0]), float(r[2])), wyaw - theta(t)

    out = []
    n = int(samples * length)
    for side in ("lf", "rf"):
        plan = sorted(steps.get(side, []), key=lambda s: s[0])
        world, wyaw = to_world(start[side], 0.0)
        pitch0 = start[side][4]
        seg = 0
        for i in range(n + 1):
            t = length * i / n
            while seg < len(plan) and t > plan[seg][1]:
                tgt = plan[seg][2] if plan[seg][2] is not None else end[side]
                world, wyaw = to_world(tgt, plan[seg][1])
                seg += 1
            if seg < len(plan) and plan[seg][0] <= t <= plan[seg][1]:
                t0, t1, tgt = plan[seg]
                tgt = tgt if tgt is not None else end[side]
                a, ay = to_root(world, wyaw, t)
                bw, byaw = to_world(tgt, t1)
                b, by = to_root(bw, byaw, t)
                w = (t - t0) / max(t1 - t0, 1e-6)
                e = w * w * (3 - 2 * w)
                p = (a[0] + (b[0] - a[0]) * e, a[1] + (b[1] - a[1]) * e)
                y = ay + (by - ay) * e
                h = lift * math.sin(math.pi * w)
                pt = -14 * math.sin(math.pi * min(1.0, w * 1.6)) if w < 0.62 else 0.0
                out.append((t, {side: (p[0], p[1], h, y, pt), "_feet": True}, "linear"))
            else:
                p, y = to_root(world, wyaw, t)
                out.append((t, {side: (p[0], p[1], 0.0, y, pitch0 if seg == 0 else 0.0), "_feet": True}, "linear"))
    return out


def smooth(a, b, length):
    return lambda t: a + (b - a) * (lambda u: u * u * (3 - 2 * u))(min(1.0, max(0.0, t / length)))


# ------------------------------------------------------------------------------------------------ oath layer
def oath_layer(c, t, clip):
    """Oath of the Fallen posture: lower centre, chest and head pressed forward, tighter grip (front hand closer to
    the rear hand). Timing is untouched."""
    c = dict(c)
    c["root"] = (c["root"][0], c["root"][1] - 0.12, c["root"][2] + 0.02)
    c["chest"] = (c["chest"][0] + 3, c["chest"][1], c["chest"][2])
    c["neck"] = (c["neck"][0] - 3, c["neck"][1], c["neck"][2])  # the neck keeps rig.euler's sign: negative dips the head
    g = c["grip"]
    c["grip"] = (g[0], g[1] - 0.12, g[2] + 0.02)  # the hands move with the centre (held up, the wrists break over)
    c["s"] = min(c["sMax"], c["s"] + 0.3)
    # the elbows keep their keyed poles: turned in, the rear forearm lines up with the haft and the wrist breaks
    return c


def oath(clip, name_action):
    import copy
    o = Clip(key_name(name_action, oath=True), clip.length, copy.deepcopy(clip.keys), loop=clip.loop, priority=clip.priority,
             markers=clip.markers, contacts=clip.contacts, notes="Oath posture layer over %s: lower centre, chest "
             "and head forward, tighter two-hand grip; timing identical." % clip.name,
             hook="NEW: BossAnimationRules tries <Look>_P1_Oath_<Action> first while AsuraBossEnraged is set",
             timing=clip.timing, base=clip.base, layers=clip.layers + [oath_layer], ground=clip.ground,
             velocity=clip.velocity, preview=clip.preview, group="Oath", action=name_action, wiring="needs-hook")
    return o


# ------------------------------------------------------------------------------------------------ resolver clips
def idle():
    inhale = at(GUARD, root=add3(GUARD["root"], (0, 0.025, 0)), chest=(7.5, -26, 0), grip=add3(GUARD_GRIP, (0, 0.02, 0)))
    shift = at(GUARD, root=(0.13, -0.36, 0.08), rootR=(3, -28, 0), chest=(6, -27, 0.8),
               grip=add3(GUARD_GRIP, (0.02, -0.02, 0.02)))
    return Clip(key_name("Idle"), 4.0, [
        (0.0, GUARD, "inout"), (1.0, inhale, "inout"), (2.0, GUARD, "inout"), (2.7, shift, "inout"),
        (3.4, GUARD, "inout"),
    ], loop=True, priority="Idle", group="Resolver", action="Idle", timing="Authored loop (no gameplay timing)",
        hook="BossAnimations.sync -> resolve(Idle); existing", preview=(0, 1.0, 2.7),
        notes="Guarded two-handed stance: breath at 1.0 s, weight onto the rear foot at 2.7 s; the point stays on "
              "the opponent's throat.")


def add3(a, b):
    return tuple(x + y for x, y in zip(a, b))


def strike():
    """Ordinary-attack fallback for any move without its own clip: rising-then-falling diagonal cut, contact 0.5 s."""
    raise_ = pose(root=(0.05, -0.3, 0.12), rootR=(2, -36, 0), chest=(-4, -34, 0), grip=(0.95, 0.65, 0.35),
                  dir=yawdir(-30, 62), edge=(0, 0, -1), s=-1.3,
                  lelb=(-0.6, -1, 0.3))  # elbow hangs under the raised haft
    cut = pose(root=(0.0, -0.5, -0.2), rootR=(6, -12, 0), chest=(14, 4, 0), grip=(0.55, -0.4, -0.95),
               dir=yawdir(10, -8), edge=(-0.4, -1, 0), s=-1.2,
               lf=foot(GUARD["lf"], dz=-0.35))
    follow = at(cut, dir=yawdir(55, -8), chest=(16, 26, 0), rootR=(6, 4, 0), grip=(0.35, -0.3, -0.8), edge=(-0.6, -0.2, 0.8))
    return Clip(key_name("Strike"), 1.2, [
        (0.0, GUARD, "inout"), (0.32, raise_, "out"), (0.40, at(raise_, chest=(-6, -38, 0)), "inout"),
        (0.46, {"grip": (1.0, -0.05, -0.75)}, "in"),
        (0.48, {"grip": (0.8, -0.22, -0.86), "chest": (4, -14, 0)}, "linear"),  # breakdown: since the 9 Dec re-sign the chest folds forward into the cut, which popped the hand
        (0.50, cut, "out"),  # hands drive forward as the blade drops (0.62, follow, "out"),
        (0.82, {"grip": (0.8, -0.15, -0.75), "dir": yawdir(30, 70)}, "inout"),  # back up and over
        (1.2, GUARD, "inout"),
    ], contacts=(0.5,), group="Resolver", action="Strike", preview=(0, 0.32, 0.5, 0.62, 1.2),
        markers=melee_markers(0.5, 0.58, 0.1, [(0.5, "FootstepL", "Plant")]),
        timing="Fallback: contact 0.5 s; BossAnimations re-times the contact to the cue's impact",
        hook="resolve(<move>) falls back to <Look>_P1_Strike; existing",
        notes="Diagonal cut from high right; returns naturally to guard.")


def pursuit():
    """BossTactics gap closer (Kind Leap, Motion Lunge, windup 1.0, radius 18): a leaping overhead chop. Strike's raise
    and cut, given a crouch, a bound and a landing; contact 1.0 s. The server holds him until Depart (0.6 s)."""
    d = DEPART["Pursuit"]
    raise_ = pose(root=(0.05, -0.3, 0.12), rootR=(-2, -36, 0), chest=(4, -34, 0), grip=(0.95, 0.65, 0.35),
                  dir=yawdir(-30, 62), edge=(0, 0, -1), s=-1.3, lelb=(-0.6, -1, 0.3))
    # pitch: positive folds him forward, negative arches him back (clip.forward negates it for rig.euler)
    gather = at(raise_, root=(0.06, -0.72, 0.2), rootR=(4, -34, 0), chest=(10, -36, 0), dir=yawdir(-30, 70))
    load = at(gather, root=(0.06, -0.86, 0.26), chest=(16, -38, 0), dir=yawdir(-30, 76))  # blade cocked further back
    apex = at(raise_, root=(0.05, -0.42, 0.1), rootR=(-4, -36, 0), chest=(-8, -38, 0))  # arched, blade high
    cut = pose(root=(0.0, -0.62, -0.2), rootR=(8, -12, 0), chest=(10, 4, 0), grip=(0.78, -0.4, -1.1),
               dir=yawdir(10, -8), edge=(-0.4, -1, 0), s=-1.2)
    absorb = at(cut, root=(0.0, -0.7, -0.22), chest=(12, 6, 0))
    keys = [(0.0, GUARD, "inout"), (0.30, gather, "inout"), (0.52, load, "inout"),
            (d, at(load, root=(0.06, -0.7, 0.22)), "in"),                  # the server lets go: legs fire
            (d + 0.2, apex, "out"),                                         # airborne, arched, blade high
            (0.94, {"grip": (1.0, -0.05, -0.75), "chest": (4, -20, 0), "root": (0.03, -0.5, -0.05)}, "in"),
            (1.0, cut, "snap"),                                             # IMPACT: lands on the chop
            (1.12, absorb, "out"),
            (1.40, {"grip": (0.8, -0.15, -0.75), "dir": yawdir(30, 70), "chest": (2, -14, 0)}, "inout"),  # back up and over
            (1.62, at(GUARD, root=(0.04, -0.44, 0.02)), "inout"), (1.9, GUARD, "inout")]
    G_L, G_R = GUARD["lf"], GUARD["rf"]
    plant = foot(G_L, dz=-0.6)
    keys += [fk(0.0, G_L, G_R), fk(0.30, G_L, foot(G_R, pitch=-10)), fk(0.52, G_L, foot(G_R, pitch=-22)),
             fk(d, G_L, foot(G_R, pitch=-28), "in"),
             fk(d + 0.2, foot(G_L, dz=-0.2, lift=0.45, pitch=-6), foot(G_R, dz=0.1, lift=0.5, pitch=-18), "out"),
             fk(0.94, foot(G_L, dz=-0.5, lift=0.12, pitch=0), foot(G_R, lift=0.28, pitch=-10)),
             fk(1.0, plant, foot(G_R, lift=0.1, pitch=-6), "in"),
             fk(1.1, plant, G_R, "in"), fk(1.45, plant, G_R), fk(1.7, G_L, G_R), fk(1.9, G_L, G_R)]
    return Clip(key_name("Pursuit"), 1.9, keys, contacts=(1.0,), group="Resolver", action="Pursuit",
                preview=(0, 0.3, 0.6, 0.8, 0.94, 1.0, 1.12, 1.4, 1.9),
                markers=[(0.3, "Charge", "Pursuit"), (0.6, "FootstepR", "Launch"), (0.94, "TrailOn", "1"),
                         (1.0, "ImpactFX", "1"), (1.0, "FootstepL", "Plant"), (1.1, "FootstepR", "Plant"),
                         (1.12, "TrailOff", "1"), (1.4, "Recovery", "")],
                timing="BossTactics Pursuit: Kind Leap, Motion Lunge, windup 1.0; Depart 0.6 (TRAVEL_CLIPS.md)",
                hook="resolve(Pursuit) = GeneralZhao_P1_Pursuit (was the Strike fallback, played over a glide)",
                wiring="needs-id",
                notes="Crouches with the blade cocked high while the server holds him, springs at 0.6 s, arches in "
                      "the air and lands on the overhead chop at 1.0 s, front foot first; absorbs, recovers to guard.")


def lightning_spear():
    """Three perilous thrusts: windup 0.8 s, impacts 0.8 / 1.5 / 2.2 s (Interval 0.7). Counter: Deflect."""
    def coil(depth=0.0):
        g = (0.95, -0.55, 0.55 + depth)
        return pose(root=(0.06, -0.58, 0.18), rootR=(2, -36, 0), chest=(9, -30, 0), grip=g,
                    dir=aim(g, (0.1, 0.55, -8.6)), edge=(0, 1, 0), s=-2.3, sMin=-2.7, sMax=-1.0)

    def thrust(depth, aim_y, drop=0.0):
        # the hips drive the thrust; hands low and long so the haft runs under the ribs (0.2 further out since the 9 Dec
        # re-sign: the forward lean brings the ribs down onto a haft on the centre line)
        g = (0.75, -0.58 - drop, -1.4 - depth)
        # the pelvis pitches forward; the chest stays upright over the haft (a forward fold lays the ribs on it)
        return pose(root=(0.0, -0.66, -0.4 - depth * 0.25), rootR=(4, -18, 0), chest=(-4, -14, 0), grip=g,
                    dir=aim(g, (0.0, aim_y, -10.0)), edge=(0, 1, 0), s=-0.9, sMin=-2.7, sMax=-0.75,
                    lf=foot(GUARD["lf"], dz=-0.6 - depth * 0.5), rf=foot(GUARD["rf"], pitch=-12))

    def recoil(y=0.0):
        g = (0.9, -0.55 + y, 0.2)
        return at(coil(), root=(0.05, -0.56, 0.06), grip=g, dir=aim(g, (0.1, 0.95 + y, -8.6)), chest=(4, -26, 0),
                  s=-2.0, lf=foot(GUARD["lf"], dz=-0.6))

    d = DEPART["LightningSpear"]
    keys = [
        (0.0, GUARD, "inout"),
        (0.30, coil(), "inout"),                                        # point aligned, stance compressed
        (d, at(coil(0.12), root=(0.06, -0.6, 0.22)), "inout"),          # loaded: the server lets go here
        (d + 0.2, at(coil(0.12), root=(0.04, -0.44, 0.1), chest=(4, -28, 0)), "out"),  # airborne, point level
        (0.68, at(coil(0.12), root=(0.03, -0.52, 0.0), chest=(7, -24, 0)), "inout"),  # the thrust gets 0.12 s
        (0.80, at(thrust(0.04, 0.5), chest=(-9, -14, 0)), "snap"),  # IMPACT 1 (throat), lands on the front foot
        (0.96, recoil(), "out"),
        (1.30, coil(0.12), "inout"),
        (1.50, at(thrust(0.08, 0.05), chest=(-9, -14, 0)), "snap"),  # IMPACT 2 (belly); chest upright over the flatter haft
        (1.66, recoil(-0.05), "out"),
        (2.00, at(coil(0.2), root=(0.06, -0.6, 0.22)), "inout"),
        (2.20, thrust(0.3, 0.45), "snap"),                              # IMPACT 3, full lunge
        (2.42, at(thrust(0.3, -0.5), chest=(4, -12, 0)), "out"),       # over-extended: blade dips
        (2.66, thrust(0.2, -0.45), "inout"),
        (2.82, at(GUARD, root=(0.05, -0.42, 0.0)), "inout"),
        (3.00, GUARD, "inout"),
    ]
    G_L, G_R = GUARD["lf"], GUARD["rf"]
    plant = foot(G_L, dz=-0.6)
    keys += [
        fk(0.0, G_L, G_R), fk(0.30, G_L, foot(G_R, pitch=-10)),
        fk(d, G_L, foot(G_R, pitch=-24)),                                # rear heel up: push-off, toe still planted
        fk(d + 0.2, foot(G_L, dz=-0.35, lift=0.42, pitch=-6), foot(G_R, dz=0.1, lift=0.4, pitch=-18), "out"),
        fk(0.74, foot(G_L, dz=-0.55, lift=0.1, pitch=0), foot(G_R, lift=0.22, pitch=-10)),
        fk(0.80, plant, foot(G_R, lift=0.06, pitch=-12), "in"),           # front foot lands on the first thrust
        fk(0.88, plant, foot(G_R, pitch=-12), "in"),
        fk(0.96, plant, G_R), fk(1.30, plant, G_R), fk(1.50, plant, foot(G_R, pitch=-12), "snap"),
        fk(1.66, plant, G_R, "out"), fk(2.00, plant, G_R),
        fk(2.08, foot(G_L, dz=-0.85, lift=0.3, pitch=-8), G_R, "in"),
        fk(2.20, foot(G_L, dz=-1.1), foot(G_R, pitch=-12), "snap"),
        fk(2.42, foot(G_L, dz=-1.1), foot(G_R, pitch=-12), "out"), fk(2.66, foot(G_L, dz=-1.1), foot(G_R, pitch=-12)),
        fk(2.82, foot(G_L, dz=-0.5, lift=0.28, pitch=-8), G_R), fk(3.00, G_L, G_R),
    ]
    return Clip(key_name("LightningSpear"), 3.0, keys, contacts=(0.8, 1.5, 2.2), group="Resolver",
                action="LightningSpear", preview=(0.0, 0.3, 0.4, 0.6, 0.68, 0.8, 0.96, 1.5, 2.2, 2.42, 3.0),
                markers=[(0.05, "Charge", "Spear"), (0.4, "FootstepR", "Launch"), (0.62, "TrailOn", "1"), (0.8, "ImpactFX", "1"), (0.8, "FootstepL", "Stamp"),
                         (0.96, "TrailOff", "1"), (1.3, "TrailOn", "2"), (1.5, "ImpactFX", "2"), (1.66, "TrailOff", "2"),
                         (2.0, "TrailOn", "3"), (2.2, "ImpactFX", "3"), (2.2, "FootstepL", "Stamp"), (2.42, "TrailOff", "3"),
                         (2.42, "Recovery", "Punish"), (2.94, "FootstepL", "Return")],
                timing="BossAttackCatalog Zhao.LightningSpear: windup 0.8, Repeats 3, Interval 0.7",
                hook="Telegraph cue per pulse -> BossAnimations.action; NEW: one track phase-locked to each pulse's "
                     "impact (no restart on repeats)", wiring="needs-hook",
                notes="Point aligned and stance compressed by 0.3 s with both feet planted while the server holds him; "
                      "at 0.4 s (Depart) he springs, flies level with the point and lands on the front foot with the "
                      "first thrust. The rear hand drives the shaft through the "
                      "guiding front hand; distinct recoil between impacts; the third thrust over-extends with the "
                      "blade dipping (punishable 2.42-2.8 s).")


def thunder_quickstep():
    """Advancing charge (ShieldCharge kind, Motion Lunge): windup 1.0 s, contact 1.0 s. Counter: Evade."""
    low_g = (1.15, -0.95, 0.75)
    low = pose(root=(0.1, -0.78, 0.25), rootR=(2, -44, 0), chest=(14, -30, 0), grip=low_g,
               dir=aim(low_g, (4.0, -2.4, 7.0)), edge=(0, 0, -1), s=-1.1, sMax=-0.7, lfree=1.0,
               larm=(30, 0, -25), lfore=(40, 0, 0), lhand=(0, 0, 0),
               lf=foot(GUARD["lf"], dx=-0.1, dz=-0.1), rf=foot(GUARD["rf"], dx=0.1, dz=0.25, pitch=-10))
    load = at(low, root=(0.12, -0.84, 0.32), chest=(18, -32, 0), rf=foot(GUARD["rf"], dx=0.1, dz=0.25, pitch=-22))
    drive = at(low, root=(0.0, -0.7, -0.35), rootR=(2, -30, 0), chest=(20, -22, 0),
               grip=(1.0, -0.85, 0.35), dir=aim((1.0, -0.85, 0.35), (3.5, -2.0, 6.0)))
    hit_g = (0.35, -0.2, -1.05)
    # the rising diagonal finish uncoils up and back: the fold of the approach and flight opens out on the cut
    hit = pose(root=(-0.05, -0.62, -0.3), rootR=(-6, 8, 0), chest=(-8, 22, -4), grip=hit_g,
               dir=unitv(-0.5, 0.48, -0.72), edge=(-0.55, 0.6, 0.55), s=-1.2, sMax=-0.7, lfree=0.0)
    # 0.1 further forward since the 9 Dec re-sign: the turned chest leans toward the haft
    follow = at(hit, chest=(-4, 34, -6), grip=(0.05, 0.1, -0.95), dir=unitv(-0.8, 0.5, -0.33), edge=(-0.4, 0.4, 0.8))
    stop = at(GUARD, root=(0.05, -0.55, 0.0), chest=(4, -20, 0))
    # the blade rises and goes over (shaft upright beside the right hip) on its way to trailing behind: a polearm
    # this long cannot swing through the side without its butt crossing the body
    swing_g = (1.3, -0.35, -0.3)
    swing = at(low, grip=swing_g, dir=unitv(0.12, 1.0, 0.15), edge=(0, 0, -1), root=(0.06, -0.5, 0.1),
               chest=(2, -20, 0), lfree=0.7)
    d = DEPART["ThunderQuickstep"]
    keys = [(0.0, GUARD, "inout"), (0.16, swing, "inout"), (0.33, low, "out"), (0.52, load, "inout"),
            (d, at(load, root=(0.1, -0.8, 0.26)), "in"),             # the server lets go: rear leg fires
            (0.76, {"grip": (1.5, -0.95, 0.22)}, "inout"),           # hand out: the butt met his belly
            (d + 0.22, drive, "out"),                                 # airborne, centre low and forward
            (0.92, {"lfree": 0.0}, "inout"),
            # the trailing blade rises upright beside his right shoulder (butt down by the hip), not over his head
            # (the elbow tucks down behind the rising haft, so the wrist does not break as the blade flips up; since
            # the 9 Dec re-sign)
            (0.94, {"grip": (1.15, -0.45, -0.6), "dir": unitv(0.35, 0.92, -0.15), "edge": (0, 0, -1),
                    "relb": (0.4, -0.7, 1.0)}, "in"),
            (1.0, hit, "snap"), (1.16, follow, "out"), (1.45, stop, "inout"), (1.8, GUARD, "inout")]
    # from the guard stance he settles low (two small steps) and loads the rear foot; both feet leave at Depart, the
    # right foot comes through in the air and lands in front on the cut, the left lands a beat later
    G_L, G_R = GUARD["lf"], GUARD["rf"]
    set_l, set_r = foot(G_L, dx=-0.1, dz=-0.1), foot(G_R, dx=0.1, dz=0.25)
    front_r, land_l = foot(G_L, dx=1.2, dz=-0.2, yaw=30), foot(G_L, dz=-0.4)
    feet = footwork(0.4, {"rf": [(0.15, 0.32, set_r)], "lf": [(0.05, 0.2, set_l)]}, start=FEET,
                    end=dict(lf=set_l, rf=set_r), lift=0.38)
    feet += [fk(0.52, set_l, foot(set_r, pitch=-22)), fk(d, set_l, foot(set_r, pitch=-28), "in"),
             fk(d + 0.2, foot(G_L, dx=-0.05, dz=-0.35, lift=0.4, pitch=-10), (0.8, 0.05, 0.45, 36, -12), "out"),
             fk(0.94, foot(G_L, dz=-0.35, lift=0.2, pitch=-6), foot(front_r, dz=0.1, lift=0.1), "inout"),
             fk(1.0, foot(G_L, dz=-0.38, lift=0.1, pitch=-4), front_r, "in"),
             fk(1.1, land_l, front_r, "in"), fk(1.45, land_l, front_r),
             fk(1.62, G_L, front_r), fk(1.8, G_L, G_R)]
    return Clip(key_name("ThunderQuickstep"), 1.8, keys + feet, contacts=(1.0,), group="Resolver",
                action="ThunderQuickstep", preview=(0, 0.33, 0.52, 0.6, 0.82, 0.94, 1.0, 1.16, 1.45, 1.8),
                markers=[(0.3, "Charge", "Quickstep"), (0.6, "FootstepR", "Launch"), (0.84, "TrailOn", "1"),
                         (1.0, "ImpactFX", "1"), (1.0, "FootstepR", "Plant"), (1.1, "FootstepL", "Plant"),
                         (1.2, "TrailOff", "1"), (1.45, "Recovery", "")],
                timing="BossAttackCatalog Zhao.ThunderQuickstep: windup 1.0 (ShieldCharge, Motion Lunge)",
                hook="Telegraph cue -> BossAnimations.action; NEW: contact phase-locked to the cue's impact",
                wiring="needs-hook",
                notes="Lowered centre with the blade trailing low behind, rear foot loads, explosive drive at 0.6 s "
                      "(Depart: the server carries him in one bound, both feet off the ground), rising diagonal guandao finish across the body, controlled stop. No teleport.")


def transform():
    """Oath of the Fallen: 2.0 s BossDuo cinematic state; Enrage shot 1.1 s + 0.35 s blend; Action4."""
    lowered_g = (1.2, -0.85, -0.6)  # out and forward since the 9 Dec re-sign: the turning chest met the butt
    ack = pose(root=(0.02, -0.22, 0.05), rootR=(0, -18, 0), chest=(4, -10, 0), lookW=0.0, neck=(-14, 48, 0),
               grip=lowered_g, dir=aim(lowered_g, (0.6, -3.0, -7.2)), edge=(0, 1, 0), s=-1.5)
    bow = at(ack, neck=(-24, 30, 0), chest=(10, -6, 0))
    grip_g = (1.0, -0.7, -0.7)  # out and forward since the 9 Dec re-sign: the forward-leaning chest met the butt
    tighten = pose(root=(0.05, -0.6, 0.1), rootR=(4, -24, 0), chest=(12, -18, 0), lookW=0.6, neck=(-6, 0, 0),
                   grip=grip_g, dir=aim(grip_g, (0.0, -1.4, -8.4)), edge=(0, 1, 0), s=-1.1,
                   lf=foot(GUARD["lf"], dx=-0.15, dz=-0.1), rf=foot(GUARD["rf"], dx=0.1))
    up_g = (0.55, -0.35, -0.85)
    gather = pose(root=(0.03, -0.62, 0.05), rootR=(2, -10, 0), chest=(-4, -6, 0), lookW=0.9,
                  grip=up_g, dir=unitv(-0.06, 1, 0.06), edge=(0, 0, -1), s=-0.9, sMax=-0.6,
                  lf=foot(GUARD["lf"], dx=-0.15, dz=-0.1), rf=foot(GUARD["rf"], dx=0.1))
    surge = at(gather, chest=(-7, -6, 0), root=(0.03, -0.56, 0.05))
    ready = at(GUARD, root=(0.05, -0.48, 0.08), chest=(11, -26, 0))
    keys = [(0.0, GUARD, "inout"), (0.3, ack, "inout"), (0.62, bow, "inout"),
            (0.82, {"grip": (1.15, -0.65, -0.85)}, "inout"),  # the haft rises in front of him, not through his chest
            (0.95, tighten, "inout"),
            (1.25, gather, "inout"), (1.52, surge, "inout"), (1.66, at(ready, chest=(14, -24, 0)), "snap"),
            (2.0, ready, "settle")]
    return Clip(key_name("Transform"), 2.0, keys, priority="Action4", group="Resolver", action="Transform",
                preview=(0, 0.3, 0.62, 0.95, 1.25, 1.52, 1.66, 2.0),
                markers=[(0.3, "Acknowledge", "Partner"), (0.95, "Charge", "Oath"), (1.25, "OathGather", ""),
                         (1.66, "ImpactFX", "OathRelease"), (1.66, "FootstepL", "Stamp"), (2.0, "Recovery", "")],
                timing="BossDuo: Cinematic(survivor, 2); BossHandoff Enrage shot 1.1 s + Blend 0.35 s",
                hook="BossEnrage cue -> BossAnimations.action(transform); existing (Action4)",
                notes="0-0.62 head turns to the fallen partner and bows; 0.95 grip tightens, stance lowers; "
                      "1.25-1.52 guandao upright before the chest diamond, power gathers; 1.66 release into the "
                      "oath guard (seen from the gameplay camera after the 1.45 s shot+blend); ready by 2.0 s.")


def iron_charge():
    """Inherited from the Iron Bull on the oath: windup 1.5 s, contact 1.5 s (ShieldCharge, Lunge). Counter: Evade."""
    bar_g = (1.05, -0.45, -0.95)
    bar = pose(root=(0.05, -0.72, 0.2), rootR=(6, -14, 0), chest=(14, -8, 0), grip=bar_g,
               dir=unitv(-1, 0.06, -0.12), edge=(0, 0, -1), s=-2.2, sMin=-2.6, sMax=-1.4,
               lf=foot(GUARD["lf"], dx=-0.1), rf=foot(GUARD["rf"], dz=0.2, pitch=-14))
    brace = at(bar, root=(0.05, -0.8, 0.3), chest=(18, -10, 0), rf=foot(GUARD["rf"], dz=0.2, pitch=-24))
    ram = at(bar, root=(0.0, -0.66, -0.4), chest=(22, -4, 0), grip=(0.95, -0.4, -1.65), rootR=(8, -6, 0))
    d = DEPART["IronCharge"]
    keys = [(0.0, GUARD, "inout"), (0.42, bar, "inout"), (0.86, brace, "inout"),
            (d, at(brace, root=(0.05, -0.76, 0.26)), "in"),                    # the server lets go: he hurls himself
            (d + 0.27, at(bar, root=(0.02, -0.5, 0.02), chest=(16, -8, 0)), "out"),  # flight, bar braced
            (1.42, at(bar, root=(0.02, -0.62, -0.12), chest=(20, -6, 0)), "inout"),
            (1.5, ram, "snap"), (1.75, at(ram, chest=(14, -6, 0), grip=(0.95, -0.45, -1.35)), "out"),
            (2.3, GUARD, "inout")]
    # from the guard stance he settles into a braced stance (two small steps); both feet leave at Depart, the right
    # foot comes through and lands in front on the ram, the left a beat later
    G_L, G_R = GUARD["lf"], GUARD["rf"]
    set_l, set_r = foot(G_L, dx=-0.1), foot(G_R, dz=0.2)
    front_r, land_l = foot(G_L, dx=1.25, dz=-0.15, yaw=25), foot(G_L, dz=-0.45)
    feet = footwork(0.4, {"rf": [(0.15, 0.32, set_r)], "lf": [(0.05, 0.2, set_l)]}, start=FEET,
                    end=dict(lf=set_l, rf=set_r))
    feet += [fk(0.86, set_l, foot(set_r, pitch=-24)), fk(d, set_l, foot(set_r, pitch=-28), "in"),
             fk(d + 0.25, foot(G_L, dz=-0.25, lift=0.5, pitch=-8), (0.75, -0.1, 0.55, 32, -14), "out"),
             fk(1.42, foot(G_L, dz=-0.4, lift=0.16, pitch=-4), foot(front_r, dz=0.1, lift=0.12)),
             fk(1.5, foot(G_L, dz=-0.43, lift=0.06, pitch=-2), front_r, "in"),
             fk(1.58, land_l, front_r, "in"), fk(1.9, land_l, front_r),
             fk(2.1, G_L, front_r), fk(2.3, G_L, G_R)]
    return Clip(key_name("IronCharge"), 2.3, keys + feet, contacts=(1.5,), group="Resolver", action="IronCharge",
                preview=(0, 0.42, 0.86, 0.95, 1.22, 1.42, 1.5, 1.75, 2.3),
                markers=[(0.2, "Charge", "Iron"), (0.95, "FootstepR", "Launch"), (1.3, "TrailOn", "1"),
                         (1.5, "ImpactFX", "Iron"), (1.42, "FootstepR", "Plant"), (1.58, "FootstepL", "Plant"),
                         (1.75, "TrailOff", "1"), (1.75, "Recovery", "")],
                timing="BossAttackCatalog Bull.IronCharge: windup 1.5 (ShieldCharge, Motion Lunge), via BossDuo enrage",
                hook="Telegraph cue -> resolve(IronCharge) = GeneralZhao_P1_IronCharge; resolver key exists, needs id",
                wiring="needs-id",
                notes="The haft becomes a battering bar across the chest, wide grip; he holds braced and planted while the "
                      "server waits, then at 0.95 s (Depart) hurls himself in one heavy bound, landing on the ram; the blade stays to his left so the silhouette remains Zhao's, not the Bull's.")


def colossal_hammer():
    """Inherited: windup 1.8 s, slam at 1.8 s; server shockwave from his position. Counter: Air Glide."""
    lift_g = (0.75, 0.55, -0.55)
    lift = pose(root=(0.03, -0.18, 0.0), rootR=(0, -14, 0), chest=(-8, -10, 0), grip=lift_g,
                dir=unitv(0.02, 1, 0.12), edge=(0, 0, -1), s=-1.0, sMax=-0.7,
                lf=foot(GUARD["lf"], dx=-0.2, dz=0.2), rf=foot(GUARD["rf"], dx=0.05, dz=-0.15))
    apex_g = (0.55, 1.05, -0.45)
    apex = at(lift, grip=apex_g, chest=(-12, -6, 0), root=(0.03, -0.1, 0.0), dir=unitv(0.0, 1, 0.18))
    slam_g = (0.9, -1.4, -0.65)  # the push carries it out beside the lead foot (the doctor's reach repair clamps it)
    slam = pose(root=(0.0, -1.0, -0.15), rootR=(14, -8, 0), chest=(26, -4, 0), lookW=0.7, grip=slam_g,
                dir=unitv(0.2, 1, 0.0), edge=(0, 0, -1), s=-1.0, sMax=-0.7,  # leans out, clear of the folding chest and the thigh
                lf=foot(GUARD["lf"], dx=-0.45, dz=-0.05), rf=foot(GUARD["rf"], dx=0.25, dz=0.1))
    keys = [(0.0, GUARD, "inout"), (0.5, lift, "out"), (1.25, apex, "inout"), (1.58, at(apex, chest=(-14, -6, 0)), "inout"),
            (1.8, slam, "whip"), (2.05, at(slam, chest=(28, -4, 0)), "out"), (2.4, at(slam, root=(0.02, -0.8, -0.05), chest=(18, -8, 0), grip=(0.8, -1.0, -0.6)), "inout"),
            # breakdown: the hand swings out past the right shin as the shaft tips forward and the rear foot steps
            # back (since the guard grip moved forward on 9 Dec, the butt swept through the shin)
            (2.6, {"grip": (1.42, -0.8, -0.55)}, "inout"),
            (2.8, GUARD, "inout")]
    feet = footwork(2.8, {"lf": [(1.5, 1.78, foot(GUARD["lf"], dx=-0.45, dz=-0.05)), (2.1, 2.38, GUARD["lf"])],
                          "rf": [(2.45, 2.7, GUARD["rf"])]},
                    start=dict(lf=foot(GUARD["lf"], dx=-0.2, dz=0.2), rf=foot(GUARD["rf"], dx=0.05, dz=-0.15)), end=FEET)
    feet = [k for k in feet if k[0] >= 0.5]
    feet += [(0.0, {"lf": GUARD["lf"], "rf": GUARD["rf"], "_feet": True}, "linear"),
             (0.5, {"lf": foot(GUARD["lf"], dx=-0.2, dz=0.2), "rf": foot(GUARD["rf"], dx=0.05, dz=-0.15), "_feet": True}, "inout")]
    butt_time = 1.8
    return Clip(key_name("ColossalHammer"), 2.8, keys + feet, contacts=(butt_time,), group="Resolver",
                action="ColossalHammer", ground=[(1.75, 2.45)], preview=(0, 0.5, 1.25, 1.58, 1.8, 2.05, 2.8),
                markers=[(0.4, "Charge", "IronThunder"), (1.6, "TrailOn", "1"), (1.8, "ImpactFX", "Hammer"),
                         (1.78, "FootstepL", "Stamp"), (1.9, "TrailOff", "1"), (2.4, "Recovery", "")],
                timing="BossAttackCatalog Bull.ColossalHammer: windup 1.8 (Shockwave, Speed 26, Height 7)",
                hook="Telegraph cue -> resolve(ColossalHammer); resolver key exists, needs id. The traveling wave "
                     "stays server-driven (BossHazard cue)", wiring="needs-id",
                notes="Lifts the guandao upright overhead and drives the iron-shod butt down into the stone beside "
                      "his lead foot: the contact sits at his own position, where the server's shockwave starts. "
                      "No maul is equipped.")


def core():
    base = [idle(), strike(), pursuit(), lightning_spear(), thunder_quickstep(), transform(), iron_charge(), colossal_hammer()]
    return base


# ------------------------------------------------------------------------------------------------ guandao moves
def melee():
    out = []
    # L1 Crescent Reap: horizontal reap right -> left, hands close for reach
    s1, a1, _, t1 = GUANDAO["Guandao_L1"]
    c, e = sec(s1), sec(s1 + a1)
    # both hands stay well in front of the belly, so the shaft (and its butt spike) sweeps in front of the body
    # the right hand rides beside the right hip as the blade comes round, so the butt spike never crosses the body
    # hands together near the butt for the big side swing (the front hand cannot reach far up a shaft pointing right)
    wind = pose(root=(0.06, -0.38, 0.1), rootR=(3, -32, 0), chest=(6, -26, 0), grip=(1.05, -0.22, -0.55),
                dir=yawdir(-120, 0), edge=(0, 0.2, -1), s=-0.5, sMin=-0.9, sMax=-0.45)
    # blade up and over, butt clear of the hip; the hands only start along their way to the windup (a higher hand
    # rise in two frames, then back, reads as a pop)
    lift = at(wind, grip=(1.1, -0.35, -0.4), dir=yawdir(-105, 45))
    sweep = at(wind, grip=(1.1, -0.45, -0.8), dir=yawdir(-105, -8), chest=(8, -16, 0), rootR=(4, -24, 0))
    hit = pose(root=(0.0, -0.44, -0.12), rootR=(5, -14, 0), chest=(9, -2, 0), grip=(1.0, -0.5, -0.8),
               dir=yawdir(8, 0), edge=(-1, 0.1, 0), s=-0.6, sMin=-1.0, sMax=-0.45)
    out_ = at(hit, chest=(9, 20, 0), rootR=(5, -4, 0), grip=(0.2, -0.5, -1.0), dir=yawdir(52, -2), edge=(-0.6, 0, 0.8))
    # 0.25 further forward since the 9 Dec re-sign: the chest folds toward the haft as it turns, and the butt has to
    # pass in front of it on the way back to guard
    # (the elbow out and forward under the cross-body haft: the guard's pole broke the wrist on the way back)
    follow = at(out_, chest=(8, 30, 0), dir=yawdir(82, -6), grip=(0.1, -0.55, -1.15), relb=(1.2, -0.1, -0.6))
    out.append(Clip(key_name("Guandao_L1"), sec(t1), [(0, GUARD, "inout"), (0.035, lift, "in"), (0.07, wind, "linear"), (0.115, sweep, "in"), (c, hit, "out"),
                                                      (e, out_, "linear"), (0.31, follow, "out"),
                                                      # breakdown: the hands lead forward of the straight path home,
                                                      # so the butt passes in front of the turning chest (since the
                                                      # 9 Dec re-sign it leans toward the haft)
                                                      (0.36, {"grip": (0.6, -0.58, -0.9)}, "in"), (sec(t1), GUARD, "inout")],
                    contacts=(c,), group="Melee", action="Guandao_L1", preview=(0, 0.07, c, e, 0.31, sec(t1)),
                    markers=melee_markers(c, e),
                    timing="WeaponSchema Guandao_L1 Crescent Reap: startup 9f, active 4f, total 24f (Tempo 1.4)",
                    hook="NEW: AIService BossSwing for GeneralZhao's Guandao light swings -> resolve(Guandao_L1)",
                    wiring="needs-hook", notes="Horizontal reap from his right across the front at chest height."))
    # L2 Returning Tide: backhand return left -> right, slightly rising
    s2, a2, _, t2 = GUANDAO["Guandao_L2"]
    c, e = sec(s2), sec(s2 + a2)
    wind = pose(root=(0.0, -0.4, 0.05), rootR=(3, -6, 0), chest=(6, 26, 0), grip=(0.35, -0.5, -0.95),
                dir=yawdir(70, -4), edge=(0, 0.1, -1), s=-0.8, sMax=-0.7, lfree=0.7,
                larm=(30, 0, -30), lfore=(50, 0, 0), lhand=(0, 0, 0),
                # elbow out to the right and forward under the cross-body haft (the guard's pole, behind him, broke
                # the wrist 84 degrees as the hands crossed; since the 9 Dec re-sign)
                relb=(1.2, -0.1, -0.7))
    hit = pose(root=(0.04, -0.44, -0.12), rootR=(5, -20, 0), chest=(8, -6, 0), grip=(0.6, -0.4, -0.85),
               dir=yawdir(-4, 6), edge=(1, 0.1, 0), s=-0.8, sMax=-0.7, lfree=0.0)
    # the follow-through stops 60 degrees right of forward: past that the butt, 1.74 studs behind the rear hand,
    # has to sweep through his right hip (the arms cannot carry it round the outside)
    # the rear hand draws back to his right hip as the blade comes round (since the 9 Dec re-sign the chest folds
    # forward over a hand left in front of it, and the butt crossed his belly)
    out_ = at(hit, chest=(6, -24, 0), rootR=(4, -24, 0), grip=(1.35, -0.25, -0.45), dir=yawdir(-60, 15), edge=(0.6, 0.2, 0.8))
    out.append(Clip(key_name("Guandao_L2"), sec(t2), [(0, GUARD, "inout"), (0.07, wind, "out"), (c, hit, "in"),
                                                      (e, out_, "linear"), (0.31, at(out_, dir=yawdir(-55, 18)), "out"),
                                                      (sec(t2), GUARD, "inout")],
                    contacts=(c,), group="Melee", action="Guandao_L2", preview=(0, 0.07, c, e, 0.31, sec(t2)),
                    markers=melee_markers(c, e),
                    timing="WeaponSchema Guandao_L2 Returning Tide: startup 9f, active 4f, total 25f (Tempo 1.4)",
                    hook="NEW: AIService BossSwing -> resolve(Guandao_L2)", wiring="needs-hook",
                    notes="Backhand return sweep from his left across the front, rising slightly; edge turned to lead."))
    # L3 Heaven-Splitting Cleave: overhead vertical cleave; it finishes with the rear hand drawn back to the right hip,
    # elbow out and forearm across the shaft (a straight wrist), the front hand driving the blade down the centre line
    s3, a3, _, t3 = GUANDAO["Guandao_L3"]
    c, e = sec(s3), sec(s3 + a3)
    up = pose(root=(0.04, -0.28, 0.12), rootR=(2, -24, 0), chest=(-8, -20, 0), grip=(0.8, 0.6, 0.05),
              dir=unitv(-0.05, 0.75, 0.66), edge=(0, 0.66, -0.75), s=-1.2, lelb=(-1, -0.4, -0.6), relb=(0.3, -1, 0.6))
    hit = pose(root=(0.0, -0.62, -0.3), rootR=(8, -16, 0), chest=(18, -10, 0), grip=(1.05, -0.25, -0.25),
               dir=unitv(-0.22, -0.12, -1), edge=(0, -1, 0.1), s=-1.7, lf=foot(GUARD["lf"], dz=-0.3))
    down = at(hit, dir=unitv(-0.22, -0.16, -1), chest=(22, -10, 0), grip=(1.05, -0.3, -0.2))
    out.append(Clip(key_name("Guandao_L3"), sec(t3), [(0, GUARD, "inout"), (0.11, up, "out"), (c, hit, "in"), (e, down, "linear"),
                                                      (0.36, at(down, chest=(20, -12, 0)), "out"),
                                                      # the blade lifts first, so the elbow tucks behind a rising shaft
                                                      (0.43, {"dir": unitv(-0.2, 0.3, -0.93)}, "inout"), (sec(t3), GUARD, "inout")],
                    contacts=(c,), group="Melee", action="Guandao_L3", preview=(0, 0.11, c, e, 0.36, sec(t3)),
                    markers=melee_markers(c, e, 0.06, [(c, "FootstepL", "Stamp")]),
                    timing="WeaponSchema Guandao_L3 Heaven-Splitting Cleave: startup 11f, active 4f, total 31f",
                    hook="NEW: AIService BossSwing -> resolve(Guandao_L3)", wiring="needs-hook",
                    notes="Blade rises behind the head and splits straight down the centre line; front foot stamps."))
    # Heavy Green Dragon Reaping: high-right to low-left reaping arc with full-body turn (hyper armour)
    sh, ah, _, th = GUANDAO["Guandao_Heavy"]
    c, e = sec(sh), sec(sh + ah)
    wind = pose(root=(0.08, -0.36, 0.18), rootR=(2, -48, 0), chest=(-4, -46, 0), grip=(1.15, 0.5, 0.4),
                dir=yawdir(180, 55), edge=(0, -0.3, -1), s=-1.0, sMax=-0.7,
                lf=foot(GUARD["lf"], dz=0.05), rf=foot(GUARD["rf"], pitch=0),
                lelb=(0, -1, 0.3))  # left elbow hangs under the cocked haft
    hold = at(wind, chest=(-6, -50, 0), root=(0.09, -0.42, 0.22))
    hit = pose(root=(0.0, -0.66, -0.2), rootR=(6, -10, 0), chest=(14, 4, 0), grip=(0.5, -0.45, -0.9),
               dir=yawdir(6, -8), edge=(-1, -0.2, 0), s=-0.9, sMax=-0.7, lf=foot(GUARD["lf"], dz=-0.35),
               relb=(1, -0.8, 0.2))  # elbow dropped behind the drive (out wide, the wrist breaks at impact)
    # the rear hand stays out in front at the waist through the follow-through (drawn to the belly, the forearm would
    # sink into it); 0.25 further forward since the 9 Dec re-sign, as the turning chest now folds toward the haft
    out_ = at(hit, chest=(16, 26, 0), rootR=(6, 4, 0), grip=(0.35, -0.3, -1.05), dir=yawdir(55, -8), edge=(-0.6, -0.2, 0.8))
    follow = at(out_, chest=(18, 34, 0), dir=yawdir(85, -10), grip=(0.35, -0.35, -1.15))
    out.append(Clip(key_name("Guandao_Heavy"), sec(th), [(0, GUARD, "inout"), (0.2, wind, "out"), (0.31, hold, "inout"),
                                                         (c, hit, "in"), (e, out_, "linear"),
                                                         # breakdown: the hands drive on forward as the chest turns
                                                         # over them (since the 9 Dec re-sign it folds toward the haft)
                                                         (0.5, {"grip": (0.35, -0.33, -1.22)}, "linear"),
                                                         (0.6, follow, "out"),
                                                         # the blade comes back up and over (swept back level, the
                                                         # forearm lines up with the haft and the wrist breaks)
                                                         (0.68, {"grip": (0.8, -0.15, -0.75), "dir": yawdir(40, 70)}, "inout"),
                                                         (sec(th), GUARD, "inout")],
                    contacts=(c,), group="Melee", action="Guandao_Heavy", preview=(0, 0.2, 0.31, c, e, 0.6, sec(th)),
                    markers=melee_markers(c, e, 0.08, [(0.12, "Charge", "Heavy"), (c, "FootstepL", "Stamp")]),
                    timing="WeaponSchema Guandao_Heavy Green Dragon Reaping: startup 23f, active 4f, total 50f (HyperArmor)",
                    hook="Telegraph cue (Heavy class) -> resolve(Guandao_Heavy); existing cue, needs id", wiring="needs-id",
                    notes="Blade cocked high over the right shoulder, held, then a descending reaping arc through the "
                          "front to his low left with the whole body turning; heavy follow-through."))
    # Running: Charging Dragon Thrust
    sr, ar, _, tr = GUANDAO["Guandao_Running"]
    c, e = sec(sr), sec(sr + ar)
    run_g = (1.15, -0.75, 0.0)  # 0.3 further forward and 0.15 further out since the 9 Dec re-sign (the butt clears his right side)
    start = pose(root=(0.0, -0.45, -0.2), rootR=(10, -24, 0), chest=(12, -22, 0), grip=run_g,
                 dir=aim(run_g, (0.0, -0.4, -8.8)), edge=(0, 1, 0), s=-1.8)
    # the rear hand drives along his right side, so the haft runs past the hip under the forearm (since the 9 Dec
    # re-sign the lunge folds the chest forward, and from x 0.5 the butt went into his belly)
    thrust_g = (1.15, -0.5, -1.4)
    th_ = pose(root=(0.0, -0.74, -0.45), rootR=(8, -14, 0), chest=(14, -10, 0), grip=thrust_g,
               dir=aim(thrust_g, (0.0, 0.3, -10)), edge=(0, 1, 0), s=-0.9, sMax=-0.75,
               lf=foot(GUARD["lf"], dz=-0.75), rf=foot(GUARD["rf"], pitch=-16))
    out.append(Clip(key_name("Guandao_Running"), sec(tr), [(0, start, "inout"), (0.1, at(start, grip=(1.2, -0.75, 0.55)), "out"),
                                                           (c, th_, "snap"), (e, th_, "linear"),
                                                           (0.42, at(th_, dir=aim(thrust_g, (0, -0.8, -10))), "out"),
                                                           (sec(tr), GUARD, "inout")]
                    + footwork(sec(tr), {"lf": [(0.06, c, foot(GUARD["lf"], dz=-0.75)), (0.3, 0.42, GUARD["lf"])],
                                              "rf": [(0.44, 0.58, GUARD["rf"])]},
                               start=dict(lf=foot(GUARD["lf"], dz=0.3), rf=GUARD["rf"]), end=FEET),
                    contacts=(c,), group="Melee", action="Guandao_Running", preview=(0, 0.1, c, e, 0.42, sec(tr)),
                    markers=melee_markers(c, e, 0.08, [(c, "FootstepL", "Stamp")]),
                    timing="WeaponSchema Guandao_Running Charging Dragon Thrust: startup 13f, active 4f, total 36f",
                    hook="Telegraph cue (RunningAttack class) -> resolve(Guandao_Running); existing cue, needs id",
                    wiring="needs-id", notes="From the run: rear hand drives a long low-to-level thrust with a lunging stamp."))
    # Weapon art: Crescent Moon Cyclone, a 360 degree horizontal cyclone with a pivot step
    sa, aa, _, ta = GUANDAO["Guandao_Art"]
    c, e = sec(sa), sec(sa + aa)
    keys = [(0, GUARD, "inout")]
    # hand in front of the twisted chest, blade trailing behind his right side (chest frame (0.4, -0.35, -0.95))
    coil = pose(root=(0.05, -0.55, 0.15), rootR=(4, -60, 0), chest=(8, -50, 0), grip=(0.74, -0.67, 0.95),
                dir=unitv(-0.9, 0.05, 0.41), edge=(0.3, 0, -1), s=-0.8, sMax=-0.7, lfree=0.8,
                larm=(70, 0, -60), lfore=(10, 0, 0), lhand=(0, 0, 0))
    # breakdowns authored in the chest frame (the chest turns ~100 degrees, so a root-frame blend would cut the haft
    # through it): the blade rises out over his right side as he coils, and leads round his right as the spin starts
    keys.append((0.05, {"grip": (1.15, -0.22, 0.2)}, "out"))  # hands up first, so the butt clears his right knee
    keys.append((0.1, at(coil, chest=(7, -40, 0), rootR=(3, -45, 0), root=(0.05, -0.45, 0.1), grip=(1.09, -0.56, 0.55),
                         dir=unitv(0.41, 0.54, 0.74)), "inout"))
    keys.append((0.22, coil, "out"))
    # (the hand out and back from (0.77, -0.64, 0.97) since the 9 Dec re-sign: the blade whips up over his right shoulder
    # into the spin, and the forward-leaning chest met the haft)
    keys.append((0.27, at(coil, chest=(8, -43, 0), rootR=(4.1, -55.9, 0), root=(0.04, -0.56, 0.12), lfree=0.83,
                          grip=(1.1, -0.62, 1.05), dir=unitv(-0.08, 0.15, 0.99)), "inout"))  # x 0.95 put the whip through his shoulder
    # constant turn rate through the active window (uneven key spacing doubled the hand speed mid-spin: a pop)
    # keys 30 degrees apart at a constant turn rate (the grip blends straight between keys, so wider or uneven steps
    # kink the hand's path)
    spin = [(0.22, -120)] + [(c + (e - c) * k / 8, 240 * k / 8) for k in range(9)]
    for t, ang in spin[1:]:
        body = ang * 0.75 - 30
        held = rig.ry(ang - 30) @ np.array([0.75, -0.3, -0.85])  # arm's length, carried round with the torso
        keys.append((t, pose(root=(0.0, -0.6, -0.05), rootR=(5, body, 0), chest=(8, ang * 0.25, 0),
                             grip=tuple(held), dir=yawdir(ang + 4, 2), edge=tuple(rig.ry(ang) @ np.array([-1.0, 0, 0])),
                             s=-0.8, sMax=-0.7, lfree=1.0, larm=(70, 0, -60), lfore=(10, 0, 0), lhand=(0, 0, 0),
                             # the elbow, down and forward, turns with the torso (the guard's pole, fixed in the root,
                             # swings it through his side as he spins)
                             relb=tuple(rig.ry(ang - 30) @ np.array([0.5, -1, -0.5]))),
                     "linear" if t > c else "in"))
    # the hand rides the arc a little past the window before heading for the recovery (no kink in its path)
    keys.append((e + 0.06, {"grip": tuple(rig.ry(268) @ np.array([0.75, -0.3, -0.85]))}, "out"))
    keys += [(0.68, pose(root=(0.03, -0.55, 0.05), rootR=(4, 210, 0), chest=(8, 90, 0), grip=(0.7, -0.45, -0.7),
                         dir=yawdir(320, -4), edge=(0, 1, 0), s=-1.1, lfree=0.5, larm=(70, 0, -60), lfore=(10, 0, 0)), "settle")]
    keys += [(sec(ta), at(GUARD, rootR=(3, 330, 0)), "inout")]  # 330 == the guard's -30, reached by turning on, not back
    # spin on the lead foot drawn in under the hips; the rear foot leaves the ground and orbits, then replants
    body_turn = lambda t: float(np.interp(t, [0, 0.22, c, e, 0.68, sec(ta)], [0, -30, -30, 150, 240, 330]))  # noqa: E731
    pivot = (-0.25, -0.25)
    feet = []
    for i in range(int(round(sec(ta) * 60)) + 1):
        t = i / 60
        rel = body_turn(t) + 30 if t < sec(ta) - 1e-6 else 360.0
        if t <= 0.12:
            w = t / 0.12
            lf = (GUARD["lf"][0] + (pivot[0] - GUARD["lf"][0]) * w, GUARD["lf"][1] + (pivot[1] - GUARD["lf"][1]) * w,
                  0.2 * math.sin(math.pi * w), GUARD["lf"][3], 0.0)
        elif t >= 0.78:
            w = (t - 0.78) / (sec(ta) - 0.78)
            lf = (pivot[0] + (GUARD["lf"][0] - pivot[0]) * w, pivot[1] + (GUARD["lf"][1] - pivot[1]) * w,
                  0.2 * math.sin(math.pi * w), GUARD["lf"][3], 0.0)
        else:
            lf = (pivot[0], pivot[1], 0.0, GUARD["lf"][3] + rel, -8 if 0.22 < t < 0.7 else 0.0)
        r = rig.ry(rel) @ np.array([0.8, 0, 0.55])
        air = 0.22 < t < 0.74
        rf_air = 0.3 * math.sin(math.pi * min(1.0, max(0.0, (t - 0.22) / 0.52)))
        rf = (float(r[0]), float(r[2]), rf_air if air else 0.0, GUARD["rf"][3] + rel, -12 if air else 0.0)
        if t <= 0.3:  # planted on the guard until it lifts at 0.22, then eased onto the orbit while in the air
            w = min(1.0, max(0.0, (t - 0.22) / 0.08))
            w = w * w * (3 - 2 * w)
            rf = tuple(float(a + (b - a) * w) for a, b in zip(GUARD["rf"], rf))
        if t >= 0.78:
            w = (t - 0.78) / (sec(ta) - 0.78)
            r0 = rig.ry(360.0) @ np.array([0.8, 0, 0.55])
            rf = (float(r0[0] + (GUARD["rf"][0] - r0[0]) * w), float(r0[2] + (GUARD["rf"][1] - r0[2]) * w),
                  0.18 * math.sin(math.pi * w), GUARD["rf"][3], 0.0)
        feet.append((t, {"_feet": True, "lf": lf, "rf": rf}, "linear"))
    out.append(Clip(key_name("Guandao_Art"), sec(ta), keys + feet,
                    contacts=(c,), group="Melee", action="Guandao_Art", preview=(0, 0.22, c, c + 0.12, e, 0.68, sec(ta)),
                    markers=melee_markers(c, e, 0.1, [(0.05, "Charge", "Art"), (0.3, "FootstepR", "Pivot"), (0.75, "FootstepR", "Plant")]),
                    timing="WeaponSchema Guandao_Art Crescent Moon Cyclone: startup 19f, active 11f, total 54f, Arc 360",
                    hook="Telegraph cue (WeaponArt class) -> resolve(Guandao_Art); existing cue, needs id", wiring="needs-id",
                    notes="Coils left, then a full horizontal cyclone at chest height pivoting on the lead foot; the "
                          "active window covers the turn from the front through his right side. Feet pivot with the "
                          "hips (in-place spin)."))
    return out


def library():
    from states import states  # noqa: E402  (locomotion, guard, reactions, intro, death)
    base = core() + melee()
    st = states()
    oath_set = [c for c in base + st if c.action in OATH_VARIANTS]
    return base + st + [oath(c, c.action) for c in oath_set]


OATH_VARIANTS = {"Idle", "Strike", "Pursuit", "LightningSpear", "ThunderQuickstep", "Guandao_L1", "Guandao_L2", "Guandao_L3",
                 "Guandao_Heavy", "Guandao_Running", "Guandao_Art", "WalkForward", "RunForward", "GuardLoop"}


def manifest_header():
    return {
        "boss": "GeneralZhao", "look_key": LOOK, "rig": "R15 (AnimationConstraint joints, measured live), template scale 1",
        "runtime_scale": rig.BOSS_SCALE, "fps_baked": FPS, "space": "HumanoidRootPart, +X right +Y up -Z forward",
        "weapon_binding": "LooksDuelists RightHand pieces; tip 9.40 studs from the RightHand centre at scale 1 "
                          "(target 9.2 +/- 0.5); animation never moves the binding",
        "in_place": "Root translation only shifts weight and height; the server owns all travel and facing",
        "upload_status": "Set by export.py from published.json; an asset_id stays null until a genuine published id exists.",
    }
