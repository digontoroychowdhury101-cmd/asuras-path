"""Weld the importer's doubled points along every picture seam BEFORE a sculpt is thinned: unwelded, each side of a seam
collapsed on its own and the seams cracked open (Skarn, 19 Dec: 16k shells, 238k open edges; his sculpt has none).
ASURA_WELD = the distance in the sculpt's own units (default 1e-6); 0 leaves the doubles, only to repeat an old build."""
import os

import bmesh


def weld_first(obj):
    dist = float(os.environ.get("ASURA_WELD") or 1e-6)
    if dist <= 0:
        return print("WELD off: seams may crack open")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    n = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    print("WELD %d -> %d verts at %g" % (n, len(bm.verts), dist))
    bm.to_mesh(obj.data)
    bm.free()
