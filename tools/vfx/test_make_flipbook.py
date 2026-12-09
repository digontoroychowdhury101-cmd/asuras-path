#!/usr/bin/env python3
"""Plain-python tests for make_flipbook.py. Run: python tools/vfx/test_make_flipbook.py"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_flipbook as mf  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "work", "vfx-flipbook-test")
PASS = FAIL = 0


def check(name, ok, extra=""):
    global PASS, FAIL
    if ok:
        PASS += 1
        print("PASS", name)
    else:
        FAIL += 1
        print("FAIL", name, extra)


def truth_frame(n, size=64):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    cx = size / 2 + 4 * np.sin(n * 0.5)
    r = np.hypot(xx - cx, yy - size / 2)
    glow_a = np.where(r < 22, 0.3 + 0.5 * (1 - r / 22), 0.0)
    glow_c = np.array([0.6, 0.2, 0.1], dtype=np.float32)
    core = r < 6
    alpha = np.where(core, 1.0, glow_a).astype(np.float32)
    rgb = np.where(core[..., None], 0.05, glow_c[None, None, :] * np.ones((size, size, 1)))
    rgb = np.where((alpha > 0)[..., None], rgb, 0.0).astype(np.float32)
    return rgb, alpha


def to_png(arr, path):
    Image.fromarray(np.rint(np.clip(arr, 0, 1) * 255).astype(np.uint8), mode="RGB").save(path)


def make_pairs(n, root):
    for sub in ("black", "white"):
        os.makedirs(os.path.join(root, sub), exist_ok=True)
    truths = []
    for i in range(n):
        rgb, a = truth_frame(i)
        truths.append((rgb, a))
        to_png(rgb * a[..., None], os.path.join(root, "black", "f%03d.png" % i))
        to_png(rgb * a[..., None] + (1 - a[..., None]), os.path.join(root, "white", "f%03d.png" % i))
    return truths


def solid(alpha_2d):
    h, w = alpha_2d.shape
    f = np.zeros((h, w, 4), np.float32)
    f[..., :3] = 1.0
    f[..., 3] = alpha_2d
    return f


def sheet_with_cell0(alpha_cell, grid=4, size=256):
    s = np.zeros((size, size, 4), np.uint8)
    c = size // grid
    s[:c, :c, :3] = 255
    s[:c, :c, 3] = np.rint(alpha_cell * 255).astype(np.uint8)
    return s


def status(res, name):
    return next(r["status"] for r in res if r["check"] == name)


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)

    # matte
    root = os.path.join(OUT, "pairs")
    truths = make_pairs(20, root)
    black = [mf.load_png(os.path.join(root, "black", "f%03d.png" % i)) for i in range(20)]
    white = [mf.load_png(os.path.join(root, "white", "f%03d.png" % i)) for i in range(20)]
    tol = 2 / 255
    worst_a = worst_c = 0.0
    for i in range(20):
        m = mf.matte(black[i], white[i])
        rgb, a = truths[i]
        worst_a = max(worst_a, float(np.abs(m[..., 3] - a).max()))
        vis = a > 0
        worst_c = max(worst_c, float(np.abs(m[..., :3] - rgb)[vis].max()))
    check("matte alpha within 2/255 (worst %.2f/255)" % (worst_a * 255), worst_a <= tol)
    check("matte colour within 2/255 (worst %.2f/255)" % (worst_c * 255), worst_c <= tol)
    m0 = mf.matte(black[0], white[0])
    core = truth_frame(0)[1] == 1.0
    check("dark core keeps colour 0.05 and alpha 1",
          np.abs(m0[core][:, :3] - 0.05).max() <= tol and np.abs(m0[core][:, 3] - 1).max() <= tol)
    bg = truth_frame(0)[1] == 0
    check("empty background is alpha 0, colour 0",
          m0[bg][:, 3].max() <= tol and m0[bg][:, :3].max() == 0)

    # packing through the CLI
    out = os.path.join(OUT, "pack")
    rc = mf.main(["--black", os.path.join(root, "black"), "--white", os.path.join(root, "white"),
                  "--out", out, "--name", "fx", "--grid", "4", "--size", "256", "--fps", "30",
                  "--tint-white"])
    side = json.load(open(os.path.join(out, "fx.json"), encoding="utf-8"))
    check("cli exit 0", rc == 0)
    check("20 frames at grid 4 -> 2 sheets 16+4", side["frames_per_sheet"] == [16, 4]
          and os.path.exists(os.path.join(out, "fx_00.png")) and os.path.exists(os.path.join(out, "fx_01.png")))
    check("sidecar fields", side["grid"] == 4 and side["size"] == 256
          and side["FlipbookLayout"] == "Grid4x4" and side["FlipbookFramerate"] == 30)
    check("white-tinted sheets written", len(side.get("white_sheets", [])) == 2)
    w0 = np.asarray(Image.open(os.path.join(out, "fx_white_00.png")))
    vis = w0[..., 3] > 0
    check("white tint is grey, max 1", (w0[..., 0] == w0[..., 1]).all() and w0[vis][:, 0].max() == 255)

    # start
    out2 = os.path.join(OUT, "start")
    mf.main(["--black", os.path.join(root, "black"), "--white", os.path.join(root, "white"),
             "--out", out2, "--start", "5", "--size", "256"])
    s2 = json.load(open(os.path.join(out2, "flipbook.json"), encoding="utf-8"))
    check("--start drops frames", s2["frames_total"] == 15 and s2["frames_per_sheet"] == [15])

    # padding
    full = [solid(np.ones((64, 64), np.float32)) for _ in range(3)]
    sheets, counts = mf.pack(full, 4, 256, 4)
    a = mf.cell_view(sheets[0], 4, 1)[..., 3]
    check("padding: border rows/cols empty", (a[:4] == 0).all() and (a[-4:] == 0).all()
          and (a[:, :4] == 0).all() and (a[:, -4:] == 0).all())
    check("padding: content fills the rest", (a[4:-4, 4:-4] == 255).all())
    check("row-major order, unused cells empty",
          (mf.cell_view(sheets[0], 4, 2)[..., 3] > 0).any() and not (mf.cell_view(sheets[0], 4, 3)[..., 3] > 0).any())

    # size errors
    bad = os.path.join(OUT, "badw")
    os.makedirs(bad, exist_ok=True)
    Image.fromarray(np.zeros((32, 32, 3), np.uint8)).save(os.path.join(bad, "f000.png"))
    rc = mf.main(["--black", os.path.join(root, "black"), "--white", bad, "--out", os.path.join(OUT, "x")])
    check("mismatched counts is an error", rc == 2)
    shutil.copy(os.path.join(root, "black", "f000.png"), os.path.join(OUT, "one.png"))
    one_b = os.path.join(OUT, "oneb")
    one_w = os.path.join(OUT, "onew")
    os.makedirs(one_b, exist_ok=True)
    os.makedirs(one_w, exist_ok=True)
    shutil.copy(os.path.join(root, "black", "f000.png"), one_b)
    Image.fromarray(np.zeros((32, 32, 3), np.uint8)).save(os.path.join(one_w, "f000.png"))
    rc = mf.main(["--black", one_b, "--white", one_w, "--out", os.path.join(OUT, "x")])
    check("mismatched sizes is an error", rc == 2)

    # lint: edges
    yy, xx = np.mgrid[0:64, 0:64]
    blob = np.clip(1 - np.hypot(xx - 32, yy - 32) / 12, 0, 1)
    touch = np.zeros((64, 64), np.float32)
    touch[20:40, 0:10] = 1
    check("edge margin WARN when touching cell edge",
          status(mf.lint_sheets([sheet_with_cell0(touch)], 4, [1]), "edge margin") == "WARN")
    check("edge margin PASS for centred blob",
          status(mf.lint_sheets([sheet_with_cell0(blob)], 4, [1]), "edge margin") == "PASS")
    check("empty cell WARN", status(mf.lint_sheets([sheet_with_cell0(blob)], 4, [2]), "empty cells") == "WARN")
    check("sheet size PASS", status(mf.lint_sheets([sheet_with_cell0(blob)], 4, [1]), "sheet size") == "PASS")
    odd = np.zeros((300, 300, 4), np.uint8)
    check("sheet size WARN for 300x300", status(mf.lint_sheets([odd], 4, [0]), "sheet size") == "WARN")

    rect = np.zeros((64, 64), np.float32)
    rect[26:38, 8:56] = 1
    lens = np.zeros((64, 64), np.float32)
    t = (np.arange(64) - 8) / 48.0
    half = 8 * np.sin(np.pi * np.clip(t, 0, 1)) * ((t >= 0) & (t <= 1))
    lens[np.abs(yy - 32) <= half[None, :]] = 1
    check("taper WARN for blunt rectangle",
          status(mf.lint_sheets([sheet_with_cell0(rect)], 4, [1], slash=True), "taper (slash)") == "WARN")
    check("taper PASS for lens",
          status(mf.lint_sheets([sheet_with_cell0(lens)], 4, [1], slash=True), "taper (slash)") == "PASS")

    # lint: loop seam
    two = sheet_with_cell0(blob)
    c = 64
    two[:c, c:2 * c] = two[:c, :c]
    r = mf.lint_sheets([two], 4, [2], check_loop=True)
    check("loop seam PASS for identical ends", status(r, "loop seam") == "PASS")
    two[:c, c:2 * c, 3] = 0
    two[20:44, c + 20:c + 44, 3] = 255
    r = mf.lint_sheets([two], 4, [2], check_loop=True)
    check("loop seam WARN for different ends", status(r, "loop seam") == "WARN")

    # strict
    out3 = os.path.join(OUT, "strict")
    edge = [solid(np.ones((64, 64), np.float32))]
    ed = os.path.join(OUT, "edgergba")
    os.makedirs(ed, exist_ok=True)
    Image.fromarray(np.rint(edge[0] * 255).astype(np.uint8), mode="RGBA").save(os.path.join(ed, "a.png"))
    check("warnings allowed exit 0", mf.main(["--rgba", ed, "--out", out3, "--size", "256", "--pad", "0"]) == 0)
    check("--strict exits 1 on warnings",
          mf.main(["--rgba", ed, "--out", out3, "--size", "256", "--pad", "0", "--strict"]) == 1)
    check("standalone --lint uses sidecar",
          mf.main(["--lint", os.path.join(out, "fx_00.png"), os.path.join(out, "fx_01.png")]) == 0)

    # loop crossfade
    seq = [solid(np.full((8, 8), v, np.float32)) for v in np.linspace(0, 1, 10)]
    lp = mf.crossfade_loop(seq, 3)
    check("loop crossfade drops K frames (10-3=7)", len(lp) == 7)
    expect = 0.75 * seq[7][0, 0, 3] + 0.25 * seq[0][0, 0, 3]
    got = lp[-3][0, 0, 3]
    w = 1 / 4
    check("crossfade blends frame n-K with frame 0 by 1/(K+1)",
          abs(got - ((1 - w) * seq[7][0, 0, 3] + w * seq[0][0, 0, 3])) < 1e-5, "%s %s" % (got, expect))
    out4 = os.path.join(OUT, "loop")
    mf.main(["--black", os.path.join(root, "black"), "--white", os.path.join(root, "white"),
             "--out", out4, "--loop", "4", "--size", "256"])
    s4 = json.load(open(os.path.join(out4, "flipbook.json"), encoding="utf-8"))
    check("cli --loop gives n-K frames", s4["frames_total"] == 16)

    # union crop: one square box for all frames, centred on what is visible
    a1 = np.zeros((100, 200), np.float32); a1[40:50, 60:70] = 1
    a2 = np.zeros((100, 200), np.float32); a2[45:60, 80:100] = 1
    cr = mf.crop_union([solid(a1), solid(a2)], border=0.0)
    check("crop: square, side = union extent (40)", cr[0].shape[:2] == (40, 40) and cr[1].shape[:2] == (40, 40),
          str(cr[0].shape))
    check("crop: keeps all alpha", abs(cr[0][..., 3].sum() - a1.sum()) < 1e-3
          and abs(cr[1][..., 3].sum() - a2.sum()) < 1e-3)
    check("crop: same offset for every frame (relative position kept)",
          np.argwhere(cr[1][..., 3] > 0).min(0)[1] - np.argwhere(cr[0][..., 3] > 0).min(0)[1] == 20)
    edge = np.zeros((50, 50), np.float32); edge[0:10, 0:30] = 1
    ce = mf.crop_union([solid(edge)], border=0.0)
    check("crop: box past the frame edge is padded clear", ce[0].shape[:2] == (30, 30)
          and abs(ce[0][..., 3].sum() - edge.sum()) < 1e-3)
    check("crop: empty frames pass through", mf.crop_union([solid(np.zeros((8, 8), np.float32))])[0].shape[:2] == (8, 8))

    # toon: flat tones, crisp edge, ink rim
    yy, xx = np.mgrid[0:96, 0:96].astype(np.float32)
    rr = np.sqrt((yy - 48) ** 2 + (xx - 48) ** 2)
    soft_a = np.clip(1.0 - (rr - 20) / 16.0, 0, 1)            # soft falloff from r 20 to r 36
    ramp = np.clip(xx / 95.0, 0, 1)                           # lit left to right, 0 to 1
    tf = np.zeros((96, 96, 4), np.float32)
    tf[..., 0] = tf[..., 1] = tf[..., 2] = ramp
    tf[..., 3] = soft_a
    tf2 = tf.copy(); tf2[..., :3] *= 0.8                     # a dimmer second frame
    tt, info = mf.toon([tf, tf2], bands=3, edge=(0.30, 0.42), rim=0.0, soften=0.0)
    body = tt[0][..., 3] > 0.99
    vals = tt[0][..., 0][body].astype(np.float64)
    on_tone = np.zeros(vals.shape, bool)
    for t in info["tones"]:
        on_tone |= np.abs(vals - t) < 1e-3
    check("toon: 3 bands give 3 flat tones (steps between them stay thin)",
          len(info["tones"]) == 3 and on_tone.mean() > 0.9, "%s %.3f" % (info["tones"], on_tone.mean()))
    check("toon: tones rise with light", info["tones"][0] < info["tones"][1] < info["tones"][2])
    v2 = tt[1][..., 0][tt[1][..., 3] > 0.99].astype(np.float64)
    check("toon: every frame uses the shared tones (the dimmer frame too)",
          all((np.abs(v2 - t) < 1e-3).any() for t in info["tones"][:2]))
    a_t = tt[0][..., 3]
    mid = (a_t > 0.02) & (a_t < 0.98)
    mid_soft = (soft_a > 0.02) & (soft_a < 0.98)
    check("toon: edge ramp narrower than the soft falloff", mid.sum() < 0.35 * mid_soft.sum(),
          "%d vs %d" % (mid.sum(), mid_soft.sum()))
    check("toon: thin fringe below the low cut is cleared", float(a_t[soft_a < 0.25].max()) == 0.0)
    t2, _ = mf.toon([tf], bands=2, edge=(0.30, 0.42), soften=0.0)
    check("toon: 2 bands", len(_["tones"]) == 2)
    tr, ri = mf.toon([tf], bands=3, edge=(0.30, 0.42), rim=3.0, soften=0.0)
    grown = (tr[0][..., 3] > 0.5) & (a_t < 0.02)
    check("toon: ink rim adds alpha outside the silhouette", grown.sum() > 0, str(grown.sum()))
    ink_px = tr[0][..., :3][grown]
    check("toon: rim is ink coloured (#252B30)", np.allclose(ink_px.mean(0), mf.INK, atol=0.02),
          str(ink_px.mean(0)))
    tn, _ = mf.toon([tf], bands=3, edge=(0.30, 0.42), rim=0.0, soften=0.0)
    check("toon: body inside the rim keeps its tone", np.allclose(tr[0][48, 48, :3], tn[0][48, 48, :3], atol=1e-4))
    try:
        mf.toon([tf], bands=4)
        check("toon: 4 bands refused", False)
    except mf.FlipbookError:
        check("toon: 4 bands refused", True)
    # erode: the last K frames lose coverage step by step and open holes, earlier frames untouched
    big = np.zeros((128, 128, 4), np.float32)
    big[..., :3] = 0.7
    big[16:112, 16:112, 3] = 1.0
    seq = [big.copy() for _ in range(8)]
    plain, _ = mf.toon(seq, bands=2, soften=0.0)
    er, ei = mf.toon(seq, bands=2, soften=0.0, erode=4, erode_amount=2.0)
    cov = [float(f[..., 3].mean()) for f in er]
    check("erode: frames before the tail match the plain toon",
          all(np.allclose(er[i][..., 3], plain[i][..., 3]) for i in range(4)))
    check("erode: coverage falls through the last 4 frames",
          all(cov[i + 1] < cov[i] - 1e-3 for i in range(3, 7)), " ".join("%.3f" % c for c in cov))
    check("erode: last frame keeps some shape", cov[-1] > 0.02, "%.3f" % cov[-1])
    inner = er[-1][24:104, 24:104, 3]
    check("erode: holes open inside the body, not only at the outline", (inner < 0.5).mean() > 0.1,
          "%.3f" % (inner < 0.5).mean())
    check("erode: recorded in info", ei["erode"] == 4 and ei["erode_amount"] == 2.0)
    try:
        mf.toon(seq, erode=9)
        check("erode: more frames than given refused", False)
    except mf.FlipbookError:
        check("erode: more frames than given refused", True)
    out5 = os.path.join(OUT, "toon")
    rc = mf.main(["--black", os.path.join(root, "black"), "--white", os.path.join(root, "white"),
                  "--out", out5, "--size", "256", "--toon", "--toon-rim", "2", "--crop"])
    s5 = json.load(open(os.path.join(out5, "flipbook.json"), encoding="utf-8"))
    check("cli --toon writes the tones to the sidecar", rc in (0, 1) and len(s5.get("toon", {}).get("tones", [])) == 3,
          str(s5.get("toon")))
    check("cli --toon-edge rejects one number",
          mf.main(["--black", os.path.join(root, "black"), "--white", os.path.join(root, "white"),
                   "--out", out5, "--toon", "--toon-edge", "0.4"]) == 2)
    # soft fade: alpha scales down over the tail, colour and shape untouched, no holes
    fd = mf.fade_tail(seq, 4)
    fcov = [float(f[..., 3].mean()) for f in fd]
    check("fade: frames before the tail unchanged", all(np.array_equal(fd[i], seq[i]) for i in range(4)))
    check("fade: coverage falls through the last 4 frames",
          all(fcov[i + 1] < fcov[i] - 1e-3 for i in range(3, 7)), " ".join("%.3f" % c for c in fcov))
    check("fade: last frame is 1/5 of the original alpha",
          np.allclose(fd[-1][..., 3], seq[-1][..., 3] / 5, atol=1e-6))
    check("fade: colour and outline untouched",
          np.array_equal(fd[-1][..., :3], seq[-1][..., :3]) and
          np.array_equal(fd[-1][..., 3] > 0, seq[-1][..., 3] > 0))
    check("fade: input frames not modified", float(seq[-1][..., 3].max()) == 1.0)
    try:
        mf.fade_tail(seq, 8)
        check("fade: as many frames as given refused", False)
    except mf.FlipbookError:
        check("fade: as many frames as given refused", True)
    # fade-smooth: the speckle (pixel noise) in the tail drops, the alpha ramp still holds
    rng = np.random.default_rng(3)
    speck = np.zeros((64, 64, 4), np.float32); speck[..., :3] = 0.6
    speck[8:56, 8:56, 3] = (rng.random((48, 48)) > 0.5).astype(np.float32) * 0.8
    sq = [speck.copy() for _ in range(6)]
    sm = mf.fade_tail(sq, 3, smooth=2.0)
    rough = lambda f: float(np.abs(np.diff(f[16:48, 16:48, 3], axis=1)).mean())
    check("fade-smooth: the last frame's speckle drops", rough(sm[-1]) < 0.5 * rough(sq[-1]) * 0.25,
          "%.4f vs %.4f" % (rough(sm[-1]), rough(sq[-1]) * 0.25))
    check("fade-smooth: frames before the tail unchanged", np.array_equal(sm[2], sq[2]))
    try:
        mf.fade_tail(sq, 3, smooth=-1)
        check("fade-smooth: negative refused", False)
    except mf.FlipbookError:
        check("fade-smooth: negative refused", True)
    # tone: luminance mapped onto a warm ramp, earlier frames kept, continuous (many levels)
    grad = np.zeros((32, 32, 4), np.float32); grad[..., 3] = 1.0
    grad[..., :3] = np.linspace(0.3, 1.0, 32, dtype=np.float32)[None, :, None]
    fire = grad.copy(); fire[..., :3] = (1.0, 0.6, 0.2)
    tm, ti = mf.tone_map([fire, grad, grad, grad, grad], "#402E22", "#C0A080", start=1, ramp=0)
    check("tone: frames before --tone-from keep their colour", np.array_equal(tm[0], fire))
    check("tone: darkest maps to DARK", np.allclose(tm[1][0, 0, :3], np.array([0x40, 0x2E, 0x22]) / 255.0, atol=0.02))
    check("tone: lightest maps to LIGHT", np.allclose(tm[1][0, -1, :3], np.array([0xC0, 0xA0, 0x80]) / 255.0, atol=0.02))
    check("tone: continuous, not banded", len(np.unique(np.round(tm[1][0, :, 0], 4))) > 20)
    check("tone: alpha untouched", np.array_equal(tm[1][..., 3], grad[..., 3]))
    check("tone: info records the ramp", ti["dark"] == "#402E22" and ti["from"] == 1)
    noisy = grad.copy(); noisy[..., :3] += (np.random.default_rng(5).random((32, 32, 1)) - 0.5).astype(np.float32) * 0.2
    tn0, _ = mf.tone_map([noisy, noisy], "#402E22", "#C0A080", ramp=0)
    tn2, t2 = mf.tone_map([noisy, noisy], "#402E22", "#C0A080", ramp=0, soften=2.0)
    stripe = lambda f: float(np.abs(np.diff(f[8:24, 8:24, 0], axis=0)).mean())
    check("tone-soften: noise stripes drop", stripe(tn2[0]) < 0.5 * stripe(tn0[0]), "%.4f vs %.4f" % (stripe(tn2[0]), stripe(tn0[0])))
    check("tone-soften: recorded", t2["soften"] == 2.0)
    try:
        mf.tone_map([grad], "#12345", "#C0A080")
        check("tone: bad hex refused", False)
    except mf.FlipbookError:
        check("tone: bad hex refused", True)
    # soften: fibrous low-alpha edge smoothed, dense body untouched
    hairy = np.zeros((64, 64, 4), np.float32); hairy[..., :3] = 0.5
    hairy[20:44, 20:44, 3] = 1.0
    hairy[16:20, 16:48:2, 3] = 0.25          # comb of thin hairs along the top edge
    so = mf.soften_edges([hairy], 1.5)[0]
    check("soften: hair comb smoothed", float(np.abs(np.diff(so[17, 16:48, 3])).mean()) <
          0.5 * float(np.abs(np.diff(hairy[17, 16:48, 3])).mean()))
    check("soften: dense body kept", np.allclose(so[26:38, 26:38], hairy[26:38, 26:38], atol=1e-4))
    check("soften: 0 is a no-op", np.array_equal(mf.soften_edges([hairy], 0)[0], hairy))
    out6 = os.path.join(OUT, "fade")
    rc = mf.main(["--black", os.path.join(root, "black"), "--white", os.path.join(root, "white"),
                  "--out", out6, "--size", "256", "--fade", "2",
                  "--fade-smooth", "1.5", "--feather", "0.1", "--soften", "1", "--tone", "#402E22,#C0A080"])
    s6 = json.load(open(os.path.join(out6, "flipbook.json"), encoding="utf-8"))
    # feather: alpha reaches 0 at the border, centre untouched
    full = np.zeros((100, 100, 4), np.float32); full[..., :3] = 0.5; full[..., 3] = 1.0
    fe = mf.feather_edges([full], 0.1)[0]
    check("feather: border alpha near 0", float(max(fe[0, :, 3].max(), fe[-1, :, 3].max(), fe[:, 0, 3].max(), fe[:, -1, 3].max())) < 0.02)
    check("feather: corners are 0 (oval, not a rectangle)", float(max(fe[:12, :12, 3].max(), fe[-12:, -12:, 3].max())) == 0.0)
    check("feather: centre alpha kept", float(fe[30:70, 30:70, 3].min()) == 1.0)
    check("feather: equal radius on both axes gives equal alpha (oval)", abs(float(fe[50, 5, 3]) - float(fe[5, 50, 3])) < 1e-6)
    check("feather: alpha rises monotonically from the edge", bool(np.all(np.diff(fe[50, :11, 3]) >= 0)))
    check("feather: colour untouched", np.array_equal(fe[..., :3], full[..., :3]))
    try:
        mf.feather_edges([full], 0.5)
        check("feather: 0.5 refused", False)
    except mf.FlipbookError:
        check("feather: 0.5 refused", True)
    check("cli --fade recorded in the sidecar", rc in (0, 1) and s6.get("fade_tail") == 2, str(s6.get("fade_tail")))
    check("cli --tone, --fade-smooth, --feather recorded", s6.get("tone", {}).get("light") == "#C0A080"
          and s6.get("fade_smooth") == 1.5 and s6.get("feather") == 0.1 and s6.get("soften") == 1.0, str(s6.get("tone")))

    print("\n%d passed, %d failed" % (PASS, FAIL))
    return 1 if FAIL else 0


if __name__ == "__main__":
    sys.exit(main())
