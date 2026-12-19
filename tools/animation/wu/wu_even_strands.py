"""Even out the five bead strands under Hester's (Sovereign Wu, phase 1) crown, in the cut skin glb (creator, 19 Dec 2026).

From the front the strands hung 2, 9 + tassel, 8 + drop, 2 and 3 beads, unevenly spaced, and the centre one fell across
the mask. They become symmetric about the crown bar's centre (x = AXIS, the mask's centre too): the outer pair 2 beads,
the inner pair 9 beads and a tassel framing the mask, and the centre one bead and its drop, ending above the mask.

The left side is kept as it is. The right inner and outer strands are mirror copies of the left ones, weighted to their
own bones (CrownString_04, _05). The centre keeps its top bead, its drop moves up under it, and both slide onto the axis.
The old right and centre bead triangles, and the vertices only they used, are removed. Nothing above the bead necks (the
band under the bar) is touched. Bones, rest poses and all other vertices stay as they are, so the clips need no change.

    python tools/animation/wu/wu_even_strands.py IN.glb OUT.glb
"""
import json, struct, sys
import numpy as np

AXIS = 0.0556            # the crown bar's centre in x (glTF units), measured; the mask's FACE_X is 0.055
YCUT = 0.7845            # bead necks end here; the band under the bar is above
NECK1, DROP_NECK = 0.762, 0.633   # the centre strand: below its first bead, and above its drop
TRI_CAP = 18000          # our per-chunk upload rule (18-20k)
ATTRS = ['POSITION', 'NORMAL', 'TEXCOORD_0', 'JOINTS_0', 'WEIGHTS_0']
CT = {5126: 'f4', 5123: 'u2', 5121: 'u1', 5125: 'u4'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def load(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + n]); bl = struct.unpack('<I', b[20 + n:24 + n])[0]
    BIN = b[28 + n:28 + n + bl]
    arrs = []
    for a in j['accessors']:
        v = j['bufferViews'][a['bufferView']]; dt = np.dtype(CT[a['componentType']]); k = NC[a['type']]
        assert not v.get('byteStride'), 'interleaved views not handled'
        off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        arrs.append(np.frombuffer(BIN, dt, count=a['count'] * k, offset=off).reshape(a['count'], k).copy())
    return j, arrs


def save(path, j, arrs):
    """One dense bufferView per accessor, in accessor order, 4-byte aligned."""
    blob, views = bytearray(), []
    for i, (a, x) in enumerate(zip(j['accessors'], arrs)):
        old = j['bufferViews'][a['bufferView']]
        while len(blob) % 4: blob += b'\0'
        v = {'buffer': 0, 'byteOffset': len(blob), 'byteLength': x.nbytes}
        if 'target' in old: v['target'] = old['target']
        views.append(v); blob += x.tobytes()
        a['bufferView'], a['count'] = i, len(x); a.pop('byteOffset', None)
        if 'min' in a: a['min'], a['max'] = x.min(0).tolist(), x.max(0).tolist()
    while len(blob) % 4: blob += b'\0'
    j['bufferViews'], j['buffers'] = views, [{'byteLength': len(blob)}]
    js = json.dumps(j, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    out = struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js
    out += struct.pack('<II', len(blob), 0x004E4942) + bytes(blob)
    open(path, 'wb').write(out)
    return len(out)


def main(src, dst):
    j, A = load(src)
    jn = [j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
    cs = {k: jn.index('CrownString_%02d' % k) for k in range(1, 6)}
    prims = [(node['name'], pr) for node in j['nodes'] if 'mesh' in node for pr in j['meshes'][node['mesh']]['primitives']]
    assert all(list(pr['attributes']) == ATTRS for _, pr in prims)
    get = lambda pr, k: A[pr['attributes'][k]]
    snap = lambda pr: [get(pr, k).tobytes() for k in ATTRS] + [A[pr['indices']].tobytes()]
    before = [snap(pr) for _, pr in prims]
    geo = []    # per chunk: positions, each vertex's main bone, triangles
    for _, pr in prims:
        J, W = get(pr, 'JOINTS_0'), get(pr, 'WEIGHTS_0')
        geo.append((get(pr, 'POSITION'), J[np.arange(len(J)), W.argmax(1)], A[pr['indices']].reshape(-1, 3).astype(np.int64)))

    def pick(g, bone, lo=-9.0, hi=YCUT):
        """Triangles whose vertices mostly belong to bone, with centroid height in [lo, hi)."""
        P, d, I = g
        cy = P[I][:, :, 1].mean(1)
        return ((d[I] == bone).sum(1) >= 2) & (cy >= lo) & (cy < hi)

    cx3 = np.median(np.vstack([g[0][g[2][pick(g, cs[3])].ravel()] for g in geo])[:, 0])   # the centre strand's x
    new, gone = [], []
    for pi, g in enumerate(geo):
        gone.append(pick(g, cs[3]) | pick(g, cs[4]) | pick(g, cs[5]))
        for b_src, b_dst in ((cs[2], cs[4]), (cs[1], cs[5])):
            new.append((pi, g[2][pick(g, b_src)], ('mirror', b_src, b_dst)))
        new.append((pi, g[2][pick(g, cs[3], lo=NECK1)], ('move', 0.0)))
        new.append((pi, g[2][pick(g, cs[3], hi=DROP_NECK)], ('move', NECK1 - DROP_NECK)))

    # the copies' vertex data
    parts = {k: [] for k in ATTRS}; tris = []; base = 0
    for pi, T, op in new:
        if not len(T): continue
        vs, inv = np.unique(T, return_inverse=True)
        v = {k: get(prims[pi][1], k)[vs].copy() for k in ATTRS}
        t = inv.reshape(-1, 3)
        if op[0] == 'mirror':
            v['POSITION'][:, 0] = 2 * AXIS - v['POSITION'][:, 0]
            v['NORMAL'][:, 0] *= -1
            v['JOINTS_0'][v['JOINTS_0'] == op[1]] = op[2]
            t = t[:, [0, 2, 1]]                     # a reflection reverses the winding
        else:
            v['POSITION'][:, 0] += AXIS - cx3
            v['POSITION'][:, 1] += op[1]
        for k in ATTRS: parts[k].append(v[k])
        tris.append(t + base); base += len(vs)
    add = {k: np.vstack(parts[k]) for k in ATTRS}; add_t = np.vstack(tris)

    # drop the removed triangles and the vertices only they used; the copies go to the chunk with the most room
    kept = []
    for pi, g in enumerate(geo):
        I = g[2]; K = I[~gone[pi]]
        keep_v = np.ones(len(g[0]), bool); keep_v[np.setdiff1d(np.unique(I), np.unique(K))] = False
        kept.append((keep_v, (np.cumsum(keep_v) - 1)[K]))
    room = [TRI_CAP - len(K) for _, K in kept]
    host = int(np.argmax(room))
    assert room[host] >= len(add_t), ('no chunk has room', room[host], len(add_t))
    for pi, (_, pr) in enumerate(prims):
        keep_v, K = kept[pi]
        for k in ATTRS:
            A[pr['attributes'][k]] = get(pr, k)[keep_v]
        if pi == host:
            n0 = len(get(pr, 'POSITION'))
            for k in ATTRS:
                A[pr['attributes'][k]] = np.vstack([get(pr, k), add[k]])
            K = np.vstack([K, add_t + n0])
        assert K.max() < 65536
        A[pr['indices']] = K.reshape(-1, 1).astype(A[pr['indices']].dtype)

    size = save(dst, j, A)
    print('centre strand x %.4f -> %.4f; copies %d verts %d tris into %s' % (cx3, AXIS, len(add['POSITION']), len(add_t), prims[host][0]))
    changed = []
    for pi, (name, pr) in enumerate(prims):
        n = len(A[pr['indices']]) // 3
        assert n <= TRI_CAP, (name, n)
        if snap(pr) != before[pi]:
            changed.append(name); print('  %s tris %d (removed %d)' % (name, n, int(gone[pi].sum())))
    print('changed chunks %s | size %.2f MiB %s' % (changed, size / 2 ** 20, 'OK' if size <= 20 * 2 ** 20 else 'OVER 20 MiB'))
    assert size <= 20 * 2 ** 20


if __name__ == '__main__':
    main(*sys.argv[1:3])
