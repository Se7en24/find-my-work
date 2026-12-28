"""Find My Work launch film. Graphic reconstruction of the app (example content only), drawn with Cinetic Studio's tools.

Usage (from launch-video/):
  .venv/Scripts/python film.py --sheet out/board-wide.png            # storyboard stills, 16:9
  .venv/Scripts/python film.py --sheet out/board-tall.png --tall     # storyboard stills, 9:16
  .venv/Scripts/python film.py --movie out/picture-wide.mp4 [--height 540]
  .venv/Scripts/python film.py --movie out/picture-tall.mp4 --tall

One visual rule: the job ticket (the app's own mark) is carried through the whole day. A clock keeps the time of day.
All people, places and jobs are examples. No claims about users, ratings or earnings: the app is not launched.
"""

import argparse
import math
import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "vendor" / "cinetic" / "skills" / "cinetic-studio" / "scripts"))

import graphic as g  # noqa: E402
import lettering as lt  # noqa: E402
import numpy as np  # noqa: E402
import skia as sk  # noqa: E402
import stage  # noqa: E402

FONT = HERE.parent / "mobile" / "assets" / "fonts" / "AnekLatin-Variable.ttf"
FPS = 60

# app tokens (mobile/lib/core/tokens.dart)
INK, INK2, MUTED = 0xFF1B1F24, 0xFF3D454E, 0xFF586069
PAPER, CARD, SAGE, HAIR, EDGE = 0xFFF6F7F2, 0xFFFFFFFF, 0xFFECF0E4, 0xFFDDE1D6, 0xFF7A828A
LIME, LIME_TINT, LIME_DEEP = 0xFFC9F23F, 0xFFEAF6BF, 0xFF3E5400
BLUE, BLUE_TINT = 0xFF2459D6, 0xFFE3EBFC
SUCCESS, SUCCESS_TINT, NIGHT = 0xFF1E6B35, 0xFFE1F0E3, 0xFF14181D


# ---------------------------------------------------------------- helpers
def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * x * (10 + x * (6 * x - 15))


def span(t, a, b):
    return ease((t - a) / (b - a)) if b > a else float(t >= a)


def lerp(a, b, p):
    return a + (b - a) * p


def paint(color, alpha=1.0, stroke=0.0):
    p = sk.Paint(AntiAlias=True, Color=color)
    if alpha < 1:
        p.setAlphaf(max(0.0, alpha))
    if stroke:
        p.setStyle(sk.Paint.kStroke_Style)
        p.setStrokeWidth(stroke)
    return p


GLASS = None   # (sky, blurred sky) while an evening scene draws: cards become frosted glass, ink turns light
ON_GLASS = {INK: 0xFFFFFFFF, INK2: 0xFFE4E8EE, MUTED: 0xFFB9C1CC, EDGE: 0xFFB9C1CC}


def text(c, s, size, x, y, color=INK, *, weight=500, align=0.0, alpha=1.0, tracking=-0.01):
    if alpha <= 0.002:
        return None
    if GLASS is not None:
        color = ON_GLASS.get(color, color)
    run = lt.shape(FONT, s, tracking=tracking, axes={"wght": weight}).place(size, x, y, align=align)
    c.drawPath(run.path, paint(color, alpha))
    return run


def width(s, size, weight=500, tracking=-0.01):
    return lt.shape(FONT, s, tracking=tracking, axes={"wght": weight}).width(size)


def rrect(c, x, y, w, h, r, color, alpha=1.0, stroke=0.0):
    rr = sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(x, y, w, h), r, r)
    if GLASS is not None and not stroke and color in (CARD, SAGE, PAPER):
        sky, frosted, base = GLASS
        c.save()
        c.clipRRect(rr, doAntiAlias=True)
        c.setMatrix(base)                      # the frosted sky is fixed to the scene, not to a moving or pressed control
        c.drawImage(frosted, 0, 0, sk.SamplingOptions(), paint(CARD, alpha))
        c.drawRRect(rr, paint(CARD, alpha * (0.16 if color == CARD else 0.08)))
        c.restore()
        c.drawRRect(rr, paint(CARD, alpha * 0.32, 1.5))
        return
    if GLASS is not None and stroke and color == HAIR:
        return
    if GLASS is None and not stroke and color == CARD and alpha > 0.05 and w > 120:
        sh = paint(INK, 0.07 * alpha)          # soft depth under every card on paper
        sh.setMaskFilter(sk.MaskFilter.MakeBlur(sk.kNormal_BlurStyle, max(6.0, h * 0.06)))
        c.drawRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(x, y + h * 0.05, w, h), r, r), sh)
    c.drawRRect(rr, paint(color, alpha, stroke))


def chip(c, s, x, y, size, *, fill=SAGE, ink=INK, weight=500, alpha=1.0, outline=None):
    w = width(s, size, weight) + size * 1.3
    h = size * 1.9
    rrect(c, x, y, w, h, h / 2, fill, alpha)
    if GLASS is not None and fill == LIME:
        ink = NIGHT
    if outline:
        rrect(c, x, y, w, h, h / 2, outline, alpha, 2)
    text(c, s, size, x + size * 0.65, y + h * 0.68, ink, weight=weight, alpha=alpha)
    return w


def button(c, s, x, y, w, h, *, fill=INK, ink=CARD, alpha=1.0, pressed=0.0):
    if GLASS is not None and fill == INK:
        fill, ink = PAPER, INK
    k = 1 - 0.04 * pressed
    cx, cy = x + w / 2, y + h / 2
    c.save()
    c.translate(cx, cy)
    c.scale(k, k)
    if GLASS is not None and fill == PAPER:
        c.drawRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(-w / 2, -h / 2, w, h), h * 0.22, h * 0.22), paint(PAPER, alpha))
        ink = NIGHT
    else:
        rrect(c, -w / 2, -h / 2, w, h, h * 0.22, fill, alpha)
    text(c, s, h * 0.36, 0, h * 0.13, ink, weight=600, align=0.5, alpha=alpha)
    c.restore()


def mark(c, cx, cy, size, alpha=1.0):
    """The app mark (website/public/mark.svg): an ink tile holding a lime ticket."""
    s = size / 96
    c.save()
    c.translate(cx - size / 2, cy - size / 2)
    c.scale(s, s)
    rrect(c, 0, 0, 96, 96, 22, INK, alpha)
    ticket(c, 20, 26, 56, 44, LIME, INK, alpha)
    c.restore()


def ticket(c, x, y, w, h, fill, ink, alpha=1.0):
    """The ticket shape of the mark at any size: notched card, perforation, dot and two bars."""
    k = w / 56
    path = sk.Path()
    path.addRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(x, y, w, h), 4 * k, 4 * k))
    notch = sk.Path()
    notch.addCircle(x + 18 * k, y, 5 * k)
    notch.addCircle(x + 18 * k, y + h, 5 * k)
    path = sk.Op(path, notch, sk.PathOp.kDifference_PathOp)
    c.drawPath(path, paint(fill, alpha))
    dots = paint(ink, alpha)
    for i in range(5):
        c.drawCircle(x + 18 * k, y + (10 + i * 6) * k, 1.25 * k, dots)
    c.drawCircle(x + 9 * k, y + h / 2, 5 * k, dots)
    rrect(c, x + 26 * k, y + 13 * k, 22 * k, 5 * k, 2.5 * k, ink, alpha)
    rrect(c, x + 26 * k, y + 25 * k, 14 * k, 5 * k, 2.5 * k, ink, alpha)


_SKY = {}


def sky(F):
    """Kottayam at night, drawn: deep blue to a last warm band, palms and the river's reflection. Cached per frame size."""
    key = (F.w, F.h)
    if key in _SKY:
        return _SKY[key]
    surf = sk.Surface(F.w, F.h)
    c = surf.getCanvas()
    grad = sk.GradientShader.MakeLinear([(0, 0), (0, F.h * 0.72)], [0xFF101A33, 0xFF263562, 0xFF6B4A78, 0xFFE08A5C], [0, 0.45, 0.8, 1.0])
    p = sk.Paint(AntiAlias=True)
    p.setShader(grad)
    c.drawRect(sk.Rect.MakeWH(F.w, F.h * 0.72), p)
    water = sk.GradientShader.MakeLinear([(0, F.h * 0.72), (0, F.h)], [0xFF3A2E4A, 0xFF0C1222], [0, 1])
    p2 = sk.Paint(AntiAlias=True)
    p2.setShader(water)
    c.drawRect(sk.Rect.MakeXYWH(0, F.h * 0.72, F.w, F.h * 0.28), p2)
    c.drawCircle(F.w * 0.78, F.h * 0.2, F.u * 46, paint(0xFFF4EFD8))
    glow = paint(0xFFF4EFD8, 0.18)
    glow.setMaskFilter(sk.MaskFilter.MakeBlur(sk.kNormal_BlurStyle, F.u * 60))
    c.drawCircle(F.w * 0.78, F.h * 0.2, F.u * 90, glow)
    rng = np.random.default_rng(7)
    for _ in range(90):   # stars
        c.drawCircle(float(rng.uniform(0, F.w)), float(rng.uniform(0, F.h * 0.45)), float(rng.uniform(0.6, 1.8)) * F.u, paint(0xFFFFFFFF, float(rng.uniform(0.2, 0.7))))
    shore = sk.Path()
    shore.moveTo(0, F.h * 0.72)
    for i in range(0, 41):
        x = F.w * i / 40
        shore.lineTo(x, F.h * (0.70 - 0.012 * math.sin(i * 0.9) - 0.006 * math.sin(i * 2.3)))
    shore.lineTo(F.w, F.h * 0.73)
    shore.lineTo(0, F.h * 0.73)
    shore.close()
    c.drawPath(shore, paint(0xFF0B0F18))
    for i, (px, hgt, lean) in enumerate([(0.06, 0.3, 0.06), (0.14, 0.24, -0.04), (0.29, 0.34, 0.03), (0.52, 0.22, -0.05), (0.67, 0.31, 0.05), (0.9, 0.27, -0.03)]):
        palm(c, F.w * px, F.h * 0.7, min(F.w, F.h) * hgt, lean, F.u)
    # reflection: the band and the moon on the water, broken into strokes
    for i in range(26):
        y = F.h * (0.75 + i * 0.009)
        wv = F.w * (0.05 + 0.03 * math.sin(i * 1.7))
        c.drawLine(F.w * 0.78 - wv, y, F.w * 0.78 + wv, y, paint(0xFFF4EFD8, 0.22 * (1 - i / 26), 2 * F.u))
    img = surf.makeImageSnapshot()
    frost = sk.Surface(F.w, F.h)
    fc = frost.getCanvas()
    fp = sk.Paint()
    fp.setImageFilter(sk.ImageFilters.Blur(F.u * 36, F.u * 36, sk.TileMode.kClamp))
    fc.drawImage(img, 0, 0, sk.SamplingOptions(), fp)
    _SKY[key] = (img, frost.makeImageSnapshot())
    return _SKY[key]


def palm(c, x, base, h, lean, u):
    ink = paint(0xFF0B0F18)
    trunk = sk.Path()
    tx = x + h * lean
    trunk.moveTo(x - 5 * u, base)
    trunk.quadTo(x + h * lean * 0.3, base - h * 0.5, tx - 2 * u, base - h)
    trunk.lineTo(tx + 2 * u, base - h)
    trunk.quadTo(x + h * lean * 0.3 + 8 * u, base - h * 0.5, x + 5 * u, base)
    trunk.close()
    c.drawPath(trunk, ink)
    for k in range(7):
        a = -math.pi / 2 + (k - 3) * 0.48
        leaf = sk.Path()
        ex, ey = tx + math.cos(a) * h * 0.34, base - h + math.sin(a) * h * 0.2 + h * 0.08 * abs(k - 3)
        leaf.moveTo(tx, base - h)
        leaf.quadTo((tx + ex) / 2, base - h - h * 0.08, ex, ey)
        leaf.quadTo((tx + ex) / 2, base - h - h * 0.02, tx, base - h + 3 * u)
        c.drawPath(leaf, ink)


# ---------------------------------------------------------------- app pieces (reconstructed, example content)
JOB = {"title": "Kitchen helper", "where": "Hotel Meenachil", "pay": "Rs 700", "unit": " / day",
       "time": "Tonight 6 PM - 11 PM", "place": "0.9 km, Kottayam"}


def job_card(c, x, y, w, *, alpha=1.0, fields=1.0, highlight=0.0, badge=None, scale_text=1.0):
    """The job card as the app draws it. fields 0..1 fills the lines in order (the post form)."""
    s = w / 520 * scale_text
    h = 300 * s
    rrect(c, x, y, w, h, 22 * s, CARD, alpha)
    rrect(c, x, y, w, h, 22 * s, HAIR, alpha, 2)
    steps = [span(fields, i / 4, (i + 1) / 4) for i in range(4)]
    text(c, JOB["title"], 34 * s, x + 30 * s, y + 62 * s, INK, weight=650, alpha=alpha * steps[0])
    text(c, JOB["where"], 22 * s, x + 30 * s, y + 96 * s, MUTED, alpha=alpha * steps[0])
    if highlight > 0:
        pw = width(JOB["pay"], 46 * s, 700) + 24 * s
        rrect(c, x + 18 * s, y + 118 * s, pw * highlight, 62 * s, 14 * s, LIME, alpha)
    run = text(c, JOB["pay"], 46 * s, x + 30 * s, y + 165 * s, INK, weight=700, alpha=alpha * steps[1])
    if run is not None:
        text(c, JOB["unit"], 22 * s, run.ink[2] + 4 * s, y + 165 * s, MUTED, alpha=alpha * steps[1])
    clock_icon(c, x + 42 * s, y + 210 * s, 11 * s, INK2, alpha * steps[2])
    text(c, JOB["time"], 24 * s, x + 64 * s, y + 219 * s, INK, alpha=alpha * steps[2])
    pin_icon(c, x + 42 * s, y + 256 * s, 10 * s, INK2, alpha * steps[3])
    text(c, JOB["place"], 24 * s, x + 64 * s, y + 265 * s, INK, alpha=alpha * steps[3])
    if badge:
        chip(c, badge, x + w - width(badge, 20 * s) - 56 * s, y + 30 * s, 20 * s, fill=LIME_TINT, ink=LIME_DEEP, alpha=alpha)
    return h


def clock_icon(c, cx, cy, r, color, alpha=1.0):
    c.drawCircle(cx, cy, r, paint(color, alpha, max(1.5, r * 0.18)))
    p = paint(color, alpha, max(1.5, r * 0.18))
    c.drawLine(cx, cy, cx, cy - r * 0.6, p)
    c.drawLine(cx, cy, cx + r * 0.45, cy + r * 0.2, p)


def pin_icon(c, cx, cy, r, color, alpha=1.0):
    path = sk.Path()
    path.addCircle(cx, cy - r * 0.2, r * 0.75)
    path.moveTo(cx - r * 0.65, cy + r * 0.15)
    path.lineTo(cx, cy + r * 1.15)
    path.lineTo(cx + r * 0.65, cy + r * 0.15)
    path.close()
    c.drawPath(path, paint(color, alpha, max(1.5, r * 0.2)))


def phone(c, cx, cy, h, *, alpha=1.0):
    """A plain phone outline; returns the screen rectangle (x, y, w, h)."""
    w = h * 0.47
    x, y = cx - w / 2, cy - h / 2
    rrect(c, x, y, w, h, w * 0.13, INK, alpha)
    sx, sy, sw, sh = x + w * 0.04, y + w * 0.04, w * 0.92, h - w * 0.08
    rrect(c, sx, sy, sw, sh, w * 0.1, PAPER, alpha)
    return sx, sy, sw, sh


def stars(c, x, y, size, n_full, alpha=1.0):
    for i in range(5):
        star(c, x + i * size * 1.25 + size / 2, y, size / 2, INK if i < n_full else HAIR, alpha)


def star(c, cx, cy, r, color, alpha):
    if GLASS is not None:
        color, alpha = (LIME, alpha) if color == INK else (CARD, alpha * 0.3)
    path = sk.Path()
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pt = (cx + rr * math.cos(a), cy + rr * math.sin(a))
        path.moveTo(*pt) if i == 0 else path.lineTo(*pt)
    path.close()
    c.drawPath(path, paint(color, alpha))


def tick(c, cx, cy, r, color, alpha=1.0, draw=1.0):
    p = paint(color, alpha, r * 0.28)
    p.setStrokeCap(sk.Paint.kRound_Cap)
    path = sk.Path()
    path.moveTo(cx - r * 0.55, cy)
    path.lineTo(cx - r * 0.12, cy + r * 0.45)
    path.lineTo(cx + r * 0.6, cy - r * 0.45)
    if draw < 1:
        meas = sk.PathMeasure(path, False)
        seg = sk.Path()
        meas.getSegment(0, meas.getLength() * draw, seg, True)
        path = seg
    c.drawPath(path, p)


# ---------------------------------------------------------------- layout
@dataclass(frozen=True)
class Frame:
    w: int
    h: int

    @property
    def tall(self):
        return self.h > self.w

    @property
    def u(self):  # one unit = 1 px at a 1080 short edge
        return min(self.w, self.h) / 1080


def caption(c, F, s, t_in, t_out, t, *, y=None, color=INK, size=None, x=None, align=0.5):
    """One editorial line that arrives from below and leaves upward. '|' breaks the line in the tall cut only."""
    a = span(t, t_in, t_in + 0.35) * (1 - span(t, t_out - 0.3, t_out))
    if a <= 0:
        return
    size = size or (62 if not F.tall else 64) * F.u
    lines = [p.strip() for p in s.split("|")] if F.tall else [s.replace("|", " ").replace("  ", " ")]
    y = y if y is not None else F.h * (0.88 if not F.tall else 0.84) - (len(lines) - 1) * size * 1.2
    x = x if x is not None else F.w / 2
    dy = (1 - span(t, t_in, t_in + 0.45)) * 18 * F.u - span(t, t_out - 0.3, t_out) * 12 * F.u
    for i, ln in enumerate(lines):
        text(c, ln, size, x, y + dy + i * size * 1.2, color, weight=560, align=align, alpha=a, tracking=-0.02)


def clock(c, F, t, label, *, color=INK, alpha=1.0):
    x = F.w - (70 if not F.tall else 60) * F.u
    y = (90 if not F.tall else 130) * F.u
    text(c, label, 40 * F.u, x, y, color, weight=650, align=1.0, alpha=alpha, tracking=-0.02)


# ---------------------------------------------------------------- the shots (absolute seconds)
# wide 60 s. The tall cut reuses shots 1, 2, 3, 5, 8, 9 on a 30 s clock (see TALL_MAP).
# Four cuts. A tall cut plays each scene's own timings faster than its wide cut (see draw()).
CUTS = {
    "short": {
        "wide": [("open", 4.5), ("post", 6.0), ("feed", 6.5), ("private", 6.5), ("apply", 7.0), ("coming", 6.5), ("done", 8.0),
                 ("safe", 6.5), ("end", 8.5)],                                                                   # 60 s
        "tall": [("open", 3.5), ("post", 4.5), ("feed", 5.0), ("apply", 5.5), ("safe", 4.5), ("end", 7.0)],      # 30 s
    },
    "full": {
        "wide": [("open", 4.5), ("post", 5.5), ("checked", 4.5), ("feed", 5.5), ("filters", 4.5), ("private", 5.5), ("apply", 6.0),
                 ("contact", 4.5), ("rescue", 5.5), ("coming", 5.0), ("fair", 5.5), ("done", 5.5), ("paid", 4.5), ("standing", 4.5),
                 ("safe", 5.0), ("modes", 4.5), ("more", 5.5), ("end", 7.0)],                                     # 93 s
        "tall": [("open", 3.5), ("post", 4.0), ("feed", 4.0), ("filters", 3.5), ("apply", 4.5), ("rescue", 4.5), ("fair", 4.5),
                 ("done", 4.0), ("paid", 3.5), ("safe", 4.0), ("more", 4.5), ("end", 6.0)],                       # 50.5 s
    },
}
CUT = "full"   # set by main(); the short cut has no rescue, so Anu stays the worker all evening


def worker():
    return ("Binu R.", "he") if CUT == "full" else ("Anu N.", "she")


def shot_open(c, F, t, d):
    """'One helper short tonight.' The gap after 'helper' opens into an empty, dashed place: the missing person."""
    c.clear(PAPER)
    clock(c, F, t, "4:00 PM", alpha=span(t, 0.2, 0.7))
    if F.tall:
        return shot_open_tall(c, F, t, d)
    size = 104 * F.u
    left, right = "One helper", "short tonight."
    gap = span(t, 1.4, 2.6) * (F.w * (0.18 if not F.tall else 0.26))
    wl, wr = width(left, size, 620), width(right, size, 620)
    total = wl + wr + size * 0.28 + gap
    x0 = F.w / 2 - total / 2
    y = F.h * 0.47
    a1 = span(t, 0.15, 0.6)
    a2 = span(t, 0.45, 0.9)
    text(c, left, size, x0, y, INK, weight=620, alpha=a1, tracking=-0.025)
    text(c, right, size, x0 + wl + size * 0.28 + gap, y, INK, weight=620, alpha=a2, tracking=-0.025)
    if gap > 1:
        # the empty place, dashed like the ticket's perforation
        gw, gh = gap * 0.8, size * 1.05
        gx, gy = x0 + wl + size * 0.14 + (gap - gw) / 2 + size * 0.07, y - size * 0.82
        p = paint(EDGE, span(t, 1.8, 2.4), 3 * F.u)
        p.setPathEffect(sk.DashPathEffect.Make([10 * F.u, 9 * F.u], 0))
        c.drawRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(gx, gy, gw, gh), 14 * F.u, 14 * F.u), p)
        text(c, "?", size * 0.6, gx + gw / 2, gy + gh * 0.68, EDGE, weight=500, align=0.5, alpha=span(t, 2.2, 2.8))


def shot_open_tall(c, F, t, d):
    size = 120 * F.u
    gap = span(t, 1.4, 2.6) * 230 * F.u
    y1 = F.h * 0.42 - gap / 2
    y2 = F.h * 0.42 + size * 1.1 + gap / 2
    text(c, "One helper", size, F.w / 2, y1, INK, weight=620, align=0.5, alpha=span(t, 0.15, 0.6), tracking=-0.025)
    text(c, "short tonight.", size, F.w / 2, y2, INK, weight=620, align=0.5, alpha=span(t, 0.45, 0.9), tracking=-0.025)
    if gap > 1:
        gw, gh = F.w * 0.5, gap * 0.78
        gx, gy = F.w / 2 - gw / 2, y1 + size * 0.32 + (gap - gh) / 2 - size * 0.05
        p = paint(EDGE, span(t, 1.8, 2.4), 3 * F.u)
        p.setPathEffect(sk.DashPathEffect.Make([10 * F.u, 9 * F.u], 0))
        c.drawRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(gx, gy, gw, gh), 14 * F.u, 14 * F.u), p)
        text(c, "?", 70 * F.u, F.w / 2, gy + gh * 0.62, EDGE, weight=500, align=0.5, alpha=span(t, 2.2, 2.8))


def card_rect(F):
    if F.tall:
        w = F.w * 0.82
        return F.w / 2 - w / 2, F.h * 0.33, w
    w = F.w * 0.40
    return F.w / 2 - w / 2, F.h * 0.2, w


def shot_post(c, F, t, d):
    """The empty place becomes the post: the card fills in, line by line, and is posted."""
    c.clear(PAPER)
    clock(c, F, t, "4:02 PM")
    x, y, w = card_rect(F)
    grow = span(t, 0.0, 0.6)
    fields = span(t, 0.5, 3.4)
    alpha = grow
    cw = lerp(w * 0.35, w, grow)
    job_card(c, F.w / 2 - cw / 2, y, cw, alpha=alpha, fields=fields)
    by = y + 300 * (w / 520) + 40 * F.u
    press = span(t, 4.0, 4.15) * (1 - span(t, 4.15, 4.4))
    if t <= 4.3:
        button(c, "Post job", F.w / 2 - w / 2, by, w, 84 * F.u, fill=BLUE, alpha=span(t, 3.2, 3.6), pressed=press)
    else:
        rrect(c, F.w / 2 - w / 2, by, w, 84 * F.u, 84 * F.u * 0.22, SUCCESS)
        text(c, "Posted", 30 * F.u, F.w / 2 + 22 * F.u, by + 53 * F.u, CARD, weight=600, align=0.5, alpha=span(t, 4.4, 4.7))
    if t > 4.3:
        tick(c, F.w / 2 - 70 * F.u, by + 42 * F.u, 24 * F.u, CARD, span(t, 4.3, 4.5), draw=span(t, 4.3, 4.7))
    caption(c, F, "Post a short job|in a minute.", 0.7, d, t)


FEED = [("Shop help", "Rs 500", "Tomorrow 10 AM - 2 PM", "1.6 km"), ("Event serving", "Rs 900", "Sat 5 PM - 11 PM", "3.2 km"),
        ("Loading", "Rs 600", "Today 7 AM - 11 AM", "4.1 km")]


def mini_card(c, x, y, w, row, alpha=1.0):
    s = w / 520
    h = 190 * s
    rrect(c, x, y, w, h, 20 * s, CARD, alpha)
    rrect(c, x, y, w, h, 20 * s, HAIR, alpha, 2)
    text(c, row[0], 30 * s, x + 28 * s, y + 52 * s, INK, weight=640, alpha=alpha)
    text(c, row[1], 38 * s, x + 28 * s, y + 106 * s, INK, weight=700, alpha=alpha)
    text(c, row[2], 22 * s, x + 28 * s, y + 152 * s, INK2, alpha=alpha)
    text(c, row[3], 22 * s, x + w - 28 * s, y + 52 * s, MUTED, align=1.0, alpha=alpha)
    return h


def shot_feed(c, F, t, d):
    """The posted card drops into a worker's phone, first in the list because it is the nearest. The pay is marked."""
    c.clear(PAPER)
    clock(c, F, t, "4:03 PM")
    ph = F.h * (0.86 if not F.tall else 0.62)
    cx = F.w * (0.5 if F.tall else 0.34)
    cy = F.h * (0.52 if not F.tall else 0.4)
    sx, sy, sw, sh = phone(c, cx, cy, ph, alpha=1.0)
    c.save()
    c.clipRect(sk.Rect.MakeXYWH(sx, sy, sw, sh))
    pad = sw * 0.06
    text(c, "Work near you. Today.", sw * 0.068, sx + pad, sy + sw * 0.2, INK, weight=650)
    chip(c, "Today", sx + pad, sy + sw * 0.27, sw * 0.04, fill=INK, ink=CARD)
    chip(c, "Near Kottayam", sx + pad + sw * 0.21, sy + sw * 0.27, sw * 0.04)
    top = sy + sw * 0.42
    cw = sw - 2 * pad
    drop = span(t, 0.3, 1.3)
    push = drop * (300 * cw / 520 + 20)
    yy = top + push
    for row in FEED:
        yy += mini_card(c, sx + pad, yy, cw, row) + 20
    c.restore()
    # the card arrives from above the phone
    start_y = sy - 300 * (cw / 520) - 60 * F.u
    job_card(c, sx + pad, lerp(start_y, top, drop), cw, highlight=span(t, 1.8, 2.4), badge="New" if t > 1.3 else None)
    if F.tall:
        caption(c, F, "Workers nearby see it.|Pay shown first.", 0.9, d, t)
    else:
        caption(c, F, "Workers nearby see it.", 0.9, d, t, x=F.w * 0.56, y=F.h * 0.47, align=0.0, size=70 * F.u)
        caption(c, F, "Pay shown first.", 1.8, d, t, x=F.w * 0.56, y=F.h * 0.47 + 92 * F.u, align=0.0, size=70 * F.u)


def shot_private(c, F, t, d):
    """For a home job the place is an area, not a door. After the employer accepts, the circle closes onto the pin."""
    c.clear(PAPER)
    clock(c, F, t, "4:20 PM")
    mw = F.w * (0.5 if not F.tall else 0.84)
    mh = F.h * (0.56 if not F.tall else 0.4)
    mx, my = F.w / 2 - mw / 2, F.h * (0.08 if not F.tall else 0.16)
    rrect(c, mx, my, mw, mh, 28 * F.u, SAGE)
    c.save()
    c.clipRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(mx, my, mw, mh), 28 * F.u, 28 * F.u))
    road = paint(CARD, 1, 22 * F.u)
    for i in range(6):
        c.drawLine(mx - 50, my + mh * (0.1 + i * 0.18), mx + mw + 50, my + mh * (0.02 + i * 0.2), road)
    for i in range(5):
        c.drawLine(mx + mw * (0.1 + i * 0.22), my - 50, mx + mw * (0.04 + i * 0.24), my + mh + 50, road)
    c.drawPath(river(mx, my, mw, mh), paint(0xFFCFE0E8))
    pcx, pcy = mx + mw * 0.56, my + mh * 0.5
    close = span(t, 2.6, 3.6)
    r = lerp(mh * 0.34, 18 * F.u, close)
    c.drawCircle(pcx, pcy, r, paint(LIME, 0.45 * (1 - close) + 0.0))
    c.drawCircle(pcx, pcy, r, paint(INK, 1 - close, 3 * F.u))
    if close > 0.6:
        pin_icon(c, pcx, pcy - 8 * F.u, 26 * F.u * span(t, 3.2, 3.6), INK, 1)
    c.restore()
    label = "About 2 to 4 km away" if close < 0.5 else "Behind the temple gate"
    ly = my + mh + 70 * F.u
    text(c, label, 38 * F.u, mx, ly, INK, weight=600)
    if 2.0 < t:
        cw = width("Accepted", 26 * F.u) + 34 * F.u
        chip(c, "Accepted", mx + mw - cw, ly - 36 * F.u, 26 * F.u, fill=SUCCESS_TINT, ink=SUCCESS, alpha=span(t, 2.0, 2.4))
    caption(c, F, "Home address stays private|until you accept.", 0.6, d, t)


def river(x, y, w, h):
    p = sk.Path()
    p.moveTo(x - 20, y + h * 0.72)
    p.cubicTo(x + w * 0.3, y + h * 0.55, x + w * 0.45, y + h * 0.95, x + w + 20, y + h * 0.78)
    p.lineTo(x + w + 20, y + h * 0.86)
    p.cubicTo(x + w * 0.45, y + h * 1.03, x + w * 0.3, y + h * 0.63, x - 20, y + h * 0.8)
    p.close()
    return p


def person_row(c, x, y, w, name, note, state, alpha=1.0, u=1.0):
    h = 120 * u
    rrect(c, x, y, w, h, 18 * u, CARD, alpha)
    rrect(c, x, y, w, h, 18 * u, HAIR, alpha, 2)
    c.drawCircle(x + 56 * u, y + h / 2, 30 * u, paint(CARD, alpha * 0.22) if GLASS is not None else paint(SAGE, alpha))
    text(c, name[0], 30 * u, x + 56 * u, y + h / 2 + 11 * u, INK, weight=650, align=0.5, alpha=alpha)
    text(c, name, 30 * u, x + 104 * u, y + 52 * u, INK, weight=640, alpha=alpha)
    text(c, note, 22 * u, x + 104 * u, y + 88 * u, MUTED, alpha=alpha)
    if state:
        label, fill, ink = state
        bw = width(label, 22 * u, 600) + 40 * u
        rrect(c, x + w - bw - 24 * u, y + h / 2 - 26 * u, bw, 52 * u, 14 * u, fill, alpha)
        text(c, label, 22 * u, x + w - bw / 2 - 24 * u, y + h / 2 + 8 * u, ink, weight=600, align=0.5, alpha=alpha)
    return h


def shot_apply(c, F, t, d):
    """Applications arrive under the card. One tap accepts; the next becomes the backup."""
    c.clear(PAPER)
    clock(c, F, t, "4:40 PM")
    x, y, w = card_rect(F)
    y = F.h * (0.08 if not F.tall else 0.12)
    s = w / 520
    job_card(c, x, y, w, badge="2 applied" if t > 1.4 else None)
    u = F.u * (1.0 if not F.tall else 1.15)
    ry = y + 300 * s + 30 * u
    rows = [("Anu N.", "I can reach on time", 0.4), ("Binu R.", "6 jobs done", 1.0)]
    for i, (name, note, when) in enumerate(rows):
        a = span(t, when, when + 0.4)
        if i == 0:
            state = ("Confirmed", SUCCESS_TINT, SUCCESS) if t > 2.6 else ("Accept", BLUE, CARD)
        else:
            state = ("Backup", LIME_TINT, LIME_DEEP) if t > 3.8 else ("Accept as backup", BLUE, CARD)
        ry += person_row(c, x, ry + (1 - a) * 20 * u, w, name, note, state, a, u) + 20 * u
    caption(c, F, "Apply in one tap.|Keep a backup.", 0.5, d, t)


def sheet(c, F, x, y, w, title, lines, buttons, alpha=1.0):
    u = w / 640
    h = (130 + 46 * len(lines) + 104 * len(buttons)) * u
    rrect(c, x, y, w, h, 30 * u, CARD, alpha)
    rrect(c, x + w / 2 - 36 * u, y + 16 * u, 72 * u, 8 * u, 4 * u, HAIR, alpha)
    text(c, title, 40 * u, x + 36 * u, y + 84 * u, INK, weight=650, alpha=alpha)
    yy = y + 130 * u
    for ln in lines:
        text(c, ln, 26 * u, x + 36 * u, yy, INK2, alpha=alpha)
        yy += 46 * u
    yy += 10 * u
    for label, fill, ink, pressed in buttons:
        button(c, label, x + 36 * u, yy, w - 72 * u, 80 * u, fill=fill, ink=ink, alpha=alpha, pressed=pressed)
        yy += 104 * u
    return h


def shot_coming(c, F, t, d):
    """Before the shift the worker is asked once. 'Yes, I'm coming' turns into a tick on the employer's card."""
    c.clear(PAPER)
    clock(c, F, t, "5:30 PM")
    w = F.w * (0.4 if not F.tall else 0.84)
    x = F.w / 2 - w / 2
    y = F.h * (0.12 if not F.tall else 0.26)
    gone = span(t, 3.2, 3.6)
    press = span(t, 2.6, 2.75) * (1 - span(t, 2.75, 3.0))
    if gone < 1:
        sheet(c, F, x, y + gone * 40 * F.u, w, "Still coming?", ["Kitchen helper, tonight 6 PM", "Hotel Meenachil"],
              [("Yes, I'm coming", INK, CARD, press), ("I cannot come", SAGE, INK, 0)], alpha=span(t, 0.6, 1.0) * (1 - gone))
    if t > 3.4:
        u = F.u * (1.0 if not F.tall else 1.15)
        a = span(t, 3.4, 3.8)
        name, pron = worker()
        person_row(c, x, F.h * (0.3 if not F.tall else 0.36), w, name, f"Said {pron} is coming, 5:32 PM", ("Coming", SUCCESS_TINT, SUCCESS), a, u)
    caption(c, F, "A quick check|before the shift.", 0.5, d, t)


def shot_done(c, F, t, d):
    """11 PM. The night ground of the website. Attendance is marked, both sides rate, the pay goes hand to hand."""
    global GLASS
    night = span(t, 0.0, 0.9)
    c.clear(PAPER)
    img, frost = sky(F)
    c.drawImage(img, 0, 0, sk.SamplingOptions(), paint(CARD, night))
    GLASS = (img, frost, c.getTotalMatrix()) if night > 0.5 else None
    clock(c, F, t, "11:00 PM", color=PAPER if night > 0.5 else INK)
    w = F.w * (0.4 if not F.tall else 0.84)
    x = F.w / 2 - w / 2
    u = F.u * (1.2 if not F.tall else 1.15)
    y = F.h * (0.16 if not F.tall else 0.2)
    person_row(c, x, y, w, worker()[0], "Kitchen helper", ("Came", SUCCESS_TINT, SUCCESS) if t > 1.4 else ("Came?", SAGE, INK), span(t, 0.8, 1.2), u)
    ry = y + 150 * u
    a = span(t, 2.0, 2.4)
    rrect(c, x, ry, w, 150 * u, 18 * u, CARD, a)
    text(c, "Rate Hotel Meenachil", 28 * u, x + 32 * u, ry + 50 * u, INK, weight=640, alpha=a)
    stars(c, x + 32 * u, ry + 100 * u, 40 * u, int(min(4, max(0, (t - 2.4) / 0.25))), a)
    tx = x + 32 * u
    for i, tag in enumerate(["On-time pay", "Respectful", "Clear instructions"]):
        b = span(t, 3.4 + i * 0.25, 3.8 + i * 0.25)
        tx += chip(c, tag, tx, ry + 170 * u, 22 * u, fill=LIME if i == 0 else CARD, alpha=b) + 12 * u
    if d < 7:        # the detailed cut gives the pay its own scene
        caption(c, F, "Rate each other|after the job.", 0.8, d, t, color=PAPER)
        GLASS = None
    else:
        caption(c, F, "Rate each other|after the job.", 0.8, 4.6, t, color=PAPER)
        caption(c, F, "Pay goes from employer to worker.|Never through the app.", 4.7, d, t, color=PAPER, size=(56 if not F.tall else 54) * F.u)
    GLASS = None


def mixc(a, b, p):
    ch = [(((a >> s) & 255) * (1 - p) + ((b >> s) & 255) * p) for s in (24, 16, 8, 0)]
    return sum(int(round(v)) << s for v, s in zip(ch, (24, 16, 8, 0)))


def shot_safe(c, F, t, d):
    """The same card, from the worker's side: report, block, and the safety page one tap away."""
    c.clear(PAPER)
    x, y, w = card_rect(F)
    y = F.h * (0.06 if not F.tall else 0.18)
    s = w / 520
    job_card(c, x, y, w)
    a = span(t, 0.5, 0.9)
    mw = w * 0.62
    mx, my = x + w - mw, y + 70 * s
    sh = paint(INK, 0.18 * a)
    sh.setMaskFilter(sk.MaskFilter.MakeBlur(sk.kNormal_BlurStyle, 18 * s))
    c.drawRRect(sk.RRect.MakeRectXY(sk.Rect.MakeXYWH(mx, my + 10 * s, mw, 230 * s), 18 * s, 18 * s), sh)
    rrect(c, mx, my, mw, 230 * s, 18 * s, CARD, a)
    rrect(c, mx, my, mw, 230 * s, 18 * s, HAIR, a, 2)
    for i, label in enumerate(["Report this job", "Report this employer", "Block this employer"]):
        text(c, label, 26 * s, mx + 28 * s, my + (60 + i * 66) * s, INK, alpha=a)
    b = span(t, 2.2, 2.6)
    if b > 0:
        sy = y + 330 * s
        rrect(c, x, sy, w, 200 * s, 22 * s, SAGE, b)
        text(c, "Safety", 30 * s, x + 30 * s, sy + 56 * s, INK, weight=650, alpha=b)
        text(c, "Help numbers and safety tips,", 24 * s, x + 30 * s, sy + 104 * s, INK2, alpha=b)
        text(c, "always one tap away.", 24 * s, x + 30 * s, sy + 142 * s, INK2, alpha=b)
    caption(c, F, "Report or block anyone.|Help is one tap away.", 0.6, d, t)


def shot_end(c, F, t, d):
    """The card folds back into the app's own mark. Name, line, and where it starts."""
    c.clear(PAPER)
    size = (150 if not F.tall else 170) * F.u
    cy = F.h * (0.38 if not F.tall else 0.4)
    k = span(t, 0.0, 0.9)
    mark(c, F.w / 2, cy, lerp(size * 0.6, size, k), alpha=k)
    name = text(c, "Find My Work", (84 if not F.tall else 92) * F.u, F.w / 2, cy + size * 0.95, INK, weight=680, align=0.5,
                alpha=span(t, 0.7, 1.2), tracking=-0.025)
    text(c, "Work near you. Today.", (50 if not F.tall else 54) * F.u, F.w / 2, cy + size * 1.42, INK2, weight=520, align=0.5,
         alpha=span(t, 1.4, 1.9))
    lw = width("Free  ·  Coming soon to Kottayam", 34 * F.u, 560) + 56 * F.u
    a = span(t, 2.4, 2.9)
    rrect(c, F.w / 2 - lw / 2, cy + size * 1.7, lw, 70 * F.u, 35 * F.u, LIME, a)
    text(c, "Free  ·  Coming soon to Kottayam", 34 * F.u, F.w / 2, cy + size * 1.7 + 46 * F.u, INK, weight=600, align=0.5, alpha=a)
    text(c, "Example jobs and people. App not yet available.", 22 * F.u, F.w / 2, F.h - 46 * F.u, MUTED, align=0.5, alpha=span(t, 3.0, 3.4))
    _ = name


# ---------------------------------------------------------------- more of the app
def shot_checked(c, F, t, d):
    """A new employer's first post is checked by the team before workers see it."""
    c.clear(PAPER)
    clock(c, F, t, "4:10 PM")
    x, y, w = card_rect(F)
    job_card(c, x, y, w)
    s = w / 520
    st = span(t, 1.4, 1.8)
    label = "Checking" if t < 1.6 else "Live"
    fill, ink = (SAGE, INK2) if t < 1.6 else (SUCCESS_TINT, SUCCESS)
    chip(c, label, x + w - width(label, 22 * s) - 52 * s, y + 28 * s, 22 * s, fill=fill, ink=ink)
    if t > 1.6:
        tick(c, x + w - 30 * s, y + 49 * s, 0, SUCCESS, 0)
    ry = y + 330 * s
    a = span(t, 0.4, 0.8)
    rrect(c, x, ry, w, 120 * s, 20 * s, SAGE, a)
    text(c, "Every new employer is checked by our team", 24 * s, x + 30 * s, ry + 52 * s, INK, weight=600, alpha=a)
    text(c, "before their first job goes live.", 24 * s, x + 30 * s, ry + 88 * s, INK2, alpha=a)
    _ = st
    caption(c, F, "New employers are checked|before workers see them.", 0.6, d, t)


def shot_filters(c, F, t, d):
    """The worker narrows the list: day, type of work, pay and distance."""
    c.clear(PAPER)
    clock(c, F, t, "4:15 PM")
    w = F.w * (0.42 if not F.tall else 0.86)
    x = F.w / 2 - w / 2
    y = F.h * (0.05 if not F.tall else 0.16)
    u = w / 640
    rrect(c, x, y, w, 680 * u, 30 * u, CARD)
    rrect(c, x, y, w, 680 * u, 30 * u, HAIR, 1, 2)
    text(c, "Filter jobs", 40 * u, x + 36 * u, y + 76 * u, INK, weight=650)
    groups = [("Day", ["Today", "Tomorrow", "Next 7 days"], 0, 0.5), ("Type of work", ["Kitchen", "Shop help", "Events"], 0, 1.1),
              ("Pay", ["Per day", "Per hour", "At least Rs 600"], 2, 1.7), ("Distance", ["5 km", "10 km", "25 km"], 1, 2.3)]
    yy = y + 140 * u
    for title_, opts, pick, at in groups:
        text(c, title_, 24 * u, x + 36 * u, yy, MUTED, weight=600)
        xx = x + 36 * u
        for i, o in enumerate(opts):
            on = i == pick and t > at
            xx += chip(c, o, xx, yy + 18 * u, 24 * u, fill=INK if on else SAGE, ink=CARD if on else INK) + 12 * u
        yy += 106 * u
    button(c, "Show 4 jobs", x + 36 * u, y + 680 * u - 110 * u, w - 72 * u, 80 * u, fill=INK, alpha=span(t, 2.6, 3.0))
    caption(c, F, "Filter by day, work, pay|and distance.", 0.5, d, t)


def shot_contact(c, F, t, d):
    """Once a worker is confirmed, both sides can call or message. Numbers stay hidden before that."""
    c.clear(PAPER)
    clock(c, F, t, "4:45 PM")
    w = F.w * (0.4 if not F.tall else 0.84)
    x = F.w / 2 - w / 2
    y = F.h * (0.14 if not F.tall else 0.22)
    u = F.u * (1.2 if not F.tall else 1.15)
    person_row(c, x, y, w, "Anu N.", "Confirmed for tonight", ("Confirmed", SUCCESS_TINT, SUCCESS), 1, u)
    a = span(t, 0.6, 1.0)
    bw = (w - 20 * u) / 2
    button(c, "Call", x, y + 150 * u, bw, 84 * u, fill=CARD, ink=INK, alpha=a)
    rrect(c, x, y + 150 * u, bw, 84 * u, 84 * u * 0.22, HAIR, a, 2)
    button(c, "WhatsApp", x + bw + 20 * u, y + 150 * u, bw, 84 * u, fill=CARD, ink=INK, alpha=a)
    rrect(c, x + bw + 20 * u, y + 150 * u, bw, 84 * u, 84 * u * 0.22, HAIR, a, 2)
    text(c, "Numbers are shared only after confirming.", 24 * u, x, y + 290 * u, MUTED, alpha=span(t, 1.2, 1.6))
    caption(c, F, "Call or WhatsApp|once you're confirmed.", 0.5, d, t)


def shot_rescue(c, F, t, d):
    """A confirmed worker cannot come. The backup moves up by itself, and the employer is told."""
    c.clear(PAPER)
    clock(c, F, t, "5:10 PM")
    w = F.w * (0.4 if not F.tall else 0.84)
    x = F.w / 2 - w / 2
    y = F.h * (0.12 if not F.tall else 0.2)
    u = F.u * (1.2 if not F.tall else 1.15)
    swap = span(t, 1.5, 2.4)
    gap = 150 * u
    out = span(t, 0.9, 1.5)
    if out < 1:
        person_row(c, x + out * 80 * u, y, w, "Anu N.", "Cannot come tonight", ("Cancelled", SAGE, MUTED), 1 - out, u)
    person_row(c, x, lerp(y + gap, y, swap), w, "Binu R.", "Moved up from backup" if swap > 0.5 else "Backup #1",
               ("Confirmed", SUCCESS_TINT, SUCCESS) if swap > 0.5 else ("Backup", LIME_TINT, LIME_DEEP), 1, u)
    a = span(t, 2.8, 3.2)
    ny = y + gap
    rrect(c, x, ny, w, 96 * u, 18 * u, BLUE_TINT, a)
    text(c, "Binu moved up. You still have your helper.", 24 * u, x + 28 * u, ny + 58 * u, BLUE, weight=600, alpha=a)
    caption(c, F, "Someone cancels? Your backup|moves up by itself.", 0.5, d, t)


def shot_fair(c, F, t, d):
    """Cancelling is fair both ways: early is free, late pays the worker something for the lost day."""
    c.clear(PAPER)
    w = F.w * (0.42 if not F.tall else 0.86)
    x = F.w / 2 - w / 2
    y = F.h * (0.1 if not F.tall else 0.2)
    u = w / 640
    # the real tiers (app_config cancel_tiers): 24 h free, 8 h noted, 2 h 25 %, under 2 h 50 %, capped at Rs 300
    rows = [("A day or more before", "Free", SUCCESS_TINT, SUCCESS, 0.4), ("8 to 24 hours before", "Noted on record", SAGE, INK2, 0.8),
            ("2 to 8 hours before", "25% of the day's pay", 0xFFFBEBCB, 0xFF8A4B00, 1.2), ("Under 2 hours", "50% of the day's pay", 0xFFFBE4E1, 0xFFB3261E, 1.6)]
    text(c, "If an employer cancels", 38 * u, x, y + 40 * u, INK, weight=650, alpha=span(t, 0.1, 0.5))
    yy = y + 80 * u
    for label, val, fill, ink, at in rows:
        a = span(t, at, at + 0.4)
        rrect(c, x, yy, w, 110 * u, 20 * u, CARD, a)
        rrect(c, x, yy, w, 110 * u, 20 * u, HAIR, a, 2)
        text(c, label, 26 * u, x + 30 * u, yy + 66 * u, INK, alpha=a)
        vw = width(val, 24 * u, 600) + 36 * u
        rrect(c, x + w - vw - 24 * u, yy + 30 * u, vw, 50 * u, 14 * u, fill, a)
        text(c, val, 24 * u, x + w - vw / 2 - 24 * u, yy + 63 * u, ink, weight=600, align=0.5, alpha=a)
        yy += 128 * u
    text(c, "Paid to the worker, up to Rs 300. Workers who cancel late lose reliability.", 22 * u, x, yy + 30 * u, MUTED, alpha=span(t, 2.4, 2.8))
    caption(c, F, "Plans change. Late cancels|are paid for.", 0.5, d, t)


def shot_paid(c, F, t, d):
    """After the job the worker is asked once if they were paid. The app never touches the money."""
    global GLASS
    img, frost = sky(F)
    c.drawImage(img, 0, 0)
    GLASS = (img, frost, c.getTotalMatrix())
    clock(c, F, t, "11:05 PM", color=PAPER)
    w = F.w * (0.4 if not F.tall else 0.84)
    x = F.w / 2 - w / 2
    y = F.h * (0.16 if not F.tall else 0.24)
    press = span(t, 1.6, 1.75) * (1 - span(t, 1.75, 2.0))
    done = t > 2.0
    sheet(c, F, x, y, w, "Did Hotel Meenachil pay you?", ["Rs 700 for tonight"],
          [("Yes, I was paid", SUCCESS if done else INK, CARD, press), ("Not yet", SAGE, INK, 0)], alpha=span(t, 0.2, 0.6))
    caption(c, F, "Pay goes hand to hand.|Never through the app.", 0.6, d, t, color=PAPER)
    GLASS = None


def shot_standing(c, F, t, d):
    """Turning up builds a record. No-shows and late cancels count; a mistake can be disputed."""
    c.clear(PAPER)
    w = F.w * (0.4 if not F.tall else 0.84)
    x = F.w / 2 - w / 2
    y = F.h * (0.12 if not F.tall else 0.22)
    u = w / 640
    rrect(c, x, y, w, 330 * u, 26 * u, CARD)
    rrect(c, x, y, w, 330 * u, 26 * u, HAIR, 1, 2)
    text(c, "Your reliability", 30 * u, x + 32 * u, y + 64 * u, MUTED, weight=600)
    a = span(t, 0.5, 0.9)
    text(c, "Good standing", 64 * u, x + 32 * u, y + 150 * u, SUCCESS, weight=700, alpha=a)
    bar = span(t, 0.6, 1.6)
    rrect(c, x + 32 * u, y + 190 * u, w - 64 * u, 18 * u, 9 * u, SAGE)
    rrect(c, x + 32 * u, y + 190 * u, (w - 64 * u) * 0.86 * bar, 18 * u, 9 * u, SUCCESS)
    text(c, "12 jobs done  ·  0 no-shows  ·  1 late cancel", 24 * u, x + 32 * u, y + 260 * u, INK2, alpha=a)
    text(c, "Marked absent by mistake? Dispute it.", 24 * u, x + 32 * u, y + 300 * u, BLUE, weight=600, alpha=span(t, 2.0, 2.4))
    caption(c, F, "Show up, and it shows.", 0.5, d, t)


def shot_modes(c, F, t, d):
    """One app for both: find work in lime, hire in blue. Switch any time from Me."""
    hire = span(t, 1.6, 2.4)
    c.clear(PAPER)
    w = F.w * (0.5 if not F.tall else 0.86)
    x = F.w / 2 - w / 2
    y = F.h * (0.3 if not F.tall else 0.36)
    u = w / 640
    h = 120 * u
    rrect(c, x, y, w, h, h / 2, SAGE)
    kx = lerp(x + 8 * u, x + w / 2, hire)
    rrect(c, kx, y + 8 * u, w / 2 - 8 * u, h - 16 * u, (h - 16 * u) / 2, mixc(LIME, BLUE, hire))
    text(c, "I want work", 34 * u, x + w / 4, y + h * 0.62, mixc(INK, INK2, hire), weight=640, align=0.5)
    text(c, "I need help", 34 * u, x + 3 * w / 4, y + h * 0.62, mixc(INK2, CARD, hire), weight=640, align=0.5)
    caption(c, F, "One app. Find work or hire,|switch any time.", 0.5, d, t)


MORE = [("Works offline", "your saved list stays"), ("Big text", "up to twice the size"), ("Job alerts", "only when it matters"),
        ("18 and over", "date of birth checked"), ("Delete anytime", "your account, your choice"), ("Always free", "to post and to apply")]


def shot_more(c, F, t, d):
    """A quick grid of the rest."""
    c.clear(PAPER)
    cols = 3 if not F.tall else 2
    rows = math.ceil(len(MORE) / cols)
    gw = F.w * (0.78 if not F.tall else 0.88)
    cw = (gw - (cols - 1) * 24 * F.u) / cols
    ch = 170 * F.u
    x0 = F.w / 2 - gw / 2
    y0 = F.h * (0.16 if not F.tall else 0.22)
    for i, (head, sub_) in enumerate(MORE):
        a = span(t, 0.2 + i * 0.28, 0.6 + i * 0.28)
        cx, cy = x0 + i % cols * (cw + 24 * F.u), y0 + i // cols * (ch + 24 * F.u) + (1 - a) * 20 * F.u
        rrect(c, cx, cy, cw, ch, 24 * F.u, LIME if i == len(MORE) - 1 else CARD, a)
        rrect(c, cx, cy, cw, ch, 24 * F.u, HAIR, a, 2)
        text(c, head, 40 * F.u, cx + 30 * F.u, cy + 74 * F.u, INK, weight=660, alpha=a)
        text(c, sub_, 26 * F.u, cx + 30 * F.u, cy + 122 * F.u, INK2, alpha=a)
    _ = rows
    caption(c, F, "And the small things that matter.", 0.4, d, t)


DRAW = {"checked": shot_checked, "filters": shot_filters, "contact": shot_contact, "rescue": shot_rescue, "fair": shot_fair,
        "paid": shot_paid, "standing": shot_standing, "modes": shot_modes, "more": shot_more, "open": shot_open, "post": shot_post, "feed": shot_feed, "private": shot_private, "apply": shot_apply,
        "coming": shot_coming, "done": shot_done, "safe": shot_safe, "end": shot_end}


def timeline(tall):
    out, at = [], 0.0
    for n, dur in CUTS[CUT]["tall" if tall else "wide"]:
        out.append((n, at, at + dur))
        at += dur
    return out, at


def design_length(name):
    return dict(CUTS[CUT]["wide"])[name]


# How each scene hands over to the next (Apple-style continuous moves). Default: depth.
#   zoom   fly into the empty place of the opening line, which becomes the card
#   none   the same card stays where it is (continuous)
#   push   the old scene lifts away, the new one rises in
#   depth  the old scene sinks back and softens, the new one comes forward and sharpens
#   lime / blue   a coloured field with a curved edge sweeps across (the brand's two mode colours)
#   iris   the new scene opens out of one point (the map pin, the paid button)
TRANS = {("open", "post"): "zoom", ("post", "checked"): "none", ("checked", "feed"): "push", ("post", "feed"): "push",
         ("feed", "filters"): "lime", ("feed", "private"): "lime", ("filters", "private"): "depth", ("private", "apply"): "iris",
         ("apply", "contact"): "push", ("contact", "rescue"): "depth", ("rescue", "coming"): "push", ("apply", "coming"): "push",
         ("coming", "fair"): "lime", ("fair", "done"): "depth", ("coming", "done"): "depth", ("done", "paid"): "none",
         ("paid", "standing"): "iris", ("standing", "safe"): "push", ("done", "safe"): "iris", ("safe", "modes"): "depth",
         ("modes", "more"): "blue", ("more", "end"): "depth", ("safe", "end"): "depth", ("apply", "rescue"): "push",
         ("rescue", "fair"): "lime", ("paid", "safe"): "iris", ("filters", "apply"): "depth"}
HALF = 0.45      # seconds on each side of a cut


def scene(F, name, local, d):
    """One scene as an image, with a slow camera drift (1.5 % over the scene)."""
    surf = sk.Surface(F.w, F.h)
    c = surf.getCanvas()
    k = 1 + 0.015 * max(0.0, min(1.0, local / d))
    c.translate(F.w / 2, F.h / 2)
    c.scale(k, k)
    c.translate(-F.w / 2, -F.h / 2)
    DRAW[name](c, F, local, d)
    return surf.makeImageSnapshot()


def focus(F, name):
    """Where an iris or a zoom is centred for this scene."""
    if name == "open":
        if F.tall:
            return F.w / 2, F.h * 0.42 + 70 * F.u
        size = 104 * F.u
        wl, wr = width("One helper", size, 620), width("short tonight.", size, 620)
        gap = F.w * 0.18
        x0 = F.w / 2 - (wl + wr + size * 0.28 + gap) / 2
        return x0 + wl + size * 0.14 + gap / 2 + size * 0.07, F.h * 0.47 - size * 0.3
    if name == "private":
        mw = F.w * (0.5 if not F.tall else 0.84)
        mh = F.h * (0.56 if not F.tall else 0.4)
        return F.w / 2 - mw / 2 + mw * 0.56, F.h * (0.08 if not F.tall else 0.16) + mh * 0.5
    if name == "paid":
        return F.w / 2, F.h * (0.42 if not F.tall else 0.42)
    return F.w / 2, F.h / 2


def put(c, img, *, alpha=1.0, scale=1.0, dx=0.0, dy=0.0, blur=0.0, pivot=None, F=None):
    if alpha <= 0.003:
        return
    px, py = pivot if pivot else (F.w / 2, F.h / 2)
    p = sk.Paint(AntiAlias=True)
    p.setAlphaf(min(1.0, alpha))
    if blur > 0.3:
        p.setImageFilter(sk.ImageFilters.Blur(blur, blur, sk.TileMode.kClamp))
    c.save()
    c.translate(px + dx, py + dy)
    c.scale(scale, scale)
    c.translate(-px, -py)
    c.drawImage(img, 0, 0, sk.SamplingOptions(sk.FilterMode.kLinear), p)
    c.restore()


def sweep_edge(F, front):
    """A curved vertical edge at x = front (the brand's soft wave)."""
    path = sk.Path()
    path.moveTo(-F.w, -10)
    path.lineTo(front, -10)
    path.cubicTo(front + F.w * 0.06, F.h * 0.33, front - F.w * 0.06, F.h * 0.66, front, F.h + 10)
    path.lineTo(-F.w, F.h + 10)
    path.close()
    return path


def transition(c, F, kind, A, B, p, a_name, b_name):
    e = ease(p)
    if kind == "none":
        put(c, A if p < 0.5 else B, F=F)
    elif kind == "zoom":
        pivot = focus(F, a_name)
        put(c, B, alpha=span(p, 0.35, 0.85), scale=lerp(0.92, 1.0, e), F=F)
        put(c, A, alpha=1 - span(p, 0.45, 0.9), scale=lerp(1.0, 7.0, e ** 2.2), pivot=pivot, F=F)
    elif kind == "push":
        put(c, A, alpha=1 - span(p, 0.1, 0.7), dy=-F.h * 0.22 * e, blur=10 * F.u * math.sin(math.pi * min(1, p * 1.2)), F=F)
        put(c, B, alpha=span(p, 0.3, 0.9), dy=F.h * 0.22 * (1 - e), blur=10 * F.u * math.sin(math.pi * max(0, p * 1.2 - 0.2)), F=F)
    elif kind == "depth":
        put(c, A, alpha=1 - span(p, 0.15, 0.75), scale=lerp(1.0, 0.93, e), blur=14 * F.u * e, F=F)
        put(c, B, alpha=span(p, 0.3, 0.95), scale=lerp(1.07, 1.0, e), blur=14 * F.u * (1 - e), F=F)
    elif kind in ("lime", "blue"):
        color = LIME if kind == "lime" else BLUE
        front = lerp(-0.15 * F.w, 1.45 * F.w, e)
        back = front - 0.55 * F.w
        put(c, A, F=F)
        c.save()
        c.clipPath(sweep_edge(F, back), doAntiAlias=True)
        put(c, B, F=F)
        c.restore()
        band = sk.Op(sweep_edge(F, front), sweep_edge(F, back), sk.PathOp.kDifference_PathOp)
        c.drawPath(band, paint(color))
    elif kind == "iris":
        cx, cy = focus(F, a_name)
        r = math.hypot(F.w, F.h) * ease(span(p, 0.1, 1.0)) ** 1.6
        put(c, A, scale=lerp(1.0, 1.06, e), pivot=(cx, cy), F=F)
        if r > 1:
            c.save()
            circle = sk.Path()
            circle.addCircle(cx, cy, r)
            c.clipPath(circle, doAntiAlias=True)
            put(c, B, F=F)
            c.restore()
            c.drawCircle(cx, cy, r, paint(LIME, 1 - span(p, 0.6, 1.0), 8 * F.u))


def draw(c, F, t, tall):
    shots, _ = timeline(tall)
    for i, (name, a, b) in enumerate(shots):
        if a <= t < b or (i == len(shots) - 1 and t >= a):
            break
    d = design_length(name)
    k = d / (b - a)
    nxt = shots[i + 1] if i + 1 < len(shots) else None
    prv = shots[i - 1] if i > 0 else None
    if nxt and t > b - HALF:
        A_name, A_a, A_b = name, a, b
        B_name, B_a, B_b = nxt
    elif prv and t < a + HALF:
        A_name, A_a, A_b = prv
        B_name, B_a, B_b = name, a, b
    else:
        c.drawImage(scene(F, name, (t - a) * k, d), 0, 0)
        return
    kind = TRANS.get((A_name, B_name), "depth")
    dA, dB = design_length(A_name), design_length(B_name)
    A = scene(F, A_name, (t - A_a) * dA / (A_b - A_a), dA)
    B = scene(F, B_name, max(0.0, t - B_a) * dB / (B_b - B_a), dB)
    p = (t - (A_b - HALF)) / (2 * HALF)
    c.clear(PAPER)
    transition(c, F, kind, A, B, max(0.0, min(1.0, p)), A_name, B_name)


# board: one still per shot at its most telling moment (local seconds)
KEY = {"checked": 3.0, "filters": 3.4, "contact": 2.5, "rescue": 3.8, "fair": 3.4, "paid": 2.6, "standing": 3.0, "modes": 3.4, "more": 3.4,
       "open": 3.0, "post": 4.8, "feed": 3.0, "private": 4.2, "apply": 4.5, "coming": 2.2, "done": 4.4, "safe": 3.0, "end": 3.6}


def image(F, tall, shot=None, local=None, t=None):
    surface = sk.Surface(F.w, F.h)
    c = surface.getCanvas()
    if shot:
        DRAW[shot](c, F, local, design_length(shot))
    else:
        draw(c, F, t, tall)
    return surface.makeImageSnapshot()


def board(path, tall):
    F = Frame(1080, 1920) if tall else Frame(1920, 1080)
    shots, _ = timeline(tall)
    cols = 3 if not tall else 6
    tw = 600 if not tall else 300
    th = int(tw * F.h / F.w)
    rows = math.ceil(len(shots) / cols)
    sheet_ = sk.Surface(cols * (tw + 12) + 12, rows * (th + 56) + 12)
    c = sheet_.getCanvas()
    c.clear(0xFF2A2F35)
    for i, (n, a, b) in enumerate(shots):
        img = image(F, tall, n, min(KEY[n], design_length(n) - 0.4))
        x, y = 12 + i % cols * (tw + 12), 12 + i // cols * (th + 56)
        c.drawImageRect(img, sk.Rect.MakeXYWH(x, y, tw, th), sk.SamplingOptions(sk.FilterMode.kLinear))
        text(c, f"{i + 1}. {n}  {a:.1f}-{b:.1f} s", 22, x + 4, y + th + 34, PAPER, weight=500)
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet_.makeImageSnapshot().save(str(path), sk.kPNG)


def movie(path, tall, height, samples=1):
    F = Frame(height * 9 // 16, height) if tall else Frame(height * 16 // 9, height)
    _, seconds = timeline(tall)
    scale = height / (1920 if tall else 1080)
    big = Frame(1080, 1920) if tall else Frame(1920, 1080)

    def picture(t, i):
        surface = sk.Surface(F.w, F.h)
        c = surface.getCanvas()
        c.scale(scale, scale)
        draw(c, big, t, tall)
        return g.rgb(surface.makeImageSnapshot())

    stage.render(picture, str(path), seconds, width=F.w, height=F.h, fps=FPS, samples=samples, shutter=0.34, threads=4)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", type=Path)
    ap.add_argument("--movie", type=Path)
    ap.add_argument("--tall", action="store_true")
    ap.add_argument("--cut", choices=sorted(CUTS), default="full")
    ap.add_argument("--height", type=int, default=540)
    a = ap.parse_args()
    global CUT
    CUT = a.cut
    if a.sheet:
        board(a.sheet, a.tall)
    if a.movie:
        movie(a.movie, a.tall, a.height)


if __name__ == "__main__":
    main()
