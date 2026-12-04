"""Procedural vector generator for the ASURA'S PATH title wordmark.

Original cubic-Bezier geometry rendered with 4x supersampling using only
numpy and Pillow. No font files or external art assets are used.
"""

import argparse
import math
import site
import sys
from pathlib import Path

try:
    # Under python -I, user site-packages (numpy, Pillow) is omitted from sys.path.
    _user_site = site.getusersitepackages()
    if _user_site and _user_site not in sys.path:
        sys.path.append(_user_site)
except Exception:
    pass

import numpy as np
from PIL import Image, ImageDraw


# Design-space typography constants (y-up, baseline = 0).
CAP_H = 240.0
HERO_A_H = 266.0
SW_THICK = 46.0
SW_MED = 24.5
SW_THIN = 16.5
SERIF_H = 15.0
INLINE_W = 8.5

OUTPUT_WIDTH = 2048
SUPERSAMPLE = 4
MARGIN_FRAC = 0.025

# Tint colors for preview compositing.
FILL_TOP_RGB = (224, 227, 232)      # #E0E3E8 cool silver highlight
FILL_BOT_RGB = (184, 143, 72)       # #B88F48 burnished old gold
ORNAMENT_RGB = (225, 195, 145)      # #E1C391 bronze

CAPTURE_REL = Path("outputs/research/ui-rebuild/captures/title_ground_lifted_no_tufts_q21_2026-12-04.jpg")


def cubic_bezier(p0, p1, p2, p3, n=48):
    """Evaluate a cubic Bezier curve at n evenly spaced parameter values."""
    t = np.linspace(0.0, 1.0, n)[:, None]
    mt = 1.0 - t
    p0 = np.asarray(p0, dtype=np.float64)
    p1 = np.asarray(p1, dtype=np.float64)
    p2 = np.asarray(p2, dtype=np.float64)
    p3 = np.asarray(p3, dtype=np.float64)
    return (mt ** 3) * p0 + 3.0 * (mt ** 2) * t * p1 + 3.0 * mt * (t ** 2) * p2 + (t ** 3) * p3


def quad_bezier(p0, p1, p2, n=32):
    """Evaluate a quadratic Bezier curve."""
    t = np.linspace(0.0, 1.0, n)[:, None]
    mt = 1.0 - t
    p0 = np.asarray(p0, dtype=np.float64)
    p1 = np.asarray(p1, dtype=np.float64)
    p2 = np.asarray(p2, dtype=np.float64)
    return (mt ** 2) * p0 + 2.0 * mt * t * p1 + (t ** 2) * p2


def stroke_polyline_asym(pts, left_w, right_w):
    """Build a closed polygon offsetting pts by left_w (left normal) and right_w (right normal)."""
    pts = np.asarray(pts, dtype=np.float64)
    left_w = np.asarray(left_w, dtype=np.float64)
    right_w = np.asarray(right_w, dtype=np.float64)
    n = len(pts)
    tangents = np.zeros_like(pts)
    tangents[0] = pts[1] - pts[0]
    tangents[-1] = pts[-1] - pts[-2]
    if n > 2:
        tangents[1:-1] = pts[2:] - pts[:-2]
    lens = np.linalg.norm(tangents, axis=1, keepdims=True)
    lens = np.where(lens < 1e-9, 1.0, lens)
    tangents = tangents / lens
    normals = np.column_stack([-tangents[:, 1], tangents[:, 0]])
    left_pts = pts + normals * left_w[:, None]
    right_pts = pts - normals * right_w[:, None]
    return np.vstack([left_pts, right_pts[::-1]])


def stroke_polyline(pts, widths):
    """Build a symmetric variable-width closed polygon around pts."""
    half = np.asarray(widths, dtype=np.float64) * 0.5
    return stroke_polyline_asym(pts, half, half)


def translate(polys, dx, dy=0.0):
    """Shift a list of polygon arrays by (dx, dy)."""
    shift = np.array([dx, dy], dtype=np.float64)
    return [p + shift for p in polys]


def build_vertical_stem(
    cx,
    y0,
    y1,
    width,
    entasis=0.045,
    top_serif=(20.0, 20.0),
    bot_serif=(20.0, 20.0),
    serif_h=SERIF_H,
    bracket_h=24.0,
    bevel=2.0,
):
    """Build a vertical monumental stem with entasis and concave Bezier bracketed serifs."""
    hw = width * 0.5
    waist_hw = hw * (1.0 - entasis)

    tl, tr = top_serif
    bl, br = bot_serif
    b_top = min(bracket_h, (y1 - y0) * 0.28)
    b_bot = min(bracket_h, (y1 - y0) * 0.28)
    lip = serif_h * 0.80

    pts = []

    if bl > 0.5:
        pts.append(np.array([[cx - hw - bl + bevel, y0], [cx - hw - bl, y0 + lip]]))
        pts.append(
            cubic_bezier(
                (cx - hw - bl, y0 + lip),
                (cx - hw - bl * 0.30, y0 + serif_h * 1.02),
                (cx - hw, y0 + serif_h + b_bot * 0.35),
                (cx - hw, y0 + serif_h + b_bot),
                n=20,
            )
        )
        y_left_start = y0 + serif_h + b_bot
    else:
        pts.append(np.array([[cx - hw, y0]]))
        y_left_start = y0

    y_left_end = y1 - serif_h - b_top if tl > 0.5 else y1
    pts.append(
        cubic_bezier(
            (cx - hw, y_left_start),
            (cx - waist_hw, y_left_start + (y_left_end - y_left_start) * 0.33),
            (cx - waist_hw, y_left_start + (y_left_end - y_left_start) * 0.67),
            (cx - hw, y_left_end),
            n=24,
        )
    )

    if tl > 0.5:
        pts.append(
            cubic_bezier(
                (cx - hw, y_left_end),
                (cx - hw, y1 - serif_h - b_top * 0.35),
                (cx - hw - tl * 0.30, y1 - serif_h * 1.02),
                (cx - hw - tl, y1 - lip),
                n=20,
            )
        )
        pts.append(np.array([[cx - hw - tl + bevel, y1]]))
    else:
        pts.append(np.array([[cx - hw, y1]]))

    if tr > 0.5:
        pts.append(np.array([[cx + hw + tr - bevel, y1], [cx + hw + tr, y1 - lip]]))
        pts.append(
            cubic_bezier(
                (cx + hw + tr, y1 - lip),
                (cx + hw + tr * 0.30, y1 - serif_h * 1.02),
                (cx + hw, y1 - serif_h - b_top * 0.35),
                (cx + hw, y1 - serif_h - b_top),
                n=20,
            )
        )
        y_right_start = y1 - serif_h - b_top
    else:
        pts.append(np.array([[cx + hw, y1]]))
        y_right_start = y1

    y_right_end = y0 + serif_h + b_bot if br > 0.5 else y0
    pts.append(
        cubic_bezier(
            (cx + hw, y_right_start),
            (cx + waist_hw, y_right_start - (y_right_start - y_right_end) * 0.33),
            (cx + waist_hw, y_right_start - (y_right_start - y_right_end) * 0.67),
            (cx + hw, y_right_end),
            n=24,
        )
    )

    if br > 0.5:
        pts.append(
            cubic_bezier(
                (cx + hw, y_right_end),
                (cx + hw, y0 + serif_h + b_bot * 0.35),
                (cx + hw + br * 0.30, y0 + serif_h * 1.02),
                (cx + hw + br, y0 + lip),
                n=20,
            )
        )
        pts.append(np.array([[cx + hw + br - bevel, y0]]))
    else:
        pts.append(np.array([[cx + hw, y0]]))

    return np.vstack(pts)


def build_inline_groove(p0, p1, width=INLINE_W, tip_len=16.0):
    """Build a chisel-pointed inline engraving polygon between p0 and p1."""
    p0 = np.asarray(p0, dtype=np.float64)
    p1 = np.asarray(p1, dtype=np.float64)
    d = p1 - p0
    L = np.linalg.norm(d)
    if L < tip_len * 2.2:
        tip_len = L * 0.35
    u = d / L
    n = np.array([-u[1], u[0]])
    hw = width * 0.5
    a = p0 + u * tip_len
    b = p1 - u * tip_len
    return np.array([
        p0,
        a + n * hw,
        b + n * hw,
        p1,
        b - n * hw,
        a - n * hw,
    ])


def build_curved_inline(pts, max_w=INLINE_W, taper_frac=0.22):
    """Build a tapered curved inline engraving groove along pts."""
    n = len(pts)
    t = np.linspace(0.0, 1.0, n)
    w = np.ones(n, dtype=np.float64) * max_w
    left_mask = t < taper_frac
    right_mask = t > (1.0 - taper_frac)
    w[left_mask] = max_w * (t[left_mask] / taper_frac) ** 0.75
    w[right_mask] = max_w * ((1.0 - t[right_mask]) / taper_frac) ** 0.75
    w[0] = 0.0
    w[-1] = 0.0
    return stroke_polyline(pts, w)


def build_slanted_foot_serif(
    x_left_base,
    x_right_base,
    slope_dx_dy,
    left_ext,
    right_ext,
    serif_h=SERIF_H,
    bracket_h=24.0,
    bevel=2.0,
):
    """Build a flat-bottomed bracketed foot serif whose upper flanks follow a slanted leg."""
    y_top = serif_h + bracket_h
    xl_top = x_left_base + slope_dx_dy * y_top
    xr_top = x_right_base + slope_dx_dy * y_top
    lip = serif_h * 0.80

    pts = [
        np.array([[x_left_base - left_ext + bevel, 0.0], [x_left_base - left_ext, lip]]),
        cubic_bezier(
            (x_left_base - left_ext, lip),
            (x_left_base - left_ext * 0.28, serif_h * 1.02),
            (x_left_base + slope_dx_dy * (serif_h + bracket_h * 0.35), serif_h + bracket_h * 0.35),
            (xl_top, y_top),
            n=18,
        ),
        np.array([[xr_top, y_top]]),
        cubic_bezier(
            (xr_top, y_top),
            (x_right_base + slope_dx_dy * (serif_h + bracket_h * 0.35), serif_h + bracket_h * 0.35),
            (x_right_base + right_ext * 0.28, serif_h * 1.02),
            (x_right_base + right_ext, lip),
            n=18,
        ),
        np.array([[x_right_base + right_ext - bevel, 0.0]]),
    ]
    return np.vstack(pts)


def build_bracketed_bar(x0, x1, cy, bar_h=16.5, flare=11.0, span=14.0):
    """Build a horizontal crossbar with subtle concave fillets at both stem junctions."""
    hh = bar_h * 0.5
    pts = [
        # Bottom edge left-to-right with fillets down into stems.
        np.array([[x0, cy - hh - flare]]),
        cubic_bezier(
            (x0, cy - hh - flare),
            (x0, cy - hh - flare * 0.22),
            (x0 + span * 0.35, cy - hh),
            (x0 + span, cy - hh),
            n=12,
        ),
        np.array([[x1 - span, cy - hh]]),
        cubic_bezier(
            (x1 - span, cy - hh),
            (x1 - span * 0.35, cy - hh),
            (x1, cy - hh - flare * 0.22),
            (x1, cy - hh - flare),
            n=12,
        ),
        # Top edge right-to-left with fillets up into stems.
        np.array([[x1, cy + hh + flare]]),
        cubic_bezier(
            (x1, cy + hh + flare),
            (x1, cy + hh + flare * 0.22),
            (x1 - span * 0.35, cy + hh),
            (x1 - span, cy + hh),
            n=12,
        ),
        np.array([[x0 + span, cy + hh]]),
        cubic_bezier(
            (x0 + span, cy + hh),
            (x0 + span * 0.35, cy + hh),
            (x0, cy + hh + flare * 0.22),
            (x0, cy + hh + flare),
            n=12,
        ),
    ]
    return np.vstack(pts)


def glyph_A(hero=False):
    """Original inscriptional A with sharp chiseled peak, flat-seated feet, and engraved right leg."""
    H = HERO_A_H if hero else CAP_H + 6.0
    w_base = 178.0 if hero else 156.0
    apex_x = w_base * 0.49
    left_foot_x = 24.0
    right_foot_x = w_base - 24.0

    thin_w = 17.5 if hero else 16.5
    thick_w = 47.0 if hero else 45.0

    # Converge both legs cleanly toward a sharp, proud peak instead of a wide flat shelf.
    l_top_x = apex_x - 3.0
    l_top_y = H - 18.0
    l_dx = l_top_x - left_foot_x
    l_dy = l_top_y
    l_sec = math.hypot(l_dx, l_dy) / l_dy
    l_hw_x = 0.5 * thin_w * l_sec
    l_slope = l_dx / l_dy

    left_leg = np.array([
        [left_foot_x - l_hw_x, 0.0],
        [l_top_x - l_hw_x, l_top_y],
        [l_top_x + l_hw_x, l_top_y],
        [left_foot_x + l_hw_x, 0.0],
    ])

    # Right thick leg tapers subtly in its top 18% so the apex narrows to a crisp stone peak.
    r_top_x = apex_x - 4.0
    r_dx = right_foot_x - r_top_x
    r_sec = math.hypot(r_dx, H) / H
    r_hw_x = 0.5 * thick_w * r_sec
    r_slope = (r_top_x - right_foot_x) / H

    ys = np.linspace(0.0, H, 48)
    frac = ys / H
    cx_r = right_foot_x + (r_top_x - right_foot_x) * frac
    # Subtle entasis along the shaft plus smooth convergence near the top peak.
    ent = 1.0 - 0.045 * np.sin(np.pi * frac)
    t_peak = np.maximum(0.0, (frac - 0.72) / 0.28)
    peak_taper = 1.0 - 0.38 * (t_peak ** 1.65)
    r_outer = np.column_stack([cx_r + r_hw_x * ent * peak_taper, ys])
    r_inner = np.column_stack([cx_r - r_hw_x * ent, ys])
    right_leg = np.vstack([r_inner, r_outer[::-1]])

    # Sculpted chiseled apex crest with subtle left-pointing inscriptional beak.
    beak_x = apex_x - (24.0 if hero else 15.0)
    peak_r_x = r_top_x + r_hw_x * 0.62
    apex_cap = np.vstack([
        np.array([[beak_x, H - 10.0], [apex_x - 2.0, H - 2.0], [peak_r_x, H]]),
        np.array([[peak_r_x + 4.0, H - 24.0], [apex_x - 6.0, H - 36.0], [l_top_x - l_hw_x, l_top_y]]),
        cubic_bezier(
            (l_top_x - l_hw_x, l_top_y),
            (l_top_x - l_hw_x - 3.0, H - 14.0),
            (beak_x + 6.0, H - 12.0),
            (beak_x, H - 10.0),
            n=14,
        ),
    ])

    # Crossbar slightly below optical center with subtle inner brackets.
    bar_y = 84.0 if hero else 76.0
    xl_bar = left_foot_x + l_slope * bar_y
    xr_bar = right_foot_x + r_slope * bar_y
    bar_poly = build_bracketed_bar(xl_bar - 2.0, xr_bar + 2.0, bar_y, bar_h=16.5, flare=8.0, span=12.0)

    left_serif = build_slanted_foot_serif(
        left_foot_x - l_hw_x,
        left_foot_x + l_hw_x,
        l_slope,
        left_ext=22.0 if hero else 18.0,
        right_ext=19.0,
        serif_h=SERIF_H,
        bracket_h=20.0,
    )
    right_serif = build_slanted_foot_serif(
        right_foot_x - r_hw_x,
        right_foot_x + r_hw_x,
        r_slope,
        left_ext=18.0,
        right_ext=22.0 if hero else 19.0,
        serif_h=SERIF_H,
        bracket_h=24.0,
    )

    # Engraved inline groove centered down the thick right leg (stops below narrowed peak).
    r_top_pt = np.array([r_top_x, H])
    r_bot_pt = np.array([right_foot_x, 0.0])
    dir_r = (r_bot_pt - r_top_pt) / np.linalg.norm(r_bot_pt - r_top_pt)
    in_start = r_top_pt + dir_r * 46.0
    in_end = r_bot_pt - dir_r * 26.0
    inline = build_inline_groove(in_start, in_end, width=INLINE_W, tip_len=16.0)

    fills = [left_leg, right_leg, apex_cap, bar_poly, left_serif, right_serif]
    cuts = [inline]
    advance = w_base + (8.0 if hero else 4.0)
    meta = {
        "left_foot": np.array([left_foot_x - l_hw_x - (22.0 if hero else 18.0), 0.0]),
        "beak": np.array([beak_x, H - 10.0]),
        "apex": np.array([apex_x, H]),
        "right_foot": np.array([right_foot_x, 0.0]),
        "H": H,
    }
    return fills, cuts, advance, meta


def glyph_S():
    """Original monumental S with smooth spine modulation, robust vertical beak serifs, and inline cut."""
    H = CAP_H
    W = 136.0

    c1 = cubic_bezier(
        (W * 0.85, H * 0.84),
        (W * 0.81, H * 0.995),
        (W * 0.59, H * 1.015),
        (W * 0.45, H * 0.995),
        n=28,
    )
    c2 = cubic_bezier(
        (W * 0.45, H * 0.995),
        (W * 0.23, H * 0.965),
        (W * 0.14, H * 0.84),
        (W * 0.16, H * 0.72),
        n=28,
    )
    c3 = cubic_bezier(
        (W * 0.16, H * 0.72),
        (W * 0.18, H * 0.58),
        (W * 0.43, H * 0.53),
        (W * 0.62, H * 0.46),
        n=32,
    )
    c4 = cubic_bezier(
        (W * 0.62, H * 0.46),
        (W * 0.84, H * 0.37),
        (W * 0.90, H * 0.24),
        (W * 0.86, H * 0.13),
        n=32,
    )
    c5 = cubic_bezier(
        (W * 0.86, H * 0.13),
        (W * 0.80, H * -0.015),
        (W * 0.52, H * -0.025),
        (W * 0.34, H * 0.005),
        n=28,
    )
    c6 = cubic_bezier(
        (W * 0.34, H * 0.005),
        (W * 0.19, H * 0.03),
        (W * 0.12, H * 0.09),
        (W * 0.10, H * 0.15),
        n=24,
    )

    pts = np.vstack([c1, c2[1:], c3[1:], c4[1:], c5[1:], c6[1:]])
    seg_lens = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    s = np.concatenate([[0.0], np.cumsum(seg_lens)])
    u = s / s[-1]

    w = (
        16.5
        + 28.5 * np.exp(-((u - 0.49) / 0.23) ** 2)
        + 4.5 * np.exp(-((u - 0.0) / 0.07) ** 2)
        + 5.5 * np.exp(-((u - 1.0) / 0.07) ** 2)
    )
    w = np.maximum(w, 16.5)
    body = stroke_polyline(pts, w)

    # Upper-right vertical serif (>= 13.5 design units thick so >= 2.2 px at 360 px wide).
    top_serif = np.vstack([
        cubic_bezier(
            (W * 0.64, H * 0.992),
            (W * 0.78, H * 0.985),
            (W * 0.88, H * 0.995),
            (W * 0.92, H * 1.015),
            n=16,
        ),
        np.array([[W * 0.945, H * 1.005], [W * 0.955, H * 0.745], [W * 0.855, H * 0.74]]),
        cubic_bezier(
            (W * 0.855, H * 0.74),
            (W * 0.84, H * 0.84),
            (W * 0.78, H * 0.92),
            (W * 0.64, H * 0.95),
            n=16,
        ),
    ])

    # Lower-left vertical serif (>= 13.5 design units thick, smooth concave blend, no kink).
    bot_serif = np.vstack([
        cubic_bezier(
            (W * 0.32, H * 0.008),
            (W * 0.18, H * 0.015),
            (W * 0.08, H * -0.005),
            (W * 0.04, H * -0.022),
            n=16,
        ),
        np.array([[W * 0.018, H * -0.012], [W * 0.018, H * 0.225], [W * 0.118, H * 0.225]]),
        cubic_bezier(
            (W * 0.118, H * 0.225),
            (W * 0.13, H * 0.13),
            (W * 0.19, H * 0.065),
            (W * 0.32, H * 0.045),
            n=16,
        ),
    ])

    mask = (u >= 0.31) & (u <= 0.68)
    inline = build_curved_inline(pts[mask], max_w=INLINE_W, taper_frac=0.25)

    fills = [body, top_serif, bot_serif]
    cuts = [inline]
    advance = W + 12.0
    return fills, cuts, advance, {}


def glyph_U():
    """Original monumental U with G1-continuous stem-to-bowl blend and engraved left stem."""
    H = CAP_H
    left_x = 34.0
    right_x = 132.0
    bowl_top = 86.0

    left_stem = build_vertical_stem(
        left_x,
        bowl_top - 2.0,
        H,
        SW_THICK,
        entasis=0.0,
        top_serif=(22.0, 18.0),
        bot_serif=(0.0, 0.0),
    )
    right_stem = build_vertical_stem(
        right_x,
        bowl_top - 2.0,
        H,
        SW_MED,
        entasis=0.0,
        top_serif=(18.0, 20.0),
        bot_serif=(0.0, 0.0),
    )

    bowl_left = cubic_bezier(
        (left_x, bowl_top),
        (left_x, 22.0),
        (left_x + 20.0, -4.0),
        (0.5 * (left_x + right_x) + 4.0, -4.0),
        n=40,
    )
    bowl_right = cubic_bezier(
        (0.5 * (left_x + right_x) + 4.0, -4.0),
        (right_x - 16.0, -4.0),
        (right_x, 22.0),
        (right_x, bowl_top),
        n=40,
    )
    b_pts = np.vstack([bowl_left, bowl_right[1:]])
    u = np.linspace(0.0, 1.0, len(b_pts))
    w = np.where(
        u <= 0.56,
        SW_THIN + (SW_THICK - SW_THIN) * (0.5 * (1.0 + np.cos(np.pi * u / 0.56))) ** 1.25,
        SW_THIN + (SW_MED - SW_THIN) * (0.5 * (1.0 - np.cos(np.pi * (u - 0.56) / 0.44))) ** 1.1,
    )
    bowl = stroke_polyline(b_pts, w)

    inline = build_inline_groove((left_x, H - 28.0), (left_x, 60.0), width=INLINE_W, tip_len=16.0)

    fills = [left_stem, right_stem, bowl]
    cuts = [inline]
    advance = right_x + 34.0
    return fills, cuts, advance, {}


def _build_bowl(stem_x, y_bot, y_top, bulge_x, max_thick=42.0):
    """Build a sculpted high-contrast upper bowl plus curved outer cheek inline."""
    ymid = 0.5 * (y_bot + y_top)
    top_seg = cubic_bezier(
        (stem_x, y_top - 8.2),
        (stem_x + (bulge_x - stem_x) * 0.60, y_top - 8.2),
        (bulge_x, y_top - 8.0),
        (bulge_x, ymid + 3.0),
        n=36,
    )
    bot_seg = cubic_bezier(
        (bulge_x, ymid + 3.0),
        (bulge_x, y_bot + 8.0),
        (stem_x + (bulge_x - stem_x) * 0.60, y_bot + 8.2),
        (stem_x, y_bot + 8.2),
        n=36,
    )
    pts = np.vstack([top_seg, bot_seg[1:]])
    u = np.linspace(0.0, 1.0, len(pts))
    w = SW_THIN + (max_thick - SW_THIN) * (np.sin(np.pi * u) ** 1.55)
    bowl_poly = stroke_polyline(pts, w)

    cheek_mask = (u >= 0.28) & (u <= 0.72)
    cheek_inline = build_curved_inline(pts[cheek_mask], max_w=7.5, taper_frac=0.28)
    return bowl_poly, cheek_inline


def glyph_R():
    """Original monumental R with engraved stem, full bowl, and seamlessly flared curved leg."""
    H = CAP_H
    stem_x = 34.0
    bulge_x = 124.0
    waist_y = 114.0

    stem = build_vertical_stem(
        stem_x,
        0.0,
        H,
        SW_THICK,
        entasis=0.045,
        top_serif=(22.0, 10.0),
        bot_serif=(22.0, 22.0),
    )
    bowl, bowl_inline = _build_bowl(stem_x, waist_y, H, bulge_x, max_thick=41.0)

    leg_c1 = cubic_bezier(
        (stem_x + 30.0, waist_y + 12.0),
        (stem_x + 64.0, waist_y - 20.0),
        (stem_x + 82.0, 16.0),
        (stem_x + 118.0, 5.5),
        n=40,
    )
    leg_c2 = cubic_bezier(
        (stem_x + 118.0, 5.5),
        (stem_x + 129.0, 3.0),
        (stem_x + 137.0, 7.5),
        (stem_x + 143.0, 17.5),
        n=16,
    )
    leg_pts = np.vstack([leg_c1, leg_c2[1:]])
    seg_lens = np.linalg.norm(np.diff(leg_pts, axis=0), axis=1)
    s = np.concatenate([[0.0], np.cumsum(seg_lens)])
    u = s / s[-1]

    leg_w = 18.0 + 25.0 * np.exp(-((u - 0.42) / 0.30) ** 2)
    tip_mask = u > 0.84
    leg_w[tip_mask] = leg_w[tip_mask] * (1.0 - 0.50 * ((u[tip_mask] - 0.84) / 0.16) ** 1.2)
    leg = stroke_polyline(leg_pts, leg_w)

    stem_inline = build_inline_groove((stem_x, H - 28.0), (stem_x, 28.0), width=INLINE_W, tip_len=16.0)
    leg_mask = (u >= 0.16) & (u <= 0.72)
    leg_inline = build_curved_inline(leg_pts[leg_mask], max_w=7.8, taper_frac=0.26)

    fills = [stem, bowl, leg]
    cuts = [stem_inline, bowl_inline, leg_inline]
    advance = stem_x + 144.0
    return fills, cuts, advance, {}


def glyph_P():
    """Original monumental P with engraved stem and generous high-contrast upper bowl."""
    H = CAP_H
    stem_x = 34.0
    bulge_x = 126.0
    waist_y = 104.0

    stem = build_vertical_stem(
        stem_x,
        0.0,
        H,
        SW_THICK,
        entasis=0.045,
        top_serif=(22.0, 10.0),
        bot_serif=(22.0, 24.0),
    )
    bowl, bowl_inline = _build_bowl(stem_x, waist_y, H, bulge_x, max_thick=42.0)
    stem_inline = build_inline_groove((stem_x, H - 28.0), (stem_x, 28.0), width=INLINE_W, tip_len=16.0)

    fills = [stem, bowl]
    cuts = [stem_inline, bowl_inline]
    advance = bulge_x + 28.0
    return fills, cuts, advance, {}


def glyph_T():
    """Original monumental T with forged chisel-beak hanging serifs and engraved central stem."""
    H = CAP_H
    W = 154.0
    cx = W * 0.5

    stem = build_vertical_stem(
        cx,
        0.0,
        H - 4.0,
        SW_THICK,
        entasis=0.045,
        top_serif=(0.0, 0.0),
        bot_serif=(24.0, 24.0),
    )

    bar_h = 17.0
    drop = 38.0
    splay = 10.0
    tip_w = 13.5
    crossbar = np.vstack([
        np.array([[0.0, H], [W, H]]),
        np.array([[W + splay, H - drop], [W + splay - tip_w, H - drop - 1.5]]),
        cubic_bezier(
            (W + splay - tip_w, H - drop - 1.5),
            (W - 6.0, H - bar_h - 6.0),
            (W - 22.0, H - bar_h),
            (cx + SW_THICK * 0.5 + 16.0, H - bar_h),
            n=20,
        ),
        cubic_bezier(
            (cx + SW_THICK * 0.5 + 16.0, H - bar_h),
            (cx + SW_THICK * 0.5 + 4.0, H - bar_h),
            (cx + SW_THICK * 0.5, H - bar_h - 6.0),
            (cx + SW_THICK * 0.5, H - bar_h - 18.0),
            n=14,
        ),
        np.array([[cx - SW_THICK * 0.5, H - bar_h - 18.0]]),
        cubic_bezier(
            (cx - SW_THICK * 0.5, H - bar_h - 18.0),
            (cx - SW_THICK * 0.5, H - bar_h - 6.0),
            (cx - SW_THICK * 0.5 - 4.0, H - bar_h),
            (cx - SW_THICK * 0.5 - 16.0, H - bar_h),
            n=14,
        ),
        cubic_bezier(
            (cx - SW_THICK * 0.5 - 16.0, H - bar_h),
            (22.0, H - bar_h),
            (6.0, H - bar_h - 6.0),
            (-splay + tip_w, H - drop - 1.5),
            n=20,
        ),
        np.array([[-splay, H - drop]]),
    ])

    inline = build_inline_groove((cx, H - 28.0), (cx, 28.0), width=INLINE_W, tip_len=16.0)

    fills = [stem, crossbar]
    cuts = [inline]
    advance = W + 10.0
    return fills, cuts, advance, {}


def glyph_H():
    """Original monumental H with twin engraved stems and concave-bracketed hairline crossbar."""
    H = CAP_H
    lx = 34.0
    rx = 144.0
    stem_w = 44.0

    left_stem = build_vertical_stem(
        lx,
        0.0,
        H,
        stem_w,
        entasis=0.045,
        top_serif=(22.0, 20.0),
        bot_serif=(22.0, 20.0),
    )
    right_stem = build_vertical_stem(
        rx,
        0.0,
        H,
        stem_w,
        entasis=0.045,
        top_serif=(20.0, 24.0),
        bot_serif=(20.0, 24.0),
    )

    cy = 128.0
    bar = build_bracketed_bar(lx + stem_w * 0.45, rx - stem_w * 0.45, cy, bar_h=16.5, flare=11.0, span=14.0)

    in_l = build_inline_groove((lx, H - 28.0), (lx, 28.0), width=INLINE_W, tip_len=16.0)
    in_r = build_inline_groove((rx, H - 28.0), (rx, 28.0), width=INLINE_W, tip_len=16.0)

    fills = [left_stem, right_stem, bar]
    cuts = [in_l, in_r]
    advance = rx + 40.0
    meta = {
        "right_top": np.array([rx + stem_w * 0.5 + 21.0, H]),
        "right_bot": np.array([rx + stem_w * 0.5 + 21.0, 0.0]),
        "rx": rx,
    }
    return fills, cuts, advance, meta


def build_wheel_apostrophe(cx, cy, radius=31.0):
    """Build the game's broken six-spoke prayer wheel with a forged apostrophe tail."""
    fills = []
    cuts = []

    ring_w = 8.4
    break_center = math.radians(38.0)
    break_half = math.radians(17.0)
    a_start = break_center + break_half
    a_end = break_center + 2.0 * math.pi - break_half
    ang = np.linspace(a_start, a_end, 96)
    ring_pts = np.column_stack([cx + radius * np.cos(ang), cy + radius * np.sin(ang)])
    rw = np.full(len(ang), ring_w)
    rw[:6] = np.linspace(ring_w * 0.58, ring_w, 6)
    rw[-6:] = np.linspace(ring_w, ring_w * 0.58, 6)
    fills.append(stroke_polyline(ring_pts, rw))

    hub_a = np.linspace(0.0, 2.0 * math.pi, 40, endpoint=False)
    hub_r = 8.0
    fills.append(np.column_stack([cx + hub_r * np.cos(hub_a), cy + hub_r * np.sin(hub_a)]))
    hole_r = 3.2
    cuts.append(np.column_stack([cx + hole_r * np.cos(hub_a), cy + hole_r * np.sin(hub_a)]))

    spoke_w = 5.4
    for k in range(6):
        th = math.radians(k * 60.0 + 5.0)
        p0 = np.array([cx + (hub_r - 1.5) * math.cos(th), cy + (hub_r - 1.5) * math.sin(th)])
        p1 = np.array([cx + (radius - 2.0) * math.cos(th), cy + (radius - 2.0) * math.sin(th)])
        pts = np.linspace(p0, p1, 10)
        fills.append(stroke_polyline(pts, np.full(10, spoke_w)))

    tail_pts = cubic_bezier(
        (cx + 12.0, cy - radius + 5.0),
        (cx + 4.0, cy - radius - 14.0),
        (cx - 10.0, cy - radius - 28.0),
        (cx - 26.0, cy - radius - 34.0),
        n=28,
    )
    tu = np.linspace(0.0, 1.0, len(tail_pts))
    tw = 11.4 * (1.0 - tu) ** 0.82
    tw[-1] = 0.0
    fills.append(stroke_polyline(tail_pts, tw))

    return fills, cuts


def build_ornaments(anchors, x_min_letters, x_max_letters, word_gap_x):
    """Build sori-tension swashes off A and H, wheel apostrophe, and engraved rule beneath."""
    orn_fills = []
    orn_cuts = []

    # 1. Leading A foot swash: emerges seamlessly from the left foot serif in a taut sori arc.
    a_foot = anchors["first_A"]["left_foot"]
    swash_a_pts = cubic_bezier(
        (a_foot[0] + 10.0, a_foot[1] + 5.5),
        (a_foot[0] - 32.0, a_foot[1] + 1.0),
        (a_foot[0] - 84.0, a_foot[1] + 10.0),
        (a_foot[0] - 122.0, a_foot[1] + 38.0),
        n=56,
    )
    u = np.linspace(0.0, 1.0, len(swash_a_pts))
    w_a = 13.8 * (1.0 - u) ** 0.82 * (0.85 + 0.25 * np.sin(np.pi * u))
    w_a[-1] = 0.0
    orn_fills.append(stroke_polyline(swash_a_pts, w_a))

    # Restrained apex spur flowing seamlessly leftward out of initial A's chiseled beak.
    a_beak = anchors["first_A"]["beak"]
    swash_a_beak = cubic_bezier(
        (a_beak[0] + 10.0, a_beak[1] + 2.0),
        (a_beak[0] - 18.0, a_beak[1] + 3.0),
        (a_beak[0] - 44.0, a_beak[1] + 8.0),
        (a_beak[0] - 64.0, a_beak[1] + 20.0),
        n=36,
    )
    ub = np.linspace(0.0, 1.0, len(swash_a_beak))
    w_ab = 10.0 * (1.0 - ub) ** 0.85
    w_ab[-1] = 0.0
    orn_fills.append(stroke_polyline(swash_a_beak, w_ab))

    # 2. Trailing H upper-right swash: echoes the stone torii kasagi lintel curve.
    h_top = anchors["final_H"]["right_top"]
    swash_h_top = cubic_bezier(
        (h_top[0] - 10.0, h_top[1] - 5.5),
        (h_top[0] + 36.0, h_top[1] - 1.5),
        (h_top[0] + 88.0, h_top[1] + 10.0),
        (h_top[0] + 128.0, h_top[1] + 38.0),
        n=56,
    )
    uh = np.linspace(0.0, 1.0, len(swash_h_top))
    w_ht = 13.8 * (1.0 - uh) ** 0.82 * (0.85 + 0.25 * np.sin(np.pi * uh))
    w_ht[-1] = 0.0
    orn_fills.append(stroke_polyline(swash_h_top, w_ht))

    # Subtle trailing spur at H's lower-right foot.
    h_bot = anchors["final_H"]["right_bot"]
    swash_h_bot = cubic_bezier(
        (h_bot[0] - 8.0, h_bot[1] + 5.5),
        (h_bot[0] + 22.0, h_bot[1] + 3.0),
        (h_bot[0] + 46.0, h_bot[1] - 5.0),
        (h_bot[0] + 64.0, h_bot[1] - 18.0),
        n=36,
    )
    uhb = np.linspace(0.0, 1.0, len(swash_h_bot))
    w_hb = 10.8 * (1.0 - uhb) ** 0.88
    w_hb[-1] = 0.0
    orn_fills.append(stroke_polyline(swash_h_bot, w_hb))

    # 3. Broken six-spoke prayer wheel apostrophe nestled between ASURA and S.
    ap_x, ap_y = anchors["apostrophe"]
    w_fills, w_cuts = build_wheel_apostrophe(ap_x, ap_y, radius=31.0)
    orn_fills.extend(w_fills)
    orn_cuts.extend(w_cuts)

    # 4. Thin forged ornamental rule beneath the wordmark with carved lotus-diamond clasp.
    rule_y = -48.0
    r_left = x_min_letters + 12.0
    r_right = x_max_letters - 8.0
    node_x = word_gap_x

    rl_pts = np.linspace([r_left, rule_y], [node_x - 42.0, rule_y], 56)
    ul = np.linspace(0.0, 1.0, 56)
    wl = 12.0 * np.minimum(1.0, (ul / 0.16) ** 0.72) * np.minimum(1.0, ((1.0 - ul) / 0.06) ** 0.72)
    wl[0] = 0.0
    wl[-1] = 0.0
    orn_fills.append(stroke_polyline(rl_pts, wl))

    rr_pts = np.linspace([node_x + 42.0, rule_y], [r_right, rule_y], 56)
    ur = np.linspace(0.0, 1.0, 56)
    wr = 12.0 * np.minimum(1.0, (ur / 0.06) ** 0.72) * np.minimum(1.0, ((1.0 - ur) / 0.16) ** 0.72)
    wr[0] = 0.0
    wr[-1] = 0.0
    orn_fills.append(stroke_polyline(rr_pts, wr))

    for side in (-1.0, 1.0):
        px = node_x + side * 31.0
        orn_fills.append(np.array([
            [px - 6.0, rule_y],
            [px, rule_y + 4.8],
            [px + 6.0, rule_y],
            [px, rule_y - 4.8],
        ]))

    rx_d, ry_d = 20.5, 14.5
    diamond = np.vstack([
        quad_bezier((node_x - rx_d, rule_y), (node_x - rx_d * 0.32, rule_y + ry_d * 0.32), (node_x, rule_y + ry_d), n=12),
        quad_bezier((node_x, rule_y + ry_d), (node_x + rx_d * 0.32, rule_y + ry_d * 0.32), (node_x + rx_d, rule_y), n=12),
        quad_bezier((node_x + rx_d, rule_y), (node_x + rx_d * 0.32, rule_y - ry_d * 0.32), (node_x, rule_y - ry_d), n=12),
        quad_bezier((node_x, rule_y - ry_d), (node_x - rx_d * 0.32, rule_y - ry_d * 0.32), (node_x - rx_d, rule_y), n=12),
    ])
    orn_fills.append(diamond)
    irx, iry = 7.0, 5.0
    orn_cuts.append(np.array([
        [node_x - irx, rule_y],
        [node_x, rule_y + iry],
        [node_x + irx, rule_y],
        [node_x, rule_y - iry],
    ]))

    return orn_fills, orn_cuts


def compose_wordmark():
    """Assemble ASURA'S PATH in a shared y-up vector coordinate system."""
    fill_polys = []
    cut_polys = []
    anchors = {}

    # Optical kerning / tracking adjustments between adjacent glyphs (design units).
    sequence = [
        ("A_hero", 0.0),
        ("S", 18.0),
        ("U", 24.0),
        ("R", 28.0),
        ("A", 18.0),
        ("APOS", 6.0),
        ("S", 14.0),
        ("SPACE", 96.0),
        ("P", 0.0),
        ("A", -16.0),
        ("T", -6.0),
        ("H", 20.0),
    ]

    x = 0.0
    x_min_letters = None
    x_max_letters = 0.0
    word_gap_x = 0.0

    for kind, kern in sequence:
        x += kern
        if kind == "SPACE":
            word_gap_x = x - kern * 0.5
            continue
        if kind == "APOS":
            anchors["apostrophe"] = (x + 30.0, CAP_H - 30.0)
            x += 60.0
            continue

        if kind == "A_hero":
            f, c, adv, meta = glyph_A(hero=True)
            anchors["first_A"] = {
                "left_foot": meta["left_foot"] + np.array([x, 0.0]),
                "beak": meta["beak"] + np.array([x, 0.0]),
                "apex": meta["apex"] + np.array([x, 0.0]),
            }
        elif kind == "A":
            f, c, adv, meta = glyph_A(hero=False)
        elif kind == "S":
            f, c, adv, meta = glyph_S()
        elif kind == "U":
            f, c, adv, meta = glyph_U()
        elif kind == "R":
            f, c, adv, meta = glyph_R()
        elif kind == "P":
            f, c, adv, meta = glyph_P()
        elif kind == "T":
            f, c, adv, meta = glyph_T()
        elif kind == "H":
            f, c, adv, meta = glyph_H()
            anchors["final_H"] = {
                "right_top": meta["right_top"] + np.array([x, 0.0]),
                "right_bot": meta["right_bot"] + np.array([x, 0.0]),
            }
        else:
            raise ValueError(f"Unknown glyph {kind}")

        tf = translate(f, x, 0.0)
        tc = translate(c, x, 0.0)
        fill_polys.extend(tf)
        cut_polys.extend(tc)

        xs = np.concatenate([p[:, 0] for p in tf])
        if x_min_letters is None:
            x_min_letters = float(xs.min())
        x_max_letters = max(x_max_letters, float(xs.max()))
        x += adv

    orn_fills, orn_cuts = build_ornaments(anchors, x_min_letters, x_max_letters, word_gap_x)
    return fill_polys, cut_polys, orn_fills, orn_cuts


def rasterize_layer(fills, cuts, bbox, out_w, out_h, ss=SUPERSAMPLE, rgb=(248, 248, 248)):
    """Rasterize vector fills minus cuts onto an RGBA image at out_w x out_h via supersampling."""
    min_x, min_y, max_x, max_y = bbox
    ss_w = out_w * ss
    ss_h = out_h * ss
    scale_x = ss_w / (max_x - min_x)
    scale_y = ss_h / (max_y - min_y)

    def to_px(poly):
        px = (poly[:, 0] - min_x) * scale_x
        py = (max_y - poly[:, 1]) * scale_y
        return list(zip(px.tolist(), py.tolist()))

    mask_img = Image.new("L", (ss_w, ss_h), 0)
    draw = ImageDraw.Draw(mask_img)
    for poly in fills:
        draw.polygon(to_px(poly), fill=255)
    for poly in cuts:
        draw.polygon(to_px(poly), fill=0)

    alpha = mask_img.resize((out_w, out_h), Image.Resampling.LANCZOS)
    rgba = Image.new("RGBA", (out_w, out_h), (rgb[0], rgb[1], rgb[2], 0))
    rgba.putalpha(alpha)
    return rgba


def tint_fill_gradient(fill_rgba, top_rgb=FILL_TOP_RGB, bot_rgb=FILL_BOT_RGB):
    """Apply a vertical silver-to-old-gold gradient across the fill's vertical ink span."""
    arr = np.array(fill_rgba, dtype=np.uint8)
    alpha = arr[:, :, 3]
    ys = np.where(alpha > 8)[0]
    y0, y1 = int(ys.min()), int(ys.max())
    h, _ = alpha.shape
    t = np.clip((np.arange(h, dtype=np.float64) - y0) / max(1, y1 - y0), 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    top = np.array(top_rgb, dtype=np.float64)
    bot = np.array(bot_rgb, dtype=np.float64)
    grad = np.round(top[None, :] * (1.0 - t[:, None]) + bot[None, :] * t[:, None]).astype(np.uint8)

    out = np.zeros_like(arr)
    out[:, :, 0] = grad[:, 0:1]
    out[:, :, 1] = grad[:, 1:2]
    out[:, :, 2] = grad[:, 2:3]
    out[:, :, 3] = alpha
    return Image.fromarray(out, mode="RGBA")


def tint_flat(layer_rgba, rgb=ORNAMENT_RGB):
    """Tint a neutral RGBA layer to a flat RGB color preserving alpha."""
    arr = np.array(layer_rgba, dtype=np.uint8)
    out = np.zeros_like(arr)
    out[:, :, 0] = rgb[0]
    out[:, :, 1] = rgb[1]
    out[:, :, 2] = rgb[2]
    out[:, :, 3] = arr[:, :, 3]
    return Image.fromarray(out, mode="RGBA")


def build_previews(fill_rgba, orn_rgba, capture_path, out_dir):
    """Composite tinted wordmark onto reference capture and produce full + 360px phone previews."""
    cap = Image.open(capture_path).convert("RGBA")
    cw, ch = cap.size

    tinted_fill = tint_fill_gradient(fill_rgba)
    tinted_orn = tint_flat(orn_rgba)
    combined = Image.alpha_composite(tinted_orn, tinted_fill)

    comb_alpha = np.array(combined.getchannel("A"))
    ink_xs = np.where(comb_alpha.max(axis=0) > 8)[0]
    ink_w_src = int(ink_xs[-1] - ink_xs[0] + 1)

    target_ink_w = round(cw * 0.40)
    scale_to_preview = target_ink_w / float(ink_w_src)
    wm_w = round(combined.width * scale_to_preview)
    wm_h = round(combined.height * scale_to_preview)
    wm_scaled = combined.resize((wm_w, wm_h), Image.Resampling.LANCZOS)

    left_x = round(cw * 0.08)
    top_y = round(ch * 0.30)

    overlay = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    overlay.paste(wm_scaled, (left_x, top_y), wm_scaled)
    ov_alpha = np.array(overlay.getchannel("A"))
    ov_xs = np.where(ov_alpha.max(axis=0) > 8)[0]
    on_canvas_ink_w = int(ov_xs[-1] - ov_xs[0] + 1)

    preview = Image.alpha_composite(cap, overlay).convert("RGB")
    preview_path = out_dir / "wordmark_preview.png"
    preview.save(preview_path, format="PNG", compress_level=6)

    phone_scale = 360.0 / float(on_canvas_ink_w)
    phone_w = round(cw * phone_scale)
    phone_h = round(ch * phone_scale)

    best_w, best_h = phone_w, phone_h
    pw_ink = 0
    for delta in (0, -1, 1, -2, 2):
        tw = phone_w + delta
        th = round(ch * (tw / float(cw)))
        ov_phone = overlay.resize((tw, th), Image.Resampling.LANCZOS)
        pa = np.array(ov_phone.getchannel("A"))
        pxs = np.where(pa.max(axis=0) > 8)[0]
        pw_ink = int(pxs[-1] - pxs[0] + 1)
        if pw_ink == 360:
            best_w, best_h = tw, th
            break

    phone_preview = preview.resize((best_w, best_h), Image.Resampling.LANCZOS)
    phone_path = out_dir / "wordmark_preview_phone.png"
    phone_preview.save(phone_path, format="PNG", compress_level=6)

    return {
        "capture_size": (cw, ch),
        "on_canvas_ink_w": on_canvas_ink_w,
        "phone_size": (best_w, best_h),
        "phone_ink_w": pw_ink,
    }


def main():
    repo_root = Path(__file__).resolve().parent.parent
    default_out = repo_root / "assets" / "source" / "title_wordmark"

    parser = argparse.ArgumentParser(description="Generate the ASURA'S PATH procedural title wordmark.")
    parser.add_argument("--out", type=Path, default=default_out, help="Output directory for PNG assets.")
    args = parser.parse_args()

    out_dir = args.out if args.out.is_absolute() else (Path.cwd() / args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    fill_polys, cut_polys, orn_fills, orn_cuts = compose_wordmark()

    all_pts = np.vstack(fill_polys + orn_fills)
    raw_min_x, raw_min_y = all_pts.min(axis=0)
    raw_max_x, raw_max_y = all_pts.max(axis=0)
    raw_w = raw_max_x - raw_min_x

    pad = raw_w * MARGIN_FRAC / (1.0 - 2.0 * MARGIN_FRAC)
    bbox = (raw_min_x - pad, raw_min_y - pad * 0.75, raw_max_x + pad, raw_max_y + pad * 0.75)
    box_w = bbox[2] - bbox[0]
    box_h = bbox[3] - bbox[1]

    out_w = OUTPUT_WIDTH
    out_h = int(round(out_w * (box_h / box_w)))

    fill_img = rasterize_layer(fill_polys, cut_polys, bbox, out_w, out_h)
    orn_img = rasterize_layer(orn_fills, orn_cuts, bbox, out_w, out_h)

    fill_path = out_dir / "wordmark_fill.png"
    orn_path = out_dir / "wordmark_ornament.png"
    fill_img.save(fill_path, format="PNG", compress_level=6)
    orn_img.save(orn_path, format="PNG", compress_level=6)

    capture_path = repo_root / CAPTURE_REL
    stats = build_previews(fill_img, orn_img, capture_path, out_dir)
    print(f"Generated wordmark ({out_w}x{out_h}) in {out_dir}")
    print(f"Preview: {stats['capture_size']}, on-canvas ink width={stats['on_canvas_ink_w']}px")
    print(f"Phone preview: {stats['phone_size']}, measured ink width={stats['phone_ink_w']}px")


if __name__ == "__main__":
    main()
