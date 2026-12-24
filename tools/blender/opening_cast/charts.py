"""Group a sculpted mesh's faces into a few large UV patches. numpy only, so it runs in Blender and outside it.

Smart UV Project splits on every fold and wrap; on a reduced sculpt that is thousands of chips. Here the face normals are
smoothed first, patches grow while they stay inside a cone, then neighbours merge. Every patch is one disc, which unwraps flat.

    python charts.py       runs the self-check
"""
import heapq

import numpy as np


def neighbours(F):
    """Per face: [(face, shared edge length index)], from edges that exactly two faces share."""
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1)
    f = np.tile(np.arange(len(F)), 3)
    o = np.lexsort((e[:, 1], e[:, 0]))
    e, f = e[o], f[o]
    start = np.flatnonzero(np.r_[True, (e[1:] != e[:-1]).any(1)])
    two = start[np.diff(np.r_[start, len(e)]) == 2]
    return np.c_[f[two], f[two + 1]], e[two]


def is_disc(F):
    """One piece, no holes, no pinched vertex."""
    _, f = np.unique(F, return_inverse=True)
    f = f.reshape(-1, 3)
    d = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e, c = np.unique(np.sort(d, 1), axis=0, return_counts=True)
    rim = e[c == 1]
    if (c > 2).any() or not len(rim) or f.max() + 1 - len(e) + len(f) != 1:
        return False
    if (np.bincount(rim.ravel(), minlength=f.max() + 1) > 2).any():
        return False
    step, seen, at = {}, 1, rim[0][0]
    for a, b in rim:
        step.setdefault(a, []).append(b)
        step.setdefault(b, []).append(a)
    last, at = at, step[at][0]
    while at != rim[0][0]:
        last, at, seen = at, next((x for x in step[at] if x != last), rim[0][0]), seen + 1
    return seen == len(rim)


def halves(c, p):
    """The two halves of faces p across their longest direction."""
    q = c[p] - c[p].mean(0)
    side = q @ np.linalg.svd(q, full_matrices=False)[2][0]
    side = side > np.median(side)
    if side.all() or not side.any():
        side = np.arange(len(p)) % 2 == 0
    return [p[side], p[~side]]


def cut(F, c, near, todo):
    """Split face groups into discs: a part that is not one is halved across its longest direction until it is."""
    out, todo = [], list(todo)
    while todo:
        fs = todo.pop()
        own, parts = set(fs.tolist()), []
        while own:
            part, stack = [], [own.pop()]
            while stack:
                f = stack.pop()
                part.append(f)
                for g, _ in near[f]:
                    if g in own:
                        own.remove(g)
                        stack.append(g)
            parts.append(np.array(part))
        for p in parts:
            if len(p) == 1 or is_disc(F[p]):
                out.append(p)
                continue
            todo += halves(c, p)
    return out


def resplit(V, F, lab, bad):
    """Halve every patch that holds a bad face: a patch that will not lie flat gets smaller until it does."""
    V, F, lab = np.asarray(V, float), np.asarray(F), lab.copy()
    c, near = V[F].mean(1), [[] for _ in F]
    for a, b in neighbours(F)[0].tolist():
        near[a].append((b, 0))
        near[b].append((a, 0))
    for k in np.unique(lab[bad]):
        p = np.flatnonzero(lab == k)
        if len(p) > 1:
            for part in cut(F, c, near, halves(c, p)):
                lab[part] = lab.max() + 1
    return np.unique(lab, return_inverse=True)[1].reshape(-1)


def charts(V, F, cone=75.0, smooth=5):
    V, F = np.asarray(V, float), np.asarray(F)
    x = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    area = np.linalg.norm(x, axis=1) + 1e-12
    pairs, edge = neighbours(F)
    length = np.linalg.norm(V[edge[:, 0]] - V[edge[:, 1]], axis=1)
    n = x.copy()                                                  # area-weighted
    for _ in range(smooth):
        m = n.copy()
        np.add.at(m, pairs[:, 0], n[pairs[:, 1]])
        np.add.at(m, pairs[:, 1], n[pairs[:, 0]])
        n = m / (np.linalg.norm(m, axis=1, keepdims=True) + 1e-12) * area[:, None]
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    near = [[] for _ in F]
    for (a, b), w in zip(pairs.tolist(), length.tolist()):
        near[a].append((b, w))
        near[b].append((a, w))
    c, limit = V[F].mean(1), np.cos(np.radians(cone))
    size = np.sqrt(area.sum())
    lab, seeds = np.full(len(F), -1), []

    def grow():
        lab[:] = -1
        heap = [(0.0, s, k) for k, (s, _) in enumerate(seeds)]
        while heap:
            d, f, k = heapq.heappop(heap)
            if lab[f] >= 0:
                continue
            lab[f] = k
            for g, _ in near[f]:
                dot = n[g] @ seeds[k][1]
                if lab[g] < 0 and dot > limit:
                    heapq.heappush(heap, (d + 1 - dot + 0.3 * np.linalg.norm(c[g] - c[f]) / size, g, k))

    while (lab < 0).any():
        free = np.flatnonzero(lab < 0)
        s = free[np.argmax(area[free])] if not seeds else free[np.argmin([max((n[f] @ m for _, m in seeds), default=0) for f in free])]
        seeds.append((s, n[s]))
        grow()
        for k in range(len(seeds)):                               # centre each patch on its own faces
            mine = np.flatnonzero(lab == k)
            m = (n[mine] * area[mine, None]).sum(0)
            m /= np.linalg.norm(m) + 1e-12
            seeds[k] = (mine[np.argmax(n[mine] @ m)], m) if len(mine) else seeds[k]
        grow()

    sets = [p for k in range(len(seeds)) if (lab == k).any() for p in cut(F, c, near, [np.flatnonzero(lab == k)])]
    for k, p in enumerate(sets):
        lab[p] = k

    # merge neighbours, smallest first, while the pair stays a disc and inside the cone (a little wider for crumbs)
    alive, tried = {k: p for k, p in enumerate(sets)}, set()
    while True:
        best = None
        border = {}
        for (a, b), w in zip(lab[pairs].tolist(), length.tolist()):
            if a != b:
                key = (min(a, b), max(a, b))
                border[key] = border.get(key, 0) + w
        by_size = sorted(alive, key=lambda k: area[alive[k]].sum())
        for k in by_size:
            crumb = area[alive[k]].sum() < 0.02 * area.sum()
            for j in sorted((x + y - k for x, y in border if k in (x, y)), key=lambda j: -border[min(j, k), max(j, k)]):
                mark = (min(j, k), max(j, k), len(alive[j]), len(alive[k]))
                if mark in tried:
                    continue
                both = np.r_[alive[j], alive[k]]
                m = (n[both] * area[both, None]).sum(0)
                m /= np.linalg.norm(m) + 1e-12
                if (n[both] @ m).min() > (np.cos(np.radians(min(cone + 35, 115))) if crumb else limit) and is_disc(F[both]):
                    best = (j, k, both)
                    break
                tried.add(mark)
            if best:
                break
        if not best:
            break
        j, k, both = best
        alive[j] = both
        lab[alive.pop(k)] = j
    return np.unique(lab, return_inverse=True)[1].reshape(-1)


def demo():
    u, v = np.meshgrid(np.linspace(0, 2 * np.pi, 24, endpoint=False), np.linspace(0, 4, 14), indexing="ij")
    r = 1 + 0.05 * np.sin(9 * v + u)                              # a wrapped limb: a tube with ridges
    V = np.c_[(r * np.cos(u)).ravel(), v.ravel(), (r * np.sin(u)).ravel()]
    i = lambda a, b: (a % 24) * 14 + b
    F = np.array([t for a in range(24) for b in range(13) for t in ((i(a, b), i(a, b + 1), i(a + 1, b)), (i(a + 1, b), i(a, b + 1), i(a + 1, b + 1)))])
    lab = charts(V, F)
    assert (lab >= 0).all() and 2 <= lab.max() + 1 <= 6, lab.max() + 1
    assert all(is_disc(F[lab == k]) for k in range(lab.max() + 1)) and not is_disc(F)
    two = resplit(V, F, lab, np.flatnonzero(lab == 0)[:1])
    assert two.max() > lab.max() and all(is_disc(F[two == k]) for k in range(two.max() + 1))
    assert len(np.unique(two[lab != 0])) == lab.max()              # the good patches are left alone
    print("ok", lab.max() + 1, "patches")


if __name__ == "__main__":
    demo()
