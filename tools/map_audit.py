#!/usr/bin/env python3
"""Map greybox audit (9 Dec 2026): inventory, travel times and a spacing map from the authored world.

    work/bin/luau/luau.exe tools/map_audit_dump.luau > work/map-audit/world.json
    python tools/map_audit.py work/map-audit/world.json OUTDIR [--no-fixes]   (--no-fixes: the world before MapGreybox)

Writes OUTDIR/inventory.csv, legs.csv, zones.csv, empty_cells.csv, summary.json and density_map.png.
Speeds come from CombatSettings.Movement (WalkSpeed 16 * 1.4, SprintSpeed 24 * 1.4); weapon and armour multipliers are 1.
Edge Length is the route graph's planned path length (Overworld.Edges; never shorter than the straight line).
"""
import csv
import heapq
import json
import math
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

WALK, SPRINT = 16 * 1.4, 24 * 1.4
CELL = 200          # density grid, studs
NEAR_ROUTE = 250    # a cell counts as on the route network if its centre is this close to an edge
LEG_REACH = 150     # an interest point belongs to a leg if it lies this close to the leg's line
SIGHT_GAP_S = 45    # flag: sprint seconds on a leg with no point of interest
SHORT_S = 8         # flag: a whole main leg under this many sprint seconds

HUBS = {"Forest": "Altar_MonasteryGate", "GoldenRavine": "Altar_RavineOverlook", "AridBasin": "Altar_BasinCistern",
        "Snowfields": "Altar_SnowRefuge", "MountainAscent": "Altar_MountainRefuge", "AshColosseum": "Gate_AshColosseum"}

# Kit landmark heights (studs, from each asset manifest's vertical extent) and Vesperhold's tier massing (VesperholdLayout.Tiers).
KIT_HEIGHT = {"Bellwood": 90, "AmberfallBridge": 127, "AmberfallMonastery": 144, "SaltPalace": 207}


def pos(p):
    return p["X"], p.get("Y", 0), p["Z"]


def seg_project(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    L2 = max(dx * dx + dz * dz, 1e-9)
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / L2))
    return math.hypot(px - ax - dx * t, pz - az - dz * t), t


NO_FIXES = False


def main(src, out):
    w = json.loads(Path(src).read_text(encoding="utf-8"))
    for r in w["Regions"].values():  # Bounds come as { Center, Size }
        c, sz = r["Bounds"]["Center"], r["Bounds"]["Size"]
        r["Bounds"] = {"MinX": c["X"] - sz["X"] / 2, "MaxX": c["X"] + sz["X"] / 2, "MinZ": c["Z"] - sz["Z"] / 2, "MaxZ": c["Z"] + sz["Z"] / 2}
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    F = w["Frame"]
    G = w["Grid"]
    H = w["Heights"]

    def height(x, z):
        i = min(max(int(round((z - F["MinZ"]) / G)), 0), len(H) - 1)
        j = min(max(int(round((x - F["MinX"]) / G)), 0), len(H[0]) - 1)
        return H[i][j]

    def region_at(x, z):
        for rid, r in w["Regions"].items():
            b = r["Bounds"]
            if b["MinX"] <= x <= b["MaxX"] and b["MinZ"] <= z <= b["MaxZ"] and rid != "AshColosseum":
                return rid
        return None

    # ---------------- 1. Inventory ----------------
    inv = []  # kind, id, region, x, y, z, footprint (w x d), height, interest tier

    def add(kind, iid, region, x, y, z, fw, fd, h, tier):
        inv.append({"Kind": kind, "Id": iid, "Region": region or region_at(x, z) or "-", "X": round(x), "Y": round(y), "Z": round(z),
                    "W": round(fw), "D": round(fd), "H": round(h), "Tier": tier})

    for nid, n in w["Nodes"].items():
        x, y, z = pos(n["Position"])
        add("Node:" + n["Kind"], nid, n["Region"], x, y, z, 0, 0, 0, "major" if n["Kind"] in ("altar", "barrier") else "route")
    for lid, l in w["Landmarks"].items():
        x, y, z = pos(l["Position"])
        boxes = l.get("Silhouette") or []
        fw = max([b[3] for b in boxes] or [0])
        fd = max([b[5] for b in boxes] or [0])
        add("Landmark", lid, l["Region"], x, y, z, fw, fd, l["Height"], "major")
    for lid, l in w["KitLandmarks"].items():
        x, y, z = pos(l["Origin"])
        r = l["FootprintRadius"]
        add("KitLandmark", lid, l["Region"], x, y, z, 2 * r, 2 * r, KIT_HEIGHT.get(lid, 0), "major")
    v = w["Vesperhold"]
    add("Landmark", "Vesperhold", "Snowfields", v["X"] + 165, v["Y"], v["Z"], 330, 680, 330, "major")
    for aid, a in w["Arenas"].items():
        c, s = a["Arena"]["Center"], a["Arena"]["Size"]
        add("Arena", aid, a["Region"], c["X"], c["Y"], c["Z"], s["X"], s["Z"], 0, "major")
    for p in w["POIs"]:
        x, y, z = pos(p["Position"])
        add("POI:" + p["Kind"], p["Id"], p["Region"], x, y, z, 0, 0, 0, "minor" if p["Hidden"] or p["Kind"] == "Cache" else "major")
    for lid, l in w["Lore"].items():
        x, y, z = pos(l["Position"])
        add("Lore", lid, l["Region"], x, y, z, 0, 0, 0, "minor")
    for mid, m in w["Minibosses"].items():
        x, y, z = pos(m["Placement"])
        add("Miniboss", mid, m["Region"], x, y, z, 0, 0, 0, "minor")
    for rid, r in w["Rings"].items():
        add("Ring", rid, r["Region"], r["X"], r["Y"], r["Z"], 34, 34, 0, "minor")
    enemies = []
    if NO_FIXES:
        w["MapFixes"] = []
        w["Props"] = [p for p in w["Props"] if p["Kind"] != "Greybox"]
    for f in w.get("MapFixes") or []:
        add("MapFix:" + f["Item"], f["Id"], f["Region"], f["X"], f["Y"], f["Z"], 0, 0, f["Height"], "major")
    for g in w["Encounters"]:
        mobs = g["Spawns"]
        x = sum(m["X"] for m in mobs) / len(mobs)
        y = sum(m["Y"] for m in mobs) / len(mobs)
        z = sum(m["Z"] for m in mobs) / len(mobs)
        add("Encounter", g["Id"], g["Region"], x, y, z, 0, 0, 0, "fight")
        enemies.append((x, z, max(1, len(mobs))))
    for mid, m in w["Minibosses"].items():
        enemies.append((m["Placement"]["X"], m["Placement"]["Z"], 1 + len(m.get("Crew") or [])))
    big = []
    for p in w["Props"]:
        if p["Kind"] == "Scatter":
            continue
        tall = max(p["SY"] or 0, 0)
        foot = max(p["SX"] or 0, p["SZ"] or 0)
        if p["Landmark"] or p["Kind"] in ("Set", "Interior") or tall >= 40 or foot >= 60:
            add("Prop:" + p["Kind"], p["Piece"], p["Src"], p["X"], p["Y"], p["Z"], p["SX"], p["SZ"], p["SY"],
                "minor" if not p["Landmark"] else "major")
            big.append(p)

    with open(out / "inventory.csv", "w", newline="", encoding="utf-8") as f:
        cw = csv.DictWriter(f, fieldnames=list(inv[0].keys()))
        cw.writeheader()
        cw.writerows(inv)

    interest = [(r["X"], r["Z"], r["Tier"], r["Id"]) for r in inv if r["Tier"] in ("major", "minor")]
    fights = [(r["X"], r["Z"], r["Id"]) for r in inv if r["Tier"] == "fight"]

    # ---------------- 2. Legs and zone travel ----------------
    nodes = w["Nodes"]
    # A leg is measured along its carved road when it has one (the dump's Roads), else along the straight node line.
    road_pts = {}
    for r in w.get("Roads") or []:
        road_pts[(r["A"], r["B"])] = r["Points"]
        road_pts[(r["B"], r["A"])] = list(reversed(r["Points"]))
    legs = []
    for e in w["Edges"]:
        a, b = nodes[e["A"]]["Position"], nodes[e["B"]]["Position"]
        ax, ay, az = pos(a)
        bx, by, bz = pos(b)
        straight = math.hypot(bx - ax, bz - az)
        L = e["Length"]
        k = L / max(straight, 1)
        pts = road_pts.get((e["A"], e["B"])) or [(ax, az), (bx, bz)]
        cum = [0.0]
        for i in range(1, len(pts)):
            cum.append(cum[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
        total = max(cum[-1], 1e-6)

        def project(x, z):
            best, bt = math.inf, 0.0
            for i in range(1, len(pts)):
                d, t = seg_project(x, z, pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1])
                if d < best:
                    best, bt = d, (cum[i - 1] + t * (cum[i] - cum[i - 1])) / total
            return best, bt
        ts, sights = [0.0, 1.0], [0.0, 1.0]
        names = []
        for (x, z, tier, iid) in interest:
            d, t = project(x, z)
            if d <= LEG_REACH:
                sights.append(t)
                ts.append(t)
                if 0 < t < 1:
                    names.append(iid)
        nf = 0
        for (x, z, iid) in fights:
            d, t = project(x, z)
            if d <= LEG_REACH:
                ts.append(t)
                nf += 1
        ts.sort()
        sights.sort()
        gap_all = max(b2 - a2 for a2, b2 in zip(ts, ts[1:])) * L
        gap_sight = max(b2 - a2 for a2, b2 in zip(sights, sights[1:])) * L
        lift = e["Kind"] == "shortcut" and ("Lift" in (e.get("Lock") or "") or L < 300)
        legs.append({"A": e["A"], "B": e["B"], "Kind": e["Kind"], "Region": e["Region"], "Lock": e.get("Lock") or "",
                     "Length": L, "Straight": round(straight), "Detour": round(k, 2), "Climb": round(by - ay),
                     "WalkS": round(L / WALK), "SprintS": round(L / SPRINT),
                     "GapSightStuds": round(gap_sight), "GapSightSprintS": round(gap_sight / SPRINT),
                     "GapAnyStuds": round(gap_all), "GapAnySprintS": round(gap_all / SPRINT),
                     "Fights": nf, "Sights": ";".join(sorted(set(names)))[:300]})
    for g in legs:
        flags = []
        if g["GapSightSprintS"] >= SIGHT_GAP_S:
            flags.append("LONG-EMPTY")
        if g["GapAnySprintS"] >= SIGHT_GAP_S:
            flags.append("LONG-NOTHING")
        if g["Kind"] == "main" and g["SprintS"] < SHORT_S:
            flags.append("TRIVIAL")
        g["Flags"] = " ".join(flags)
    with open(out / "legs.csv", "w", newline="", encoding="utf-8") as f:
        cw = csv.DictWriter(f, fieldnames=list(legs[0].keys()))
        cw.writeheader()
        cw.writerows(legs)

    adj = defaultdict(list)
    for e in w["Edges"]:
        if e.get("Lock"):
            continue
        adj[e["A"]].append((e["B"], e["Length"]))
        adj[e["B"]].append((e["A"], e["Length"]))

    def dijkstra(s):
        dist = {s: 0}
        prev = {}
        q = [(0, s)]
        while q:
            d, u = heapq.heappop(q)
            if d > dist[u]:
                continue
            for v2, L in adj[u]:
                if d + L < dist.get(v2, 1e18):
                    dist[v2] = d + L
                    prev[v2] = u
                    heapq.heappush(q, (d + L, v2))
        return dist, prev

    zones = []
    hub_ids = list(HUBS.items())
    for i, (za, ha) in enumerate(hub_ids):
        dist, prev = dijkstra(ha)
        for zb, hb in hub_ids[i + 1:]:
            if hb not in dist:
                continue
            path = [hb]
            while path[-1] != ha:
                path.append(prev[path[-1]])
            path.reverse()
            regions = []
            for n in path:
                r = nodes[n]["Region"]
                if not regions or regions[-1] != r:
                    regions.append(r)
            if len(regions) > 2 and zb != "AshColosseum":
                adjacent = False
            else:
                adjacent = True
            L = dist[hb]
            zones.append({"From": za, "To": zb, "FromHub": ha, "ToHub": hb, "Adjacent": adjacent, "Studs": round(L),
                          "WalkMin": round(L / WALK / 60, 1), "SprintMin": round(L / SPRINT / 60, 1), "Via": " > ".join(path)})
    lr = w["LongRoute"]
    lr_len = 0
    for a2, b2 in zip(lr, lr[1:]):
        lr_len += next(e["Length"] for e in w["Edges"] if {e["A"], e["B"]} == {a2, b2})
    with open(out / "zones.csv", "w", newline="", encoding="utf-8") as f:
        cw = csv.DictWriter(f, fieldnames=list(zones[0].keys()))
        cw.writeheader()
        cw.writerows(zones)

    # ---------------- 3. Density grid ----------------
    nx = int((F["MaxX"] - F["MinX"]) / CELL)
    nz = int((F["MaxZ"] - F["MinZ"]) / CELL)
    cells = {}
    for i in range(nz):
        for j in range(nx):
            cx, cz = F["MinX"] + (j + 0.5) * CELL, F["MinZ"] + (i + 0.5) * CELL
            dmin = min(seg_project(cx, cz, *pos(nodes[e["A"]]["Position"])[0::2], *pos(nodes[e["B"]]["Position"])[0::2])[0]
                       for e in w["Edges"])
            cells[(i, j)] = {"cx": cx, "cz": cz, "region": region_at(cx, cz), "route": dmin <= NEAR_ROUTE, "routeDist": dmin,
                             "major": 0, "minor": 0, "enemies": 0, "hero": 0, "scatter": 0}

    def cell_of(x, z):
        j = int((x - F["MinX"]) // CELL)
        i = int((z - F["MinZ"]) // CELL)
        return cells.get((i, j))

    for (x, z, tier, iid) in interest:
        c = cell_of(x, z)
        if c:
            c[tier] += 1
    for (x, z, n) in enemies:
        c = cell_of(x, z)
        if c:
            c["enemies"] += n
    for p in w["Props"]:
        c = cell_of(p["X"], p["Z"])
        if c:
            c["scatter" if p["Kind"] == "Scatter" else "hero"] += 1
    # Large footprints (kit landmarks, arenas, Vesperhold) fill every cell they cover.
    for r in inv:
        if r["Kind"] in ("KitLandmark", "Arena") or r["Id"] == "Vesperhold":
            for i in range(nz):
                for j in range(nx):
                    c = cells[(i, j)]
                    if abs(c["cx"] - r["X"]) <= r["W"] / 2 + CELL / 2 and abs(c["cz"] - r["Z"]) <= r["D"] / 2 + CELL / 2:
                        c["major"] = max(c["major"], 1)

    def empty(c):
        return c["route"] and c["region"] and c["major"] == 0 and c["minor"] == 0 and c["enemies"] == 0 and c["hero"] < 3

    seen, clusters = set(), []
    for key, c in cells.items():
        if key in seen or not empty(c):
            continue
        stack, comp = [key], []
        seen.add(key)
        while stack:
            k2 = stack.pop()
            comp.append(k2)
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n2 = (k2[0] + di, k2[1] + dj)
                if n2 in cells and n2 not in seen and empty(cells[n2]):
                    seen.add(n2)
                    stack.append(n2)
        clusters.append(comp)
    clusters.sort(key=len, reverse=True)
    empties = []
    for rank, comp in enumerate(clusters, 1):
        xs = [cells[k]["cx"] for k in comp]
        zs = [cells[k]["cz"] for k in comp]
        regs = sorted({cells[k]["region"] for k in comp})
        scat = sum(cells[k]["scatter"] for k in comp)
        empties.append({"Rank": rank, "Cells": len(comp), "AreaStuds2": len(comp) * CELL * CELL, "CentreX": round(sum(xs) / len(xs)),
                        "CentreZ": round(sum(zs) / len(zs)), "SpanX": round(max(xs) - min(xs) + CELL), "SpanZ": round(max(zs) - min(zs) + CELL),
                        "Regions": "/".join(regs), "ScatterProps": scat})
    with open(out / "empty_cells.csv", "w", newline="", encoding="utf-8") as f:
        cw = csv.DictWriter(f, fieldnames=list(empties[0].keys()))
        cw.writeheader()
        cw.writerows(empties)
    # Every empty cell's centre with its area's rank, for placing fixes inside an area.
    with open(out / "empty_cell_list.csv", "w", newline="", encoding="utf-8") as f:
        cw = csv.writer(f)
        cw.writerow(["Rank", "CX", "CZ", "Region"])
        for rank, comp in enumerate(clusters, 1):
            for k in sorted(comp):
                cw.writerow([rank, round(cells[k]["cx"]), round(cells[k]["cz"]), cells[k]["region"]])

    route_cells = [c for c in cells.values() if c["route"] and c["region"]]
    per_region = defaultdict(lambda: {"routeCells": 0, "empty": 0, "major": 0, "minor": 0, "enemies": 0, "hero": 0})
    for c in route_cells:
        s = per_region[c["region"]]
        s["routeCells"] += 1
        s["empty"] += 1 if empty(c) else 0
        for k in ("major", "minor", "enemies", "hero"):
            s[k] += c[k]

    # ---------------- image ----------------
    S = 4  # studs per pixel
    Wpx, Hpx = int((F["MaxX"] - F["MinX"]) / S), int((F["MaxZ"] - F["MinZ"]) / S)
    hs = [h for row in H for h in row]
    lo, hi = min(hs), max(hs)
    img = Image.new("RGB", (Wpx, Hpx))
    px = img.load()
    for yy in range(Hpx):
        z = F["MinZ"] + yy * S
        for xx in range(Wpx):
            x = F["MinX"] + xx * S
            g = int(40 + 150 * (height(x, z) - lo) / (hi - lo))
            px[xx, yy] = (g, g, g)
    ov = Image.new("RGBA", (Wpx, Hpx), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    cp = CELL // S
    for (i, j), c in cells.items():
        x0, y0 = j * cp, i * cp
        if not c["region"]:
            continue
        score = 3 * c["major"] + 2 * c["minor"] + c["enemies"] + 0.5 * c["hero"]
        if empty(c):
            d.rectangle([x0, y0, x0 + cp - 1, y0 + cp - 1], fill=(220, 40, 40, 120))
        elif c["route"]:
            a = int(min(1.0, score / 12) * 150)
            d.rectangle([x0, y0, x0 + cp - 1, y0 + cp - 1], fill=(40, 200, 90, 30 + a))
        d.rectangle([x0, y0, x0 + cp - 1, y0 + cp - 1], outline=(255, 255, 255, 25))
    img = Image.alpha_composite(img.convert("RGBA"), ov)
    d = ImageDraw.Draw(img)

    def P(x, z):
        return ((x - F["MinX"]) / S, (z - F["MinZ"]) / S)

    for e in w["Edges"]:
        a, b = nodes[e["A"]]["Position"], nodes[e["B"]]["Position"]
        col = {"main": (255, 230, 80), "alternate": (120, 200, 255), "optional": (200, 200, 200), "shortcut": (255, 140, 220)}[e["Kind"]]
        d.line([P(a["X"], a["Z"]), P(b["X"], b["Z"])], fill=col, width=5 if e["Kind"] == "main" else 2)
    for rid, r in w["Regions"].items():
        b = r["Bounds"]
        d.rectangle([P(b["MinX"], b["MinZ"]), P(b["MaxX"], b["MaxZ"])], outline=(255, 255, 255), width=2)
    try:
        font = ImageFont.truetype("arial.ttf", 22)
        small = ImageFont.truetype("arial.ttf", 15)
    except OSError:
        font = small = ImageFont.load_default()
    for rid, r in w["Regions"].items():
        b = r["Bounds"]
        d.text(P(b["MinX"] + 40, b["MinZ"] + 40), r["Name"], fill=(255, 255, 255), font=font)
    for r in inv:
        x, y = P(r["X"], r["Z"])
        if r["Tier"] == "major":
            d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 210, 60), outline=(0, 0, 0))
        elif r["Tier"] == "minor":
            d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(120, 230, 255))
        elif r["Tier"] == "fight":
            d.rectangle([x - 3, y - 3, x + 3, y + 3], fill=(255, 60, 60))
    for r in inv:
        if r["Kind"] in ("Landmark", "KitLandmark", "Arena"):
            x, y = P(r["X"], r["Z"])
            d.text((x + 8, y - 8), r["Id"], fill=(255, 255, 200), font=small, stroke_width=2, stroke_fill=(0, 0, 0))
    for e in empties[:10]:
        x, y = P(e["CentreX"], e["CentreZ"])
        d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=(180, 0, 0), outline=(255, 255, 255), width=2)
        d.text((x - 7, y - 12), str(e["Rank"]), fill=(255, 255, 255), font=font)
    # legend and scale
    d.rectangle([10, Hpx - 150, 560, Hpx - 10], fill=(0, 0, 0, 200))
    lines = [("red cell: on a route, nothing within 200 studs (no POI, landmark, fight or set piece)", (230, 60, 60)),
             ("green cell: on a route; brighter = more to see or fight", (60, 210, 100)),
             ("gold dot: major POI / landmark / altar; blue: minor; red square: enemy group", (255, 210, 60)),
             ("roads: yellow main, blue alternate, grey optional, pink shortcut / lift / stair", (255, 230, 80)),
             (f"grid {CELL} studs; 1 px = {S} studs; north is up (-Z)", (255, 255, 255))]
    for k, (t, c) in enumerate(lines):
        d.text((20, Hpx - 140 + k * 26), t, fill=c, font=small)
    d.line([(Wpx - 270, Hpx - 30), (Wpx - 20, Hpx - 30)], fill=(255, 255, 255), width=4)
    d.text((Wpx - 270, Hpx - 58), "1000 studs", fill=(255, 255, 255), font=small)
    img.convert("RGB").save(out / "density_map.png")

    summary = {"Walk": WALK, "Sprint": SPRINT, "LongRouteStuds": lr_len, "LongRouteWalkMin": round(lr_len / WALK / 60, 1),
               "LongRouteSprintMin": round(lr_len / SPRINT / 60, 1), "PerRegion": per_region,
               "RouteCells": len(route_cells), "EmptyRouteCells": sum(1 for c in route_cells if empty(c)),
               "Flagged": [g for g in legs if g["Flags"]]}
    (out / "summary.json").write_text(json.dumps(summary, indent=1), encoding="utf-8")
    print(json.dumps({k: summary[k] for k in ("LongRouteStuds", "LongRouteWalkMin", "LongRouteSprintMin", "RouteCells", "EmptyRouteCells")}))


if __name__ == "__main__":
    NO_FIXES = "--no-fixes" in sys.argv  # the world before the map greybox fixes (MapGreybox)
    args = [a for a in sys.argv[1:] if a != "--no-fixes"]
    main(args[0], args[1])
