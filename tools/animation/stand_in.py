"""Plain figures for clip pictures of people whose model is not on this PC: right proportions, right hands, no detail.

"monk" is the chosen Oath-Bound Monk's outline (blindfold, bell rope, split skirt, open white hands); "fighter" is a player with
a jian. clip_compare.py calls build() inside Blender. Everything is drawn in Roblox root space at the R15 rest pose.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

SKIN, PALE, ROPE, DARK, STEEL = (0.62, 0.45, 0.33), (0.92, 0.88, 0.80), (0.72, 0.58, 0.33), (0.07, 0.06, 0.07), (0.75, 0.79, 0.85)
ROBE, ROBE2, COAT, COAT2 = (0.42, 0.13, 0.10), (0.27, 0.08, 0.07), (0.16, 0.24, 0.33), (0.10, 0.15, 0.22)


def build(kind, rest, to_blender):
    """[(object, part, matrix from the part's frame to the object)] for clip_compare's piece list."""
    out, mats = [], {}
    monk = kind == "monk"
    cloth, under, hand = (ROBE, ROBE2, PALE) if monk else (COAT, COAT2, SKIN)

    def add(part, color, draw):
        me = bpy.data.meshes.new(part)
        bm = bmesh.new()
        draw(bm)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = True
        bm.to_mesh(me)
        bm.free()
        if color not in mats:
            mats[color] = bpy.data.materials.new("m%d" % len(mats))
            mats[color].diffuse_color = (*color, 1)
        me.materials.append(mats[color])
        o = bpy.data.objects.new(part, me)
        bpy.context.scene.collection.objects.link(o)
        out.append((o, part, to_blender(rest[part]).inverted()))

    def at(p):  # Roblox root space -> Blender
        return Vector((p[0], -p[2], p[1]))

    def sized(c, size):
        return Matrix.Translation(at(c)) @ Matrix.Diagonal((size[0], size[2], size[1], 1))

    def limb(part, a, b, ra, rb, color, flat=1.0):
        """A tapered, round-ended limb from a to b."""
        def draw(bm):
            A, B = at(a), at(b)
            turn = (B - A).to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Diagonal((1, flat, 1, 1))
            bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=ra, radius2=rb, depth=(B - A).length,
                                  matrix=Matrix.Translation((A + B) / 2) @ turn)
            for p, r in ((A, ra), (B, rb)):
                bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=r, matrix=Matrix.Translation(p) @ turn)
        add(part, color, draw)

    def ball(part, c, size, color):
        add(part, color, lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=1, matrix=sized(c, size)))

    def box(part, c, size, color):
        add(part, color, lambda bm: bmesh.ops.create_cube(bm, size=1, matrix=sized(c, size)))

    def ring(part, c, radius, thick, color, tilt=0.0):
        def draw(bm):
            M = Matrix.Translation(at(c)) @ Matrix.Rotation(tilt, 4, "X")
            loops = [[bm.verts.new(M @ Vector(((radius + thick * math.cos(v)) * math.cos(u),
                                               (radius + thick * math.cos(v)) * math.sin(u), thick * math.sin(v))))
                      for v in np.linspace(0, math.tau, 8, endpoint=False)] for u in np.linspace(0, math.tau, 28, endpoint=False)]
            for i, a in enumerate(loops):
                b = loops[(i + 1) % len(loops)]
                for k in range(8):
                    bm.faces.new((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]))
        add(part, color, draw)

    ball("Head", (0, 1.55, 0), (0.44, 0.56, 0.5), SKIN)
    if monk:
        ring("Head", (0, 1.62, 0), 0.44, 0.1, PALE)                                   # the blindfold
        ring("UpperTorso", (0, 0.95, -0.02), 0.5, 0.11, ROPE, 0.12)                   # the bell rope round his neck
        limb("UpperTorso", (0.16, 0.86, -0.46), (0.2, -0.2, -0.5), 0.09, 0.07, ROPE)  # and its hanging end
    else:
        ball("Head", (0, 1.72, 0.08), (0.48, 0.5, 0.52), DARK)                        # hair
        ball("Head", (0, 2.18, 0.16), (0.17, 0.17, 0.17), DARK)
    ball("UpperTorso", (0, 0.35, 0), (0.72, 0.85, 0.45), cloth)
    limb("UpperTorso", (-0.72, 0.72, 0), (0.72, 0.72, 0), 0.26, 0.26, cloth)
    ball("LowerTorso", (0, -0.8, 0), (0.58, 0.5, 0.42), cloth)
    ring("LowerTorso", (0, -0.55, 0), 0.46, 0.13, under)                              # sash
    for side, s in (("Right", 1), ("Left", -1)):
        limb(side + "UpperArm", (0.97 * s, 0.8, 0), (0.97 * s, 0.05, 0), 0.25, 0.2, cloth)
        limb(side + "LowerArm", (0.97 * s, 0.02, 0), (1.03 * s, -0.62, 0), 0.19, 0.14, under)
        box(side + "Hand", (1.04 * s, -0.86, 0), (0.13, 0.3, 0.3), hand)              # an open palm facing his thigh
        for i in range(4):
            limb(side + "Hand", (1.04 * s, -0.98, -0.12 + 0.08 * i), (1.04 * s, -1.24, -0.14 + 0.093 * i), 0.045, 0.035, hand)
        limb(side + "Hand", (1.03 * s, -0.82, -0.14), (1.0 * s, -0.98, -0.31), 0.05, 0.04, hand)
        limb(side + "UpperLeg", (0.42 * s, -1.05, 0), (0.48 * s, -1.85, 0), 0.4, 0.38, cloth)   # one skirt panel on each thigh
        limb(side + "LowerLeg", (0.49 * s, -1.85, 0), (0.5 * s, -2.85, 0), 0.24, 0.16, under)
        box(side + "Foot", (0.5 * s, -3.06, -0.12), (0.34, 0.24, 0.86), SKIN if monk else DARK)
    if not monk:  # the jian, along the hand's -Z (jianlib: pommel 0.48, guard -0.4, tip -3.8)
        x, y = rest["RightHand"][0][3], rest["RightHand"][1][3] - 0.158
        limb("RightHand", (x, y, 0.48), (x, y, -0.4), 0.07, 0.07, DARK)
        box("RightHand", (x, y, -0.42), (0.5, 0.14, 0.1), ROPE)
        box("RightHand", (x, y, -2.1), (0.06, 0.2, 3.3), STEEL)
    return out
