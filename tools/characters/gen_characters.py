#!/usr/bin/env python3
"""Генератор персонажей «Кофейни» (версия 2: светотень, аниме-глаза, пряди, складки).

Рисует бариста и шестерых клиентов в SVG:
  * вид спереди: обычный, радость, злость (у бариста — ожидание, работа, выдача);
  * иконки лиц для окна заказа и панели бариста;
  * цикл ходьбы сбоку: 8 кадров на два шага, обычный и сердитый.

Как устроен объём: каждая деталь (голова, рукав, штанина…) рисуется функцией
Canvas.part(): цветной контур, заливка с градиентом, собственная тень внизу справа
(свет падает слева сверху) и блик по краю. Шаг считается кинематикой: углы бедра,
колена и стопы берутся из таблицы WALK, фигура опускается так, чтобы опорная нога
стояла на полу.

Запуск (из папки проекта):
    py tools/characters/gen_characters.py [--preview ПАПКА]
затем растеризация в PNG — см. README, раздел «Персонажи».
"""
import math
import os
import sys

W, H = 220, 420          # холст одного кадра
GROUND = 409             # линия пола (низ подошв)
OW = 2.4                 # толщина контура
LIGHT = (-6.0, -7.0)     # сдвиг «освещённой» копии: тень ложится справа снизу
HIP_Y = 268.0            # тазобедренный сустав (вид сбоку)
THIGH, SHIN = 58.0, 56.0
UPPER, FORE = 54.0, 50.0
SHOULDER_SIDE = (114.0, 156.0)

# Цикл шага для ближней ноги: (угол бедра, сгиб колена, наклон стопы), градусы.
WALK = [
    (24, 4, -16),   # 0 касание пяткой
    (14, 18, 0),    # 1 перенос веса
    (0, 6, 0),      # 2 середина опоры
    (-14, 4, 8),    # 3 толчок
    (-22, 20, 30),  # 4 отрыв носка
    (-10, 55, 20),  # 5 начало переноса
    (10, 60, 0),    # 6 середина переноса
    (24, 22, -10),  # 7 вынос ноги вперёд
]
FRAMES = len(WALK)


# ================================================================ цвета
def shade(c, k):
    """k < 1 — темнее, k > 1 — светлее (1.3 = на 30% к белому)."""
    c = c.lstrip("#")
    r, g, b = int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)
    if k < 1:
        r, g, b = (int(v * k) for v in (r, g, b))
    else:
        r, g, b = (int(v + (255 - v) * (k - 1)) for v in (r, g, b))
    return "#%02x%02x%02x" % (r, g, b)


def warm_shadow(c, k=0.78):
    """Тень с тёплым оттенком — как у рисованных персонажей."""
    c = shade(c, k).lstrip("#")
    r, g, b = int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)
    r = min(255, int(r * 1.04 + 4))
    b = int(b * 0.92)
    return "#%02x%02x%02x" % (r, g, b)


def line_of(c):
    return shade(c, 0.42)


def mx(x):
    return W - x


# ================================================================ SVG
class Canvas:
    def __init__(self):
        self.defs = {}
        self.parts = []
        self.n = 0

    def add(self, *items):
        for it in items:
            if isinstance(it, (list, tuple)):
                self.add(*it)
            elif it:
                self.parts.append(it)

    def uid(self, prefix):
        self.n += 1
        return f"{prefix}{self.n}"

    def grad(self, c, vertical=False):
        gid = ("v" if vertical else "h") + c.lstrip("#")
        if gid not in self.defs:
            if vertical:
                self.defs[gid] = (f'<linearGradient id="{gid}" x1="0" y1="0" x2="0" y2="1">'
                                  f'<stop offset="0" stop-color="{shade(c, 1.12)}"/>'
                                  f'<stop offset="1" stop-color="{shade(c, 0.9)}"/></linearGradient>')
            else:
                self.defs[gid] = (f'<linearGradient id="{gid}" x1="0" y1="0" x2="1" y2="0.6">'
                                  f'<stop offset="0" stop-color="{shade(c, 1.1)}"/>'
                                  f'<stop offset="0.6" stop-color="{c}"/>'
                                  f'<stop offset="1" stop-color="{shade(c, 0.93)}"/></linearGradient>')
        return f"url(#{gid})"

    def iris(self, c):
        gid = "i" + c.lstrip("#")
        if gid not in self.defs:
            self.defs[gid] = (f'<linearGradient id="{gid}" x1="0" y1="0" x2="0" y2="1">'
                              f'<stop offset="0" stop-color="{shade(c, 0.45)}"/>'
                              f'<stop offset="0.55" stop-color="{c}"/>'
                              f'<stop offset="1" stop-color="{shade(c, 1.45)}"/></linearGradient>')
        return f"url(#{gid})"

    def part(self, shapes, color, shadow=0.78, light=LIGHT, rim=True, outline=None,
             transform=None, extra_clipped=None):
        """Деталь с объёмом. shapes — список path-строк (объединяются).
        Возвращает (svg, id клип-пути) — по клипу можно дорисовать складки внутри детали."""
        if isinstance(shapes, str):
            shapes = [shapes]
        if len(shapes) > 1:
            rim = False   # у составной детали блик лёг бы и на внутренние стыки
        cid = self.uid("c")
        self.defs[cid] = f'<clipPath id="{cid}">' + "".join(f'<path d="{d}"/>' for d in shapes) + "</clipPath>"
        ln = outline or line_of(color)
        out = []
        for d in shapes:
            out.append(f'<path d="{d}" fill="{ln}" stroke="{ln}" stroke-width="{2 * OW}" stroke-linejoin="round"/>')
        inner = [f'<rect x="-100" y="-100" width="{W + 200}" height="{H + 200}" fill="{warm_shadow(color, shadow)}"/>']
        lx, ly = light
        fill = self.grad(color)
        for d in shapes:
            inner.append(f'<path d="{d}" fill="{fill}" transform="translate({lx} {ly})"/>')
        if rim:
            for d in shapes:
                inner.append(f'<path d="{d}" fill="none" stroke="{shade(color, 1.45)}" stroke-width="2.6" '
                             f'opacity="0.55" transform="translate(2.2 2.6)"/>')
        if extra_clipped:
            inner += extra_clipped
        out.append(f'<g clip-path="url(#{cid})">' + "".join(inner) + "</g>")
        svg = "".join(out)
        if transform:
            svg = f'<g transform="{transform}">{svg}</g>'
        return svg

    def svg(self, viewbox=(0, 0, W, H), size=None):
        vx, vy, vw, vh = viewbox
        sw, sh = size or (vw, vh)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{sw}" height="{sh}" '
                f'viewBox="{vx} {vy} {vw} {vh}"><defs>{"".join(self.defs.values())}</defs>'
                + "".join(self.parts) + "</svg>")


def P(d, fill, stroke=None, w=2.0, extra=""):
    s = f'<path d="{d}" fill="{fill}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'
    return s + f" {extra}/>"


def E(cx, cy, rx, ry, fill, stroke=None, w=2.0, extra=""):
    s = f'<ellipse cx="{cx:.1f}" cy="{cy:.1f}" rx="{rx}" ry="{ry}" fill="{fill}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{w}"'
    return s + f" {extra}/>"


def L(pts, color, w, extra=""):
    d = "M " + " L ".join(f"{x:.1f} {y:.1f}" for x, y in pts)
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" '
            f'stroke-linecap="round" stroke-linejoin="round" {extra}/>')


def Q(d, color, w, extra=""):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'


def g(content, transform):
    return f'<g transform="{transform}">' + "".join(content if isinstance(content, list) else [content]) + "</g>"


def ell_path(cx, cy, rx, ry):
    return (f"M {cx - rx:.1f} {cy:.1f} A {rx} {ry} 0 1 0 {cx + rx:.1f} {cy:.1f} "
            f"A {rx} {ry} 0 1 0 {cx - rx:.1f} {cy:.1f} Z")


def rrect(x, y, w, h, r):
    return (f"M {x + r} {y} L {x + w - r} {y} Q {x + w} {y} {x + w} {y + r} L {x + w} {y + h - r} "
            f"Q {x + w} {y + h} {x + w - r} {y + h} L {x + r} {y + h} Q {x} {y + h} {x} {y + h - r} "
            f"L {x} {y + r} Q {x} {y} {x + r} {y} Z")


def capsule(p1, p2, w1, w2):
    """Сужающаяся «капсула» между двумя точками — сегмент руки или ноги."""
    (x1, y1), (x2, y2) = p1, p2
    dx, dy = x2 - x1, y2 - y1
    ln = math.hypot(dx, dy) or 1.0
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    r1, r2 = w1 / 2, w2 / 2
    a = (x1 + nx * r1, y1 + ny * r1)
    b = (x2 + nx * r2, y2 + ny * r2)
    c = (x2 - nx * r2, y2 - ny * r2)
    d = (x1 - nx * r1, y1 - ny * r1)
    return (f"M {a[0]:.1f} {a[1]:.1f} L {b[0]:.1f} {b[1]:.1f} A {r2:.1f} {r2:.1f} 0 0 0 {c[0]:.1f} {c[1]:.1f} "
            f"L {d[0]:.1f} {d[1]:.1f} A {r1:.1f} {r1:.1f} 0 0 0 {a[0]:.1f} {a[1]:.1f} Z")


def limb_shapes(pts, widths):
    """Рука или нога одним контуром (с круглыми концами) — без швов на суставах."""
    n = len(pts)
    normals = []
    for i in range(n):
        segs = []
        if i > 0:
            segs.append((pts[i - 1], pts[i]))
        if i < n - 1:
            segs.append((pts[i], pts[i + 1]))
        nx = ny = 0.0
        for (x1, y1), (x2, y2) in segs:
            ln = math.hypot(x2 - x1, y2 - y1) or 1.0
            nx += -(y2 - y1) / ln
            ny += (x2 - x1) / ln
        ln = math.hypot(nx, ny) or 1.0
        nx, ny = nx / ln, ny / ln
        k = 1.0
        if len(segs) == 2:   # на сгибе немного расширяем, чтобы толщина не «проваливалась»
            (a1, b1), (a2, b2) = segs
            u1 = ((b1[0] - a1[0]), (b1[1] - a1[1]))
            u2 = ((b2[0] - a2[0]), (b2[1] - a2[1]))
            l1, l2 = math.hypot(*u1) or 1, math.hypot(*u2) or 1
            cos_half = math.sqrt(max(0.05, (1 + (u1[0] * u2[0] + u1[1] * u2[1]) / (l1 * l2)) / 2))
            k = min(1.35, 1.0 / cos_half)
        normals.append((nx * k, ny * k))
    left = [(p[0] + nm[0] * w / 2, p[1] + nm[1] * w / 2) for p, nm, w in zip(pts, normals, widths)]
    right = [(p[0] - nm[0] * w / 2, p[1] - nm[1] * w / 2) for p, nm, w in zip(pts, normals, widths)]
    r0, rn = widths[0] / 2, widths[-1] / 2
    d = f"M {left[0][0]:.1f} {left[0][1]:.1f} "
    d += " ".join(f"L {x:.1f} {y:.1f}" for x, y in left[1:])
    d += f" A {rn:.1f} {rn:.1f} 0 0 0 {right[-1][0]:.1f} {right[-1][1]:.1f} "
    d += " ".join(f"L {x:.1f} {y:.1f}" for x, y in reversed(right[:-1]))
    d += f" A {r0:.1f} {r0:.1f} 0 0 0 {left[0][0]:.1f} {left[0][1]:.1f} Z"
    return [d]


def polar(origin, length, deg):
    a = math.radians(deg)
    return (origin[0] + length * math.sin(a), origin[1] + length * math.cos(a))


def angle_down(p1, p2):
    """Угол поворота (в градусах SVG) для фигуры, «смотрящей» вниз вдоль p1→p2."""
    return -math.degrees(math.atan2(p2[0] - p1[0], p2[1] - p1[1]))


# ================================================================ персонажи
CHARACTERS = {
    "alisa": dict(skin="#ffdcc6", hair="#7a4a2c", hair_style="long", iris="#7a4a2a",
                  top="#f3a0c4", top_style="hoodie", pants="#7f9fd1", legs="jeans",
                  shoes="#f6b3cb", sole="#fff6f9", shoe_style="sneaker", extras=["backpack"],
                  pack="#56404a", scale=0.93),
    "igor": dict(skin="#f6d2b6", hair="#252022", hair_style="short", iris="#4a3020",
                 top="#2d3552", top_style="suit", pants="#283050", legs="suit",
                 shoes="#2e211b", sole="#1c1411", shoe_style="formal", extras=["briefcase"],
                 tie="#1d2236", stern=True, scale=1.0),
    "nina": dict(skin="#f7d8c4", hair="#d2cfd6", hair_style="bun", iris="#6a5040",
                 top="#8d3443", top_style="cardigan", inner="#f4bccb", skirt="#6c3a44",
                 tights="#e7c8b6", pants="#6c3a44", legs="skirt", shoes="#2e2424",
                 sole="#1c1616", shoe_style="flat", extras=["glasses", "handbag"], scale=0.88),
    "max": dict(skin="#ffdcc6", hair="#c89b58", hair_style="tufts", cap="#6b48bb",
                cap_style="back", iris="#5a7aa0", top="#8053d4", top_style="hoodie",
                pants="#2a2a33", legs="plain", shoes="#f1f5f3", sole="#39a98f",
                shoe_style="sneaker", extras=["backpack", "camera", "phone"], pack="#30303a",
                scale=0.95),
    "dima": dict(skin="#f8d1b2", hair="#2c1d16", hair_style="short", cap="#d8342e",
                 cap_style="front", iris="#4a3020", top="#da3530", top_style="jacket",
                 pants="#22222a", legs="track", shoes="#d8342e", sole="#ffffff",
                 shoe_style="sneaker", extras=["box"], box="#cc2c27", scale=0.97),
    "critic": dict(skin="#f2ceb2", hair="#171416", hair_style="slick", iris="#3a2a22",
                   top="#2b2830", top_style="coat", inner="#151417", pants="#1c1a1e",
                   legs="suit", shoes="#141214", sole="#0c0a0c", shoe_style="formal",
                   extras=["pockets"], stern=True, scale=1.0),
}
BARISTA = dict(skin="#ffd9be", hair="#5b3624", hair_style="messy", iris="#6a4026",
               top="#f4ecdb", top_style="barista", apron="#4d3426", pants="#28242c",
               legs="plain", shoes="#2e2829", sole="#f1ece2", shoe_style="sneaker",
               extras=[], scale=1.0)

BLUSH = "#ff8f8f"
MOUTH = "#9e2f3a"


# ================================================================ глаза и лицо (спереди)
def eye(cv, cx, cy, s, expr, right=False):
    """Глаз в аниме-стиле. Для правого глаза рисуем левый и отражаем."""
    skin = s["skin"]
    ink = "#3a2218"
    out = []
    if expr == "blink":   # моргание: веки сомкнуты мягкой дугой
        out.append(Q(f"M {cx-11} {cy+2} Q {cx} {cy+8} {cx+11} {cy+2}", ink, 3.4))
        out.append(Q(f"M {cx-11} {cy+2} L {cx-15} {cy}", ink, 2.2))
    elif expr == "happy":
        out.append(Q(f"M {cx-11} {cy+3} Q {cx} {cy-10} {cx+11} {cy+3}", ink, 3.6))
        out.append(Q(f"M {cx-11} {cy+3} L {cx-14} {cy}", ink, 2.4))
    else:
        big = expr == "surprise"
        sx = 1.15 if big else 1.0
        sclera = (f"M {cx-11*sx} {cy+2} Q {cx-6*sx} {cy-12*sx} {cx+4} {cy-11*sx} Q {cx+11*sx} {cy-9} "
                  f"{cx+11*sx} {cy-2} Q {cx+10*sx} {cy+12*sx} {cx} {cy+12*sx} Q {cx-9*sx} {cy+12*sx} {cx-11*sx} {cy+2} Z")
        out.append(P(sclera, "#ffffff"))
        ir = (6 if big else 7.6, 8.5 if big else 10.2)
        out.append(E(cx + 1, cy + 1.5, ir[0], ir[1], cv.iris(s["iris"])))
        out.append(E(cx + 1, cy + 2.5, ir[0] * 0.45, ir[1] * 0.48, shade(s["iris"], 0.28)))
        out.append(E(cx + 4, cy - 4, 3.2, 3.6, "#ffffff"))
        out.append(E(cx - 2.5, cy + 6.5, 1.6, 1.6, "#ffffff", extra='opacity="0.9"'))
        # веки
        if expr == "angry":
            out.append(P(f"M {cx-15} {cy-18} L {cx+15} {cy-18} L {cx+15} {cy-2} L {cx-15} {cy-8} Z", skin))
            out.append(L([(cx - 12, cy - 7), (cx + 12, cy - 2)], ink, 3.6))
        elif expr == "sad":
            out.append(P(f"M {cx-15} {cy-18} L {cx+15} {cy-18} L {cx+15} {cy-9} L {cx-15} {cy-3} Z", skin))
            out.append(L([(cx - 12, cy - 3), (cx + 12, cy - 9)], ink, 3.2))
        elif expr == "stern":
            out.append(P(f"M {cx-15} {cy-18} L {cx+15} {cy-18} L {cx+15} {cy-5} L {cx-15} {cy-6} Z", skin))
            out.append(L([(cx - 12, cy - 6), (cx + 12, cy - 5)], ink, 3.4))
        else:
            out.append(Q(f"M {cx-12*sx} {cy+2} Q {cx-7*sx} {cy-12*sx} {cx+4} {cy-11.5*sx} Q {cx+11*sx} {cy-10} {cx+12*sx} {cy-3}",
                         ink, 3.4))
            out.append(Q(f"M {cx-12*sx} {cy+2} L {cx-16*sx} {cy-2}", ink, 2.4))
        out.append(Q(f"M {cx-6} {cy+12.5} Q {cx} {cy+14} {cx+6} {cy+12}", shade(skin, 0.55), 1.5))
    if right:
        return [g(out, f"matrix(-1 0 0 1 {2 * cx} 0)")]
    return out


def brows(s, expr):
    col = shade(s["hair"], 0.75) if s["hair_style"] != "bun" else "#8d8892"
    if expr == "angry":
        a, b = [(83, 72), (104, 81)], [(137, 72), (116, 81)]
        w = 4.6
    elif expr == "sad":
        a, b = [(84, 76), (103, 69)], [(136, 76), (117, 69)]
        w = 3.4
    elif expr == "surprise":
        return [Q("M 82 66 Q 93 58 104 64", col, 3.4), Q("M 138 66 Q 127 58 116 64", col, 3.4)]
    elif expr == "stern":
        a, b = [(82, 73), (104, 76)], [(138, 73), (116, 76)]
        w = 4.4
    else:
        return [Q("M 83 71 Q 93 66 104 70", col, 3.2), Q("M 137 71 Q 127 66 116 70", col, 3.2)]
    return [L(a, col, w), L(b, col, w)]


def mouth(s, expr):
    ink = shade(s["skin"], 0.35)
    if expr == "happy":
        return [P("M 98 114 Q 110 117 122 114 Q 120 130 110 130 Q 100 130 98 114 Z", MOUTH, ink, 1.6),
                P("M 101 115 Q 110 117 119 115 L 118 118 Q 110 120 102 118 Z", "#ffffff"),
                E(110, 126, 6, 2.8, "#ff8e8e")]
    if expr == "angry":
        return [Q("M 101 121 Q 110 114 119 121", ink, 2.6)]
    if expr == "surprise":
        return [E(110, 120, 5.5, 7, MOUTH, ink, 1.6)]
    if expr == "sad":
        return [Q("M 102 121 Q 110 115 118 121", ink, 2.4)]
    if expr == "stern":
        return [L([(103, 118), (117, 118)], ink, 2.4)]
    if expr == "talk":    # приоткрытый рот — кадр «говорит»
        return [P("M 103 115 Q 110 113 117 115 Q 116 125 110 125 Q 104 125 103 115 Z", MOUTH, ink, 1.6),
                E(110, 122, 3.5, 1.8, "#ff8e8e")]
    return [Q("M 103 116 Q 110 121 117 116", ink, 2.4)]


def face_front(cv, s, expr):
    # blink и talk — это обычное лицо, у которого закрыты глаза или открыт рот
    base = "neutral" if expr in ("blink", "talk") else expr
    if base == "neutral" and s.get("stern"):
        base = "stern"
    expr_eye = "blink" if expr == "blink" else base
    out = []
    out += eye(cv, 93, 94, s, expr_eye)
    out += eye(cv, 127, 94, s, expr_eye, right=True)
    out += brows(s, base)
    out.append(Q("M 111 104 Q 108 110 112 111", shade(s["skin"], 0.62), 1.8))
    out += mouth(s, "talk" if expr == "talk" else base)
    blush_op = 0.55 if expr == "happy" else 0.35
    out += [E(80, 110, 9, 5, BLUSH, extra=f'opacity="{blush_op}"'),
            E(140, 110, 9, 5, BLUSH, extra=f'opacity="{blush_op}"')]
    if expr == "angry":
        out.append(L([(144, 56), (152, 64)], "#e0453a", 3) + L([(152, 56), (144, 64)], "#e0453a", 3))
    if expr == "sad":
        out.append(P("M 138 106 Q 142 114 138 118 Q 134 114 138 106 Z", "#a6dcff", "#6fb7e6", 1.2))
    return out


def glasses_front():
    rim = "#7a5a3c"
    return [E(93, 95, 15, 13, "#ffffff", extra='opacity="0.16"'), E(127, 95, 15, 13, "#ffffff", extra='opacity="0.16"'),
            E(93, 95, 15, 13, "none", rim, 2.6), E(127, 95, 15, 13, "none", rim, 2.6),
            Q("M 108 93 Q 110 90 112 93", rim, 2.6),
            Q("M 86 88 Q 92 85 98 88", "#ffffff", 2, 'opacity="0.6"')]


# ================================================================ волосы (спереди)
HEAD_FRONT = ("M 66 82 Q 66 34 110 34 Q 154 34 154 82 Q 154 114 136 126 Q 124 134 110 134 "
              "Q 96 134 84 126 Q 66 114 66 82 Z")


def hair_front(cv, s):
    h = s["hair"]
    st = s["hair_style"]
    back, front = [], []
    strand = shade(h, 0.6)
    shine = [Q("M 80 50 Q 96 40 116 40", "#ffffff", 5, 'opacity="0.28"'),
             Q("M 122 42 Q 132 44 138 50", "#ffffff", 3.5, 'opacity="0.22"')]
    if st == "long":
        back.append(cv.part("M 60 92 Q 52 26 110 22 Q 168 26 160 92 Q 166 160 172 222 "
                            "Q 152 236 136 222 L 84 222 Q 68 236 48 222 Q 54 160 60 92 Z", h))
        front.append(cv.part(["M 64 98 Q 58 30 110 26 Q 162 30 156 98 Q 150 72 138 62 Q 136 76 128 82 "
                              "Q 124 66 114 60 Q 110 76 98 82 Q 98 68 88 64 Q 78 74 72 86 Q 68 92 64 98 Z",
                              "M 66 84 Q 52 142 62 194 Q 72 184 76 154 Q 79 122 77 96 Z",
                              "M 154 84 Q 168 142 158 194 Q 148 184 144 154 Q 141 122 143 96 Z"], h,
                             extra_clipped=[Q("M 74 60 Q 70 90 68 120", strand, 1.6, 'opacity="0.6"'),
                                            Q("M 146 60 Q 150 90 152 120", strand, 1.6, 'opacity="0.6"')]))
        front += shine
    elif st == "short":
        front.append(cv.part(["M 64 94 Q 58 36 106 24 Q 152 22 158 68 Q 160 82 156 96 Q 150 74 140 66 "
                              "Q 120 68 104 56 Q 96 68 80 68 Q 70 78 64 94 Z",
                              "M 104 56 Q 90 40 70 52 Q 86 40 106 44 Z"], h,
                             extra_clipped=[Q("M 104 30 Q 118 44 140 50", strand, 1.6, 'opacity="0.6"')]))
        front.append(cv.part(["M 66 84 L 72 84 L 72 104 Q 68 100 66 92 Z", "M 154 84 L 148 84 L 148 104 Q 152 100 154 92 Z"], h, rim=False))
        front += shine
    elif st == "slick":
        front.append(cv.part(["M 64 92 Q 60 30 110 24 Q 160 26 156 92 Q 152 62 136 54 Q 112 48 94 54 "
                              "Q 72 62 64 92 Z", "M 118 52 Q 126 58 126 68 Q 120 62 114 56 Z"], h,
                             extra_clipped=[Q("M 80 46 Q 100 36 128 38", strand, 1.6, 'opacity="0.7"'),
                                            Q("M 72 60 Q 92 46 120 44", strand, 1.6, 'opacity="0.7"')]))
        front += [Q("M 84 40 Q 104 32 126 36", "#ffffff", 3.5, 'opacity="0.25"')]
    elif st == "messy":
        front.append(cv.part("M 62 98 Q 50 66 64 48 Q 64 28 86 26 Q 96 12 114 20 Q 132 10 146 26 "
                             "Q 164 32 160 60 Q 168 78 158 98 Q 152 78 142 70 L 144 84 Q 132 72 120 70 "
                             "L 118 82 Q 106 70 94 72 L 90 84 Q 80 72 72 78 Q 66 86 62 98 Z", h,
                             extra_clipped=[Q("M 90 30 Q 100 50 98 70", strand, 1.6, 'opacity="0.6"'),
                                            Q("M 126 26 Q 128 48 120 68", strand, 1.6, 'opacity="0.6"')]))
        front += shine
    elif st == "bun":
        back.append(cv.part(ell_path(110, 28, 19, 17), h))
        front.append(cv.part("M 66 94 Q 62 40 110 36 Q 158 40 154 94 Q 148 66 128 60 Q 110 68 92 60 "
                             "Q 72 66 66 94 Z", h,
                             extra_clipped=[Q("M 78 56 Q 90 46 104 48", shade(h, 0.75), 1.6),
                                            Q("M 116 48 Q 130 46 142 56", shade(h, 0.75), 1.6)]))
        front += [Q("M 92 42 Q 104 38 112 40", "#ffffff", 3, 'opacity="0.5"')]
    elif st == "tufts":
        front.append(cv.part(["M 66 94 Q 64 68 74 62 L 146 62 Q 156 68 154 94 Q 148 80 138 76 L 136 88 "
                              "Q 126 76 114 78 L 108 90 Q 98 78 88 80 L 82 90 Q 74 84 66 94 Z",
                              "M 64 82 Q 54 74 60 64 Q 66 72 70 74 Z", "M 156 82 Q 166 74 160 64 Q 154 72 150 74 Z"], h))
    cap = s.get("cap")
    if cap:
        if s.get("cap_style") == "front":
            front.append(cv.part("M 62 74 Q 62 16 110 14 Q 158 16 158 74 Q 110 64 62 74 Z", cap,
                                 extra_clipped=[Q("M 110 16 L 110 68", shade(cap, 0.75), 1.6),
                                                Q("M 84 24 Q 76 44 76 70", shade(cap, 0.75), 1.4),
                                                Q("M 136 24 Q 144 44 144 70", shade(cap, 0.75), 1.4)]))
            front.append(E(110, 16, 5, 4, shade(cap, 0.8), line_of(cap), 2))
            front.append(E(110, 44, 11, 11, "#ffffff", line_of(cap), 2))
            front.append(P("M 104 44 L 110 36 L 116 44 L 110 52 Z", cap))
            front.append(cv.part("M 52 70 Q 110 54 168 70 Q 172 80 110 79 Q 48 80 52 70 Z", shade(cap, 0.82)))
        else:  # козырьком назад: спереди козырька не видно, только застёжка
            front.append(cv.part("M 62 84 Q 62 22 110 20 Q 158 22 158 84 Q 110 74 62 84 Z", cap,
                                 extra_clipped=[Q("M 110 22 L 110 76", shade(cap, 0.75), 1.6),
                                                L([(62, 76), (158, 76)], shade(cap, 0.7), 3)]))
            front.append(E(110, 22, 5, 4, shade(cap, 0.8), line_of(cap), 2))
            front.append(P("M 96 80 Q 110 66 124 80 Q 110 76 96 80 Z", h, line_of(h), 1.6))
    return back, front


# ================================================================ руки (спереди)
SH_L, SH_R = (70.0, 156.0), (150.0, 156.0)


def M(pts):
    return [(mx(x), y) for x, y in pts]


ARMS = {
    "down_l": [SH_L, (60, 214), (64, 264)],
    "wave_r": [SH_R, (182, 126), (186, 76)],
    "hip_r": [SH_R, (186, 206), (154, 240)],
    "chest_l": [SH_L, (62, 214), (96, 206)],
    "strap_l": [SH_L, (60, 206), (84, 176)],
    "pour_l": [SH_L, (60, 208), (88, 220)],
    "cup_r": [SH_R, (162, 210), (132, 226)],
    "tray_r": [SH_R, (168, 210), (192, 196)],
    "pocket_l": [SH_L, (62, 214), (78, 250)],
}
ARMS["down_r"] = M(ARMS["down_l"])
ARMS["hip_l"] = M(ARMS["hip_r"])
ARMS["pocket_r"] = M(ARMS["pocket_l"])
# позы бариста для реплик
ARMS.update({
    "wave_r_a": [SH_R, (182, 126), (186, 76)],     # машет: два положения кисти
    "wave_r_b": [SH_R, (180, 122), (196, 84)],
    "thumb_r": [SH_R, (166, 212), (140, 184)],     # большой палец вверх у груди
    "cheer_l": [SH_L, (42, 120), (52, 66)],        # обе руки вверх
    "oops_l": [SH_L, (44, 198), (58, 134)],        # руки у лица: «ой!»
    "point_r": [SH_R, (180, 180), (194, 154)],     # указывает вверх-в сторону
    "heart_l": [SH_L, (64, 214), (100, 186)],      # руки на сердце
    "heart_r": [SH_R, (156, 214), (120, 186)],
    "sad_l": [SH_L, (72, 214), (98, 254)],         # руки опущены, сцеплены впереди
    "chin_r": [SH_R, (172, 214), (132, 152)],      # рука у подбородка: «так-так…»
})
ARMS["cheer_r"] = M(ARMS["cheer_l"])
ARMS["oops_r"] = M(ARMS["oops_l"])
ARMS["sad_r"] = M(ARMS["sad_l"])
# какой формы кисть у руки (по умолчанию — раскрытая ладонь)
HAND_KIND = {"thumb_r": "thumb", "cheer_l": "fist", "cheer_r": "fist", "point_r": "point",
             "chin_r": "fist", "sad_l": "fist", "sad_r": "fist"}

HAND = ("M -9 -2 Q -12 10 -8 18 Q -3 24 3 22 Q 10 20 10 12 Q 11 4 8 -2 Z",
        "M 7 2 Q 15 6 13 13 Q 10 16 7 12 Z")
FIST = "M -10 -2 Q -13 8 -8 14 Q -2 18 6 16 Q 12 12 11 4 Q 9 -3 0 -3 Z"


def hand(cv, wrist, elbow, skin, mirror=False, kind="mitt"):
    rot = angle_down(elbow, wrist)
    t = f"translate({wrist[0]:.1f} {wrist[1]:.1f}) rotate({rot:.1f})" + (" scale(-1 1)" if mirror else "")
    if kind == "mitt":
        return cv.part(list(HAND), skin, transform=t, light=(-2.5, -3), rim=False)
    out = []
    dx, dy = wrist[0] - elbow[0], wrist[1] - elbow[1]
    ln = math.hypot(dx, dy) or 1.0
    ux, uy = dx / ln, dy / ln
    cx, cy = wrist[0] + ux * 6, wrist[1] + uy * 6     # центр кулака
    if kind == "thumb":   # палец торчит вверх независимо от наклона руки
        out.append(cv.part(capsule((cx + 2, cy - 4), (cx + 2, cy - 22), 9, 8), skin, rim=False))
    if kind == "point":   # указательный палец продолжает предплечье
        out.append(cv.part(capsule((cx, cy), (cx + ux * 22, cy + uy * 22), 8, 7), skin, rim=False))
    out.append(cv.part(FIST, skin, transform=t, light=(-2.5, -3), rim=False))
    return "".join(out)


def arm(cv, s, pts, who, mirror=False, hide_hand=False, kind="mitt"):
    """Рука: рукав (у бариста — закатанный до локтя) и кисть."""
    st = s["top_style"]
    wide = st == "hoodie"
    w = [27, 24, 21] if wide else [23, 20, 17]
    out = []
    if st == "barista":
        out.append(cv.part(capsule(pts[0], pts[1], 23, 20), s["top"]))
        out.append(cv.part(capsule(pts[1], pts[2], 17, 14), s["skin"], light=(-4, -5)))
        cuff = polar(pts[1], 3, angle_down(pts[0], pts[1]) * -1)
        out.append(cv.part(capsule(pts[1], pts[1], 24, 24), s["top"], rim=False))
    else:
        sleeve = s["top"]
        out.append(cv.part(limb_shapes(pts, w), sleeve))
        # складки на локте
        ex, ey = pts[1]
        out.append(Q(f"M {ex-6:.1f} {ey-3:.1f} Q {ex:.1f} {ey+1:.1f} {ex+6:.1f} {ey-3:.1f}", shade(sleeve, 0.6), 1.5, 'opacity="0.7"'))
        if wide:   # манжета толстовки
            out.append(cv.part(capsule(polar(pts[2], 6, -angle_down(pts[1], pts[2])), pts[2], 21, 21),
                               shade(sleeve, 0.9), rim=False))
    if not hide_hand:
        out.append(hand(cv, pts[2], pts[1], s["skin"], mirror, kind))
    return out


# ================================================================ ноги и обувь (спереди)
def shoe_front(cv, x, y, s, mirror=False, turn=0.0):
    st = s.get("shoe_style", "sneaker")
    sc = "scale(-1 1)" if mirror else ""
    t = f"translate({x} {y}) rotate({turn}) {sc}"
    out = []
    if st == "sneaker":
        body = "M -18 2 Q -26 18 -14 26 L 16 26 Q 24 24 22 12 Q 18 -2 4 -4 Q -12 -6 -18 2 Z"
        out.append(cv.part(body, s["shoes"], transform=t))
        out.append(g([P("M -21 19 L 22 19 Q 23 27 15 28 L -14 28 Q -23 27 -21 19 Z", s["sole"], line_of(s["shoes"]), 2),
                      Q("M -6 2 L 6 6 M -8 7 L 5 11", "#ffffff", 2.2),
                      E(12, 12, 5, 3, "#ffffff", extra='opacity="0.35"')], t))
    elif st == "formal":
        body = "M -14 0 Q -20 16 -12 22 L 16 22 Q 24 20 22 10 Q 18 -2 4 -4 Q -10 -4 -14 0 Z"
        out.append(cv.part(body, s["shoes"], transform=t, shadow=0.6))
        out.append(g([P("M -15 18 L 22 18 Q 22 25 14 25 L -12 25 Q -17 24 -15 18 Z", s["sole"]),
                      E(10, 8, 6, 2.5, "#ffffff", extra='opacity="0.45"')], t))
    else:  # flat
        body = "M -13 2 Q -18 16 -10 21 L 14 21 Q 20 19 18 9 Q 14 0 2 -2 Q -9 -2 -13 2 Z"
        out.append(cv.part(body, s["shoes"], transform=t, shadow=0.65))
        out.append(g([P("M -14 17 L 18 17 Q 18 23 12 23 L -10 23 Q -15 22 -14 17 Z", s["sole"]),
                      E(8, 6, 5, 2, "#ffffff", extra='opacity="0.35"')], t))
    return out


def legs_front(cv, s):
    out = []
    kind = s["legs"]
    # левая (по экрану) нога опорная и прямая, правая расслаблена: колено и стопа чуть в сторону
    legs = [[(94, 262), (92, 322), (93, 380)], [(126, 262), (131, 321), (134, 377)]]
    if kind == "skirt":
        for pts in legs:
            out.append(cv.part(limb_shapes([pts[1], pts[2]], [20, 17]), s["tights"]))
    else:
        p = s["pants"]
        shapes = ["M 76 246 L 144 246 L 146 282 L 74 282 Z"]
        for pts in legs:
            shapes += limb_shapes(pts, [36, 31, 27])
        folds = []
        for pts in legs:
            (kx, ky), (ax, ay) = pts[1], pts[2]
            folds += [Q(f"M {kx-8} {ky-4} Q {kx} {ky+2} {kx+8} {ky-4}", shade(p, 0.6), 1.5, 'opacity="0.7"'),
                      Q(f"M {ax-9} {ay-28} Q {ax} {ay-23} {ax+8} {ay-29}", shade(p, 0.6), 1.4, 'opacity="0.6"')]
        if kind == "suit":
            folds += [L([(pts[0][0], 286), pts[1], (pts[2][0], 372)], shade(p, 1.3), 1.4, 'opacity="0.5"') for pts in legs]
        if kind == "track":
            folds.append(L([(79, 262), (77, 322), (79, 376)], "#ffffff", 3.4))
            folds.append(L([(141, 262), (146, 321), (148, 374)], "#ffffff", 3.4))
        if kind == "jeans":
            folds += [L([(pts[0][0] - 6, 270), (pts[1][0] - 6, pts[1][1]), (pts[2][0] - 6, 352)],
                        shade(p, 1.25), 1.4, 'opacity="0.55"') for pts in legs]
        out.append(cv.part(shapes, p, extra_clipped=folds))
        if kind == "jeans":
            for pts in legs:
                x, y = pts[2]
                out.append(cv.part(rrect(x - 16, y - 20, 32, 14, 5), shade(p, 1.18), rim=False))
        out.append(Q("M 110 250 L 110 280", shade(p, 0.5), 1.6, 'opacity="0.6"'))
    out += shoe_front(cv, legs[0][2][0] - 3, legs[0][2][1], s, mirror=True)
    out += shoe_front(cv, legs[1][2][0] + 3, legs[1][2][1] + 2, s, turn=8)
    return out


# ================================================================ торс (спереди)
def torso_front(cv, s):
    out = []
    top = s["top"]
    st = s["top_style"]
    fold = shade(top, 0.6)
    if st == "hoodie":
        out.append(cv.part("M 60 162 Q 62 142 88 138 L 132 138 Q 158 142 160 162 L 162 236 Q 162 258 152 264 "
                           "L 68 264 Q 58 258 58 236 Z", top,
                           extra_clipped=[Q("M 70 170 Q 76 190 74 214", fold, 1.6, 'opacity="0.6"'),
                                          Q("M 150 170 Q 144 190 146 214", fold, 1.6, 'opacity="0.6"')]))
        out.append(cv.part("M 82 214 L 138 214 L 148 250 L 72 250 Z", shade(top, 0.95),
                           extra_clipped=[Q("M 86 216 L 78 250", fold, 1.4), Q("M 134 216 L 142 250", fold, 1.4)]))
        out.append(cv.part(rrect(58, 250, 104, 16, 6), shade(top, 0.9), rim=False))
        for x0, x1 in ((101, 98), (119, 122)):
            out.append(Q(f"M {x0} 146 Q {x0 - 2} 166 {x1} 182", "#ffffff", 2.6))
            out.append(E(x1, 184, 2.4, 3.2, "#e8e8ea", "#b0b0b8", 1))
    elif st == "suit":
        out.append(cv.part("M 68 160 Q 70 142 92 138 L 128 138 Q 150 142 152 160 L 152 256 Q 152 266 146 270 "
                           "L 74 270 Q 68 266 68 256 Z", top,
                           extra_clipped=[Q("M 76 214 Q 90 220 96 214", fold, 1.5, 'opacity="0.7"')]))
        out.append(P("M 96 138 L 110 186 L 124 138 Z", "#f6f3ec", line_of("#f6f3ec"), 2))
        out.append(cv.part("M 106 142 L 114 142 L 118 198 L 110 210 L 102 198 Z", s.get("tie", "#7a1e2a"), rim=False))
        out.append(P("M 105 140 L 115 140 L 113 148 L 107 148 Z", shade(s.get("tie", "#7a1e2a"), 0.8)))
        out.append(cv.part("M 96 138 L 84 172 L 92 180 L 110 210 L 100 170 Z", shade(top, 0.92)))
        out.append(cv.part("M 124 138 L 136 172 L 128 180 L 110 210 L 120 170 Z", shade(top, 0.92)))
        out.append(L([(110, 210), (110, 268)], line_of(top), 2))
        out += [E(115, 226, 2.8, 2.8, "#14172a"), E(115, 246, 2.8, 2.8, "#14172a")]
        out.append(L([(126, 178), (142, 176)], line_of(top), 2))
        out.append(P("M 130 176 L 138 172 L 140 177 Z", "#f6f3ec"))
    elif st == "cardigan":
        out.append(cv.part("M 64 162 Q 66 142 92 138 L 128 138 Q 154 142 156 162 L 158 244 Q 158 260 150 264 "
                           "L 70 264 Q 62 260 62 244 Z", top,
                           extra_clipped=[Q("M 72 176 Q 78 200 76 230", fold, 1.5, 'opacity="0.6"')]))
        out.append(cv.part("M 96 140 L 98 254 L 122 254 L 124 140 Z", s["inner"], rim=False))
        out.append(P("M 94 140 Q 110 160 126 140 Q 110 150 94 140 Z", "#ffffff", "#d8c8cc", 1.6))
        out += [E(110, 172 + i * 22, 2.4, 2.4, "#ffffff", "#d0b0b8", 1) for i in range(4)]
        out.append(L([(96, 142), (98, 262)], line_of(top), 2.2))
        out.append(L([(124, 142), (122, 262)], line_of(top), 2.2))
        out.append(cv.part(rrect(72, 222, 20, 18, 4), shade(top, 0.9), rim=False))
        out.append(cv.part(rrect(128, 222, 20, 18, 4), shade(top, 0.9), rim=False))
        out.append(cv.part(rrect(62, 254, 96, 12, 5), shade(top, 0.88), rim=False))
    elif st == "coat":
        out.append(cv.part("M 66 160 Q 68 142 92 138 L 128 138 Q 152 142 154 160 L 160 330 L 60 330 Z", top,
                           extra_clipped=[Q("M 80 240 Q 84 280 78 328", fold, 1.6, 'opacity="0.7"'),
                                          Q("M 140 240 Q 136 280 142 328", fold, 1.6, 'opacity="0.7"')]))
        out.append(cv.part("M 96 140 L 98 330 L 122 330 L 124 140 Z", s["inner"], rim=False))
        out.append(cv.part("M 94 138 L 80 178 L 90 186 L 100 232 L 100 150 Z", shade(top, 0.9)))
        out.append(cv.part("M 126 138 L 140 178 L 130 186 L 120 232 L 120 150 Z", shade(top, 0.9)))
        out += [E(94, 252, 2.8, 2.8, "#0e0d10"), E(94, 282, 2.8, 2.8, "#0e0d10")]
        out.append(L([(70, 250), (88, 250)], line_of(top), 2))
        out.append(L([(132, 250), (150, 250)], line_of(top), 2))
    elif st == "jacket":
        out.append(cv.part("M 64 162 Q 66 142 92 138 L 128 138 Q 154 142 156 162 L 156 246 Q 156 258 148 262 "
                           "L 72 262 Q 64 258 64 246 Z", top,
                           extra_clipped=[Q("M 74 172 Q 80 196 78 220", fold, 1.6, 'opacity="0.6"'),
                                          Q("M 146 172 Q 140 196 142 220", fold, 1.6, 'opacity="0.6"')]))
        out.append(cv.part("M 86 130 L 134 130 L 136 148 Q 110 156 84 148 Z", shade(top, 0.88)))
        out.append(L([(110, 150), (110, 260)], "#ffffff", 3.4))
        out.append(L([(110, 150), (110, 260)], "#b8b8c0", 1))
        out.append(E(110, 158, 3, 4, "#d8d8de", "#8a8a92", 1))
        out.append(L([(78, 214), (90, 236)], line_of(top), 2.2))
        out.append(L([(142, 214), (130, 236)], line_of(top), 2.2))
        out.append(cv.part(rrect(64, 250, 92, 14, 5), shade(top, 0.82), rim=False))
    elif st == "barista":
        out.append(cv.part("M 66 162 Q 68 142 92 138 L 128 138 Q 152 142 154 162 L 154 256 Q 154 266 148 270 "
                           "L 72 270 Q 66 266 66 256 Z", top))
        out.append(P("M 94 136 L 110 152 L 126 136 L 120 132 L 110 142 L 100 132 Z", "#ffffff", line_of(top), 1.8))
        ap = s["apron"]
        out.append(cv.part(["M 86 150 L 134 150 L 136 182 L 84 182 Z",
                            "M 76 178 L 144 178 Q 150 240 152 300 L 68 300 Q 70 240 76 178 Z"], ap,
                           extra_clipped=[Q("M 90 220 Q 92 260 88 298", shade(ap, 0.6), 1.6, 'opacity="0.7"'),
                                          Q("M 130 220 Q 128 260 132 298", shade(ap, 0.6), 1.6, 'opacity="0.7"')]))
        out.append(L([(88, 152), (98, 134)], ap, 5) + L([(132, 152), (122, 134)], ap, 5))
        out.append(L([(76, 182), (144, 182)], shade(ap, 0.65), 2.4))
        cup = "#cfa57a"
        out.append(P("M 100 196 L 120 196 L 118 214 Q 110 220 102 214 Z", "none", cup, 2.2))
        out.append(Q("M 120 200 Q 127 202 120 209", cup, 2.2))
        out.append(Q("M 104 191 Q 102 186 105 182 M 110 191 Q 108 186 111 182 M 116 191 Q 114 186 117 182", cup, 1.8))
        out.append(cv.part(rrect(92, 236, 36, 26, 5), shade(ap, 0.88), rim=False))
        out.append(L([(110, 236), (110, 262)], shade(ap, 0.6), 1.6))
    return out


def skirt_front(cv, s):
    sk = s["skirt"]
    pleats = [Q(f"M {x0} 252 L {x1} 350", shade(sk, 0.62), 1.6) for x0, x1 in
              ((88, 80), (100, 96), (110, 110), (120, 124), (132, 140))]
    return [cv.part("M 70 246 L 150 246 L 166 346 Q 110 358 54 346 Z", sk, extra_clipped=pleats)]


# ================================================================ предметы
def front_back_items(cv, s):
    out = []
    ex = s["extras"]
    if "backpack" in ex:
        out.append(cv.part("M 52 164 Q 52 148 70 148 L 150 148 Q 168 148 168 164 L 170 252 Q 170 262 160 262 "
                           "L 60 262 Q 50 262 50 252 Z", s["pack"]))
    if "box" in ex:
        b = s["box"]
        out.append(cv.part("M 44 112 L 176 112 L 176 250 L 44 250 Z", b,
                           extra_clipped=[L([(44, 128), (176, 128)], shade(b, 0.6), 3),
                                          L([(44, 236), (176, 236)], shade(b, 0.6), 3)]))
    return out


def front_straps(cv, s):
    out = []
    ex = s["extras"]
    if "backpack" in ex or "box" in ex:
        col = "#2b2b31" if "box" in ex else shade(s["pack"], 1.15)
        out.append(cv.part(["M 76 142 L 90 142 L 88 236 L 74 236 Z", "M 144 142 L 130 142 L 132 236 L 146 236 Z"], col, rim=False))
        out += [cv.part(rrect(72, 200, 20, 10, 3), "#9a9aa2", rim=False), cv.part(rrect(128, 200, 20, 10, 3), "#9a9aa2", rim=False)]
    if "camera" in ex:
        out.append(L([(86, 140), (110, 196), (134, 140)], "#202024", 3))
        out.append(cv.part(rrect(92, 192, 36, 26, 5), "#2c2c32"))
        out.append(E(110, 205, 9, 9, "#4f5f86", "#18181c", 2.4))
        out.append(E(107, 202, 3, 3, "#ffffff", extra='opacity="0.7"'))
        out.append(cv.part(rrect(94, 188, 10, 6, 2), "#3a3a42", rim=False))
    return out


def briefcase(cv, hx, hy):
    return [Q(f"M {hx-9} {hy+10} Q {hx-9} {hy-4} {hx} {hy-4} Q {hx+9} {hy-4} {hx+9} {hy+10}", "#1d1410", 3.6),
            cv.part(rrect(hx - 28, hy + 8, 56, 42, 6), "#3d2c24",
                    extra_clipped=[L([(hx - 28, hy + 22), (hx + 28, hy + 22)], "#24180f", 2)]),
            P(f"M {hx-4} {hy+18} L {hx+4} {hy+18} L {hx+4} {hy+27} L {hx-4} {hy+27} Z", "#e0b85a", "#8a6a2a", 1.2)]


def handbag(cv, hx, hy):
    return [Q(f"M {hx-12} {hy+12} Q {hx} {hy-12} {hx+12} {hy+12}", "#1d1618", 3.2),
            cv.part(f"M {hx-22} {hy+14} Q {hx-20} {hy+8} {hx-12} {hy+8} L {hx+12} {hy+8} Q {hx+20} {hy+8} "
                    f"{hx+22} {hy+14} L {hx+25} {hy+42} Q {hx} {hy+50} {hx-25} {hy+42} Z", "#2e2428"),
            E(hx, hy + 20, 3, 3, "#e0b85a", "#8a6a2a", 1)]


def phone(cv, hx, hy):
    return [cv.part(rrect(hx - 9, hy - 30, 18, 32, 4), "#1e1e24", rim=False),
            P(f"M {hx-6} {hy-26} L {hx+6} {hy-26} L {hx+6} {hy-4} L {hx-6} {hy-4} Z", "#86d6ff")]


def cup_in_hand(cv, hx, hy):
    return [cv.part(f"M {hx-16} {hy-20} L {hx+8} {hy-20} L {hx+6} {hy+2} Q {hx-4} {hy+6} {hx-14} {hy+2} Z", "#ffffff",
                    outline="#9a8a80"),
            Q(f"M {hx+7} {hy-15} Q {hx+17} {hy-11} {hx+7} {hy-4}", "#9a8a80", 2.2),
            E(hx - 4, hy - 19, 11, 3, "#6b4226")]


# ================================================================ фигура спереди
BARISTA_POSES = {
    "idle": ("down_l", "down_r"), "work": ("pour_l", "cup_r"), "happy": ("down_l", "tray_r"),
    "wave_a": ("down_l", "wave_r_a"), "wave_b": ("down_l", "wave_r_b"), "thumbs": ("down_l", "thumb_r"),
    "cheer": ("cheer_l", "cheer_r"), "oops": ("oops_l", "oops_r"), "sad": ("sad_l", "sad_r"),
    "point": ("down_l", "point_r"), "heart": ("heart_l", "heart_r"), "smell": ("down_l", "down_r"),
    "think": ("down_l", "chin_r"),
}
# Позы бариста для реплик: имя файла → (поза рук, выражение лица, наклон головы)
BARISTA_ACTS = {
    "wave_a": ("wave_a", "talk", 4), "wave_b": ("wave_b", "talk", 6),
    "thumbs": ("thumbs", "happy", 4), "cheer": ("cheer", "happy", 0),
    "oops": ("oops", "surprise", -5), "sad": ("sad", "sad", 8),
    "point": ("point", "talk", 6), "heart": ("heart", "happy", -3),
    "smell": ("smell", "blink", -7), "think": ("think", "neutral", 9),
}


def arms_for(s, pose, who):
    ex = s["extras"]
    holds = "briefcase" in ex or "handbag" in ex
    if who == "barista":
        return BARISTA_POSES[pose]
    if "pockets" in ex:
        return {"neutral": ("pocket_l", "pocket_r"), "happy": ("pocket_l", "cup_r"),
                "angry": ("hip_l", "hip_r")}[pose]
    left = "chest_l" if "phone" in ex else ("strap_l" if "backpack" in ex else "down_l")
    if pose == "happy":
        return left, "wave_r"
    if pose == "angry":
        return (left if (holds or "phone" in ex) else "hip_l"), "hip_r"
    return left, "down_r"


def front_figure(s, expr, who="customer", pose=None, tilt_override=None):
    cv = Canvas()
    body = []
    hb, hf = hair_front(cv, s)
    face_expr = {"idle": "neutral", "work": "neutral"}.get(expr, expr)
    # голова чуть наклонена — поза живее; строгие держат голову прямо
    tilt = {"happy": 5, "angry": -3, "neutral": 3, "blink": 3, "talk": 3,
            "surprise": -2, "sad": 4}.get(face_expr, 2)
    if who == "barista" and face_expr in ("neutral", "blink", "talk"):
        tilt = 2   # кадры моргания и речи должны совпадать с обычной позой
    if expr == "work":
        tilt = 6
    if s.get("stern") and face_expr in ("neutral", "blink", "talk"):
        tilt = 0
    if tilt_override is not None:
        tilt = tilt_override
    tilt_t = f"rotate({tilt} 110 140)"
    body += front_back_items(cv, s)
    body.append(g(hb, tilt_t))
    if s["top_style"] == "hoodie":
        body.append(cv.part("M 78 150 Q 110 118 142 150 Q 110 172 78 150 Z", shade(s["top"], 0.85)))
    body += legs_front(cv, s)
    if s["legs"] == "skirt":
        body += skirt_front(cv, s)
    # шея с тенью от подбородка
    body.append(cv.part("M 98 120 L 122 120 L 124 148 L 96 148 Z", s["skin"],
                        extra_clipped=[E(110, 126, 20, 9, warm_shadow(s["skin"], 0.75))]))
    if s["top_style"] == "coat":
        body.append(cv.part(rrect(94, 126, 32, 24, 6), s["inner"], rim=False))
    body += torso_front(cv, s)
    body += front_straps(cv, s)
    arm_l, arm_r = arms_for(s, pose or expr, who)
    for name in (arm_l, arm_r):
        pts = ARMS[name]
        right = name.endswith("_r") or "_r_" in name
        hide = name.startswith("pocket")
        if name == "down_l" and who != "barista":
            hx, hy = pts[2][0], pts[2][1] + 14
            if "briefcase" in s["extras"]:
                body += briefcase(cv, hx, hy)
            if "handbag" in s["extras"]:
                body += handbag(cv, hx, hy)
        if name == "pour_l":
            hx, hy = pts[2]
            body.append(cv.part(f"M {hx-4} {hy-30} L {hx+18} {hy-30} L {hx+22} {hy+4} L {hx-8} {hy+4} Z", "#c7ccd4"))
            body.append(Q(f"M {hx+18} {hy-28} L {hx+28} {hy-36}", "#8a9098", 3))
            body.append(L([(hx + 28, hy - 34), (hx + 34, hy - 10)], "#f4f1ea", 3.4, 'opacity="0.85"'))
        body += arm(cv, s, pts, who, mirror=right, hide_hand=hide, kind=HAND_KIND.get(name, "mitt"))
        hx, hy = pts[2]
        if name == "chest_l" and "phone" in s["extras"]:
            body += phone(cv, hx + 4, hy + 4)
            body.append(hand(cv, pts[2], pts[1], s["skin"]))
        if name == "cup_r":
            body += cup_in_hand(cv, hx, hy + 6)
            body.append(hand(cv, pts[2], pts[1], s["skin"], True))
        if name == "tray_r":
            body.append(cv.part(ell_path(hx + 4, hy - 4, 30, 6), "#3d2c24"))
            body += cup_in_hand(cv, hx + 6, hy - 10)
        if name.startswith("pocket"):
            body.append(Q(f"M {hx-10:.1f} {hy:.1f} Q {hx:.1f} {hy+4:.1f} {hx+10:.1f} {hy:.1f}", line_of(s["top"]), 2.2))
    # голова
    head = [cv.part(ell_path(66, 92, 8, 11), s["skin"], rim=False),
            cv.part(ell_path(154, 92, 8, 11), s["skin"], rim=False),
            cv.part(HEAD_FRONT, s["skin"], shadow=0.86,
                    extra_clipped=[P("M 60 60 Q 110 86 160 60 L 160 74 Q 110 98 60 74 Z",
                                     warm_shadow(s["skin"], 0.85), extra='opacity="0.55"')])]
    head += face_front(cv, s, face_expr)
    if "glasses" in s["extras"]:
        head += glasses_front()
    head += hf
    body.append(g(head, tilt_t))
    k = s.get("scale", 1.0)
    cv.add(g(body, f"translate(110 {GROUND}) scale({k}) translate(-110 -{GROUND})") if k != 1.0 else body)
    return cv


# ================================================================ вид сбоку
HEAD_SIDE = ("M 72 82 Q 70 34 114 34 Q 150 34 156 70 L 158 86 Q 165 93 159 99 L 157 106 Q 159 116 150 124 "
             "Q 138 134 122 134 Q 100 132 88 120 Q 72 106 72 82 Z")


def face_side(cv, s, expr):
    out = []
    ink = "#3a2218"
    ex, ey = 141, 94
    if s.get("stern") and expr == "neutral":
        expr = "stern"
    out.append(P(f"M {ex-7} {ey-8} Q {ex+2} {ey-12} {ex+7} {ey-6} Q {ex+8} {ey+6} {ex+3} {ey+11} Q {ex-5} {ey+10} {ex-7} {ey-8} Z", "#ffffff"))
    out.append(E(ex + 2, ey + 1.5, 4.6, 9.5, cv.iris(s["iris"])))
    out.append(E(ex + 2.5, ey + 2.5, 2, 4.5, shade(s["iris"], 0.28)))
    out.append(E(ex + 4, ey - 3.5, 2, 2.6, "#ffffff"))
    if expr in ("angry", "stern"):
        k = 6 if expr == "angry" else 3
        out.append(P(f"M {ex-10} {ey-16} L {ex+10} {ey-16} L {ex+10} {ey-10+k} L {ex-10} {ey-10} Z", s["skin"]))
        out.append(L([(ex - 8, ey - 10), (ex + 9, ey - 10 + k)], ink, 3.4))
    else:
        out.append(Q(f"M {ex-8} {ey-7} Q {ex} {ey-14} {ex+8} {ey-7}", ink, 3.2))
        out.append(Q(f"M {ex-8} {ey-7} L {ex-12} {ey-10}", ink, 2.2))
    col = shade(s["hair"], 0.75) if s["hair_style"] != "bun" else "#8d8892"
    if expr == "angry":
        out.append(L([(ex - 8, ey - 22), (ex + 10, ey - 14)], col, 4.4))
        out.append(Q("M 146 122 Q 151 117 156 121", shade(s["skin"], 0.35), 2.4))
    else:
        out.append(Q(f"M {ex-8} {ey-21} Q {ex+2} {ey-25} {ex+10} {ey-20}", col, 3.2))
        if expr == "stern":
            out.append(L([(146, 119), (155, 119)], shade(s["skin"], 0.35), 2.2))
        else:
            out.append(Q("M 146 117 Q 151 121 156 117", shade(s["skin"], 0.35), 2.2))
    out.append(E(138, 110, 8, 4.5, BLUSH, extra='opacity="0.35"'))
    return out


def head_side(cv, s, expr):
    h = s["hair"]
    st = s["hair_style"]
    strand = shade(h, 0.6)
    out = []
    if st == "bun":
        out.append(cv.part(ell_path(78, 42, 18, 16), h))
    if st == "long":
        out.append(cv.part("M 92 60 Q 62 70 64 130 Q 60 180 68 222 Q 88 232 104 218 Q 96 170 100 130 Z", h))
    out.append(cv.part(HEAD_SIDE, s["skin"], shadow=0.86,
                       extra_clipped=[P("M 80 62 Q 120 82 160 66 L 160 78 Q 120 96 80 76 Z",
                                        warm_shadow(s["skin"], 0.85), extra='opacity="0.5"')]))
    out += face_side(cv, s, expr)
    if "glasses" in s["extras"]:
        out += [E(142, 95, 12, 12, "#ffffff", extra='opacity="0.16"'), E(142, 95, 12, 12, "none", "#7a5a3c", 2.6),
                L([(130, 93), (104, 88)], "#7a5a3c", 2.4)]
    if st == "long":
        out.append(cv.part(["M 160 86 Q 164 30 112 26 Q 64 26 64 88 Q 60 120 70 150 Q 90 140 98 120 "
                            "Q 100 88 124 70 Q 144 66 160 86 Z", "M 160 86 Q 150 70 140 70 Q 146 82 152 100 Z"], h,
                           extra_clipped=[Q("M 80 50 Q 76 90 82 130", strand, 1.6, 'opacity="0.6"')]))
        out += [Q("M 84 46 Q 104 36 128 38", "#ffffff", 5, 'opacity="0.28"')]
    elif st == "short":
        out.append(cv.part("M 158 72 Q 156 30 112 28 Q 70 28 70 82 Q 70 106 82 116 Q 90 108 94 104 "
                           "Q 98 90 106 86 L 110 100 Q 114 80 128 70 Q 142 72 150 66 L 164 68 Q 164 72 158 72 Z", h,
                           extra_clipped=[Q("M 90 36 Q 110 44 140 44", strand, 1.6, 'opacity="0.6"')]))
        out += [Q("M 86 42 Q 104 34 126 36", "#ffffff", 4, 'opacity="0.25"')]
    elif st == "slick":
        out.append(cv.part("M 156 70 Q 156 28 112 26 Q 70 28 70 84 Q 70 106 82 116 Q 90 108 94 104 "
                           "Q 98 88 106 84 L 110 96 Q 118 66 136 60 Q 150 62 156 70 Z", h,
                           extra_clipped=[Q("M 150 50 Q 120 36 84 50", strand, 1.6, 'opacity="0.7"'),
                                          Q("M 150 60 Q 120 48 86 64", strand, 1.6, 'opacity="0.7"')]))
    elif st == "messy":
        out.append(cv.part("M 160 84 Q 168 52 150 40 Q 142 18 116 20 Q 98 10 80 26 Q 58 34 62 64 "
                           "Q 56 92 76 114 Q 90 108 94 104 Q 98 84 118 72 L 124 82 Q 136 70 148 74 L 150 86 Z", h))
        out += [Q("M 86 40 Q 104 30 124 32", "#ffffff", 4, 'opacity="0.25"')]
    elif st == "bun":
        out.append(cv.part("M 156 88 Q 156 38 112 36 Q 70 38 70 86 Q 70 106 82 116 Q 90 108 94 104 "
                           "Q 100 72 126 66 Q 146 70 156 88 Z", h,
                           extra_clipped=[Q("M 90 50 Q 110 44 140 56", shade(h, 0.75), 1.6)]))
    elif st == "tufts":
        out.append(cv.part("M 156 86 Q 156 60 140 58 L 80 58 Q 66 66 70 92 Q 72 106 82 116 Q 90 108 94 104 "
                           "Q 100 80 122 76 L 126 88 Q 138 76 150 80 Z", h))
    if st != "long":
        out.append(cv.part(ell_path(102, 96, 9, 12), s["skin"], rim=False))
        out.append(Q("M 99 90 Q 106 96 99 103", shade(s["skin"], 0.6), 1.8))
    cap = s.get("cap")
    if cap:
        if s.get("cap_style") == "front":
            out.append(cv.part("M 70 76 Q 70 16 114 14 Q 158 16 158 76 Z", cap,
                               extra_clipped=[Q("M 114 16 Q 122 44 120 74", shade(cap, 0.75), 1.6)]))
            out.append(cv.part("M 148 68 L 194 74 Q 200 82 190 85 L 146 81 Z", shade(cap, 0.82)))
            out.append(E(128, 46, 10, 10, "#ffffff", line_of(cap), 2))
            out.append(P("M 122 46 L 128 39 L 134 46 L 128 53 Z", cap))
        else:
            out.append(cv.part("M 70 84 Q 70 22 114 20 Q 158 22 158 84 Z", cap,
                               extra_clipped=[L([(70, 78), (158, 78)], shade(cap, 0.7), 3)]))
            out.append(cv.part("M 80 76 L 36 82 Q 30 90 40 92 L 82 88 Z", shade(cap, 0.82)))
    return out


SHOE_SIDE = {
    "sneaker": ("M -14 -4 Q -20 14 -12 24 L 26 24 Q 34 22 32 12 Q 28 2 14 0 L 6 -8 Z",
                "M -17 18 L 33 18 Q 34 27 26 27 L -12 27 Q -18 26 -17 18 Z"),
    "formal": ("M -12 -4 Q -18 12 -10 20 L 28 20 Q 34 18 32 10 Q 26 2 12 0 L 6 -6 Z",
               "M -14 16 L 33 16 Q 33 23 26 23 L -10 23 Q -15 22 -14 16 Z"),
    "flat": ("M -11 -2 Q -16 12 -9 19 L 24 19 Q 30 17 28 9 Q 22 2 10 0 L 4 -4 Z",
             "M -13 15 L 29 15 Q 29 21 23 21 L -9 21 Q -14 20 -13 15 Z"),
}
SHOE_LOW = {"sneaker": [(-17, 24), (-12, 27), (26, 27), (34, 20)],
            "formal": [(-14, 20), (-10, 23), (26, 23), (33, 18)],
            "flat": [(-13, 18), (-9, 21), (23, 21), (29, 17)]}


def shoe_side(cv, s, ankle, ang, dark=1.0):
    st = s.get("shoe_style", "sneaker")
    body, sole = SHOE_SIDE[st]
    t = f"translate({ankle[0]:.1f} {ankle[1]:.1f}) rotate({ang:.1f})"
    col = shade(s["shoes"], dark) if dark < 1 else s["shoes"]
    out = [cv.part(body, col, transform=t, shadow=0.7 if st != "sneaker" else 0.78)]
    extra = [P(sole, shade(s["sole"], dark) if dark < 1 else s["sole"], line_of(col), 1.6)]
    if st == "sneaker":
        extra.append(Q("M 0 0 L 10 4 M 4 -4 L 14 1", "#ffffff" if dark >= 1 else shade("#ffffff", 0.8), 2))
    extra.append(E(16, 8, 6, 2.4, "#ffffff", extra='opacity="0.35"'))
    out.append(g(extra, t))
    return out


def shoe_bottom(s, ankle, ang):
    a = math.radians(ang)
    return max(ankle[1] + x * math.sin(a) + y * math.cos(a) for x, y in SHOE_LOW[s.get("shoe_style", "sneaker")])


def leg_side(f):
    thigh, knee, foot = WALK[f % FRAMES]
    hip = (112.0, HIP_Y)
    k = polar(hip, THIGH, thigh)
    a = polar(k, SHIN, thigh - knee)
    return hip, k, a, foot


def side_arm(cv, s, ang, dark=1.0, bend_extra=0.0, hide_hand=False):
    e = 10 + max(0.0, ang) * 0.7 + bend_extra
    sh = SHOULDER_SIDE
    elbow = polar(sh, UPPER, ang)
    wrist = polar(elbow, FORE, ang + e)
    top = shade(s["top"], dark) if dark < 1 else s["top"]
    skin = shade(s["skin"], 0.9) if dark < 1 else s["skin"]
    wide = s["top_style"] == "hoodie"
    out = []
    if s["top_style"] == "barista":
        out.append(cv.part(capsule(sh, elbow, 23, 20), top))
        out.append(cv.part(capsule(elbow, wrist, 17, 14), skin))
    else:
        out.append(cv.part(limb_shapes([sh, elbow, wrist], [27, 24, 21] if wide else [23, 20, 17]), top))
    if not hide_hand:
        out.append(hand(cv, wrist, elbow, skin))
    return out, wrist


def side_figure(s, frame, expr="neutral"):
    cv = Canvas()
    near = leg_side(frame)
    far = leg_side(frame + FRAMES // 2)
    low = max(shoe_bottom(s, near[2], near[3]), shoe_bottom(s, far[2], far[3]))
    dy = GROUND - low
    phase = frame / FRAMES * math.tau
    ex = s["extras"]
    skirt = s["legs"] == "skirt"
    pants = s["tights"] if skirt else s["pants"]
    lw = [22, 20, 17] if skirt else [34, 29, 25]
    dark = 0.76
    swing = 0.3 if "pockets" in ex else 0.85
    near_thigh = WALK[frame % FRAMES][0]
    far_thigh = WALK[(frame + FRAMES // 2) % FRAMES][0]
    body = []
    # дальняя рука
    if "pockets" not in ex:
        parts, _ = side_arm(cv, s, -near_thigh * swing, dark)
        body += parts
    # дальняя нога
    hip, kn, an, ft = far
    body.append(cv.part(limb_shapes([hip, kn, an], lw), shade(pants, dark)))
    body += shoe_side(cv, s, an, ft, dark)
    # рюкзак / короб
    if "backpack" in ex:
        body.append(cv.part("M 60 168 Q 60 152 76 152 L 96 152 L 96 254 L 66 254 Q 56 254 56 244 Z", s["pack"]))
        body.append(cv.part(rrect(50, 200, 14, 40, 5), shade(s["pack"], 1.12), rim=False))
    if "box" in ex:
        b = s["box"]
        body.append(cv.part("M 44 116 L 98 116 L 98 250 L 44 250 Z", b,
                            extra_clipped=[L([(44, 132), (98, 132)], shade(b, 0.6), 3)]))
    # ближняя нога
    hip, kn, an, ft = near
    folds = [Q(f"M {kn[0]-7:.1f} {kn[1]-4:.1f} Q {kn[0]:.1f} {kn[1]+2:.1f} {kn[0]+7:.1f} {kn[1]-4:.1f}",
               shade(pants, 0.6), 1.5, 'opacity="0.7"')]
    if s["legs"] == "track":
        folds.append(L([hip, kn, an], "#ffffff", 3.6))
    if s["legs"] == "suit":
        folds.append(L([kn, an], shade(pants, 1.3), 1.3, 'opacity="0.5"'))
    body.append(cv.part(limb_shapes([hip, kn, an], lw), pants, extra_clipped=folds))
    if s["legs"] == "jeans":
        body.append(cv.part(capsule(polar(an, -12, ft * 0 + (WALK[frame % FRAMES][0] - WALK[frame % FRAMES][1])), an, 29, 27),
                            shade(pants, 1.18), rim=False))
    body += shoe_side(cv, s, an, ft)
    # юбка / пальто покачиваются в такт шагу
    sway = math.sin(phase * 2) * 4
    if skirt:
        sk = s["skirt"]
        body.append(cv.part(f"M 92 248 L 132 248 L {150 + sway:.1f} 346 Q {112 + sway:.1f} 356 {76 + sway:.1f} 346 Z", sk,
                            extra_clipped=[Q(f"M 112 252 L {112 + sway:.1f} 350", shade(sk, 0.62), 1.6),
                                           Q(f"M 100 252 L {92 + sway:.1f} 350", shade(sk, 0.62), 1.6)]))
    # шея и торс
    body.append(cv.part("M 102 118 L 126 118 L 128 148 L 100 148 Z", s["skin"],
                        extra_clipped=[E(116, 124, 18, 9, warm_shadow(s["skin"], 0.75))]))
    st = s["top_style"]
    top = s["top"]
    fold = shade(top, 0.6)
    if st == "coat":
        body.append(cv.part(f"M 92 160 Q 94 140 112 138 Q 134 140 138 160 L {146 + sway:.1f} 330 L {84 + sway * 0.6:.1f} 330 Z", top,
                            extra_clipped=[Q(f"M 104 250 Q 104 290 {100 + sway:.1f} 328", fold, 1.6, 'opacity="0.7"')]))
        body.append(cv.part(rrect(104, 126, 26, 22, 6), s["inner"], rim=False))
        body.append(L([(130, 150), (138, 196)], line_of(top), 2.2))
    else:
        bottom = 268 if st in ("suit", "barista") else 264
        body.append(cv.part(f"M 90 162 Q 92 140 112 138 Q 134 140 138 162 L 140 236 Q 140 {bottom - 6} 134 {bottom} "
                            f"L 92 {bottom} Q 86 {bottom - 6} 86 236 Z", top,
                            extra_clipped=[Q("M 96 176 Q 100 200 98 224", fold, 1.6, 'opacity="0.6"')]))
        if st == "hoodie":
            body.append(cv.part("M 88 150 Q 96 132 114 140 Q 104 160 88 150 Z", shade(top, 0.85)))
            body.append(cv.part("M 118 214 L 140 214 L 142 250 L 116 250 Z", shade(top, 0.95), rim=False))
            body.append(Q("M 130 146 Q 132 166 128 182", "#ffffff", 2.6))
            body.append(cv.part(rrect(86, 250, 56, 15, 6), shade(top, 0.9), rim=False))
        elif st == "suit":
            body.append(P("M 124 138 L 136 146 L 128 180 Z", "#f6f3ec", line_of("#f6f3ec"), 1.8))
            body.append(cv.part("M 128 146 L 134 148 L 132 198 L 126 196 Z", s.get("tie", "#7a1e2a"), rim=False))
            body.append(L([(112, 206), (140, 206)], line_of(top), 1.8))
        elif st == "cardigan":
            body.append(cv.part("M 126 140 L 138 154 L 138 254 L 126 254 Z", s["inner"], rim=False))
            body.append(cv.part(rrect(86, 254, 54, 12, 5), shade(top, 0.88), rim=False))
        elif st == "jacket":
            body.append(L([(138, 150), (139, 262)], "#ffffff", 3.4))
            body.append(cv.part("M 100 130 L 132 130 L 134 148 L 98 150 Z", shade(top, 0.88)))
            body.append(cv.part(rrect(86, 250, 56, 14, 5), shade(top, 0.82), rim=False))
    if "backpack" in ex or "box" in ex:
        col = "#2b2b31" if "box" in ex else shade(s["pack"], 1.15)
        body.append(cv.part(capsule((106, 144), (110, 236), 12, 11), col, rim=False))
    if "camera" in ex:
        body.append(cv.part(rrect(124, 188, 24, 24, 5), "#2c2c32"))
        body.append(E(148, 200, 6, 8, "#4f5f86", "#18181c", 2))
    # голова (лёгкий кивок в такт шагу)
    nod = math.sin(phase * 2) * 1.5
    body.append(g(head_side(cv, s, expr), f"rotate({nod:.2f} 114 140)"))
    # ближняя рука
    if "phone" in ex:
        parts, wrist = side_arm(cv, s, 18, bend_extra=80, hide_hand=True)
        body += parts
        body += phone(cv, wrist[0] + 6, wrist[1] + 4)
        body.append(hand(cv, wrist, polar(SHOULDER_SIDE, UPPER, 18), s["skin"]))
    elif "pockets" in ex:
        parts, _ = side_arm(cv, s, -far_thigh * swing, hide_hand=True)
        body += parts
    else:
        ang = -far_thigh * swing
        parts, wrist = side_arm(cv, s, ang, hide_hand=True)
        hx, hy = wrist
        if "briefcase" in ex:
            body += briefcase(cv, hx, hy + 4)
        if "handbag" in ex:
            body += handbag(cv, hx, hy + 4)
        body += parts
        e = 10 + max(0.0, ang) * 0.7
        body.append(hand(cv, wrist, polar(SHOULDER_SIDE, UPPER, ang), s["skin"]))
    k = s.get("scale", 1.0)
    t = f"translate(0 {dy:.2f})"
    if k != 1.0:
        t = f"translate(110 {GROUND}) scale({k}) translate(-110 -{GROUND}) " + t
    cv.add(g(body, t))
    return cv


# ================================================================ вывод
def stride_px():
    """Сколько пикселей холста проходит опорная стопа за один шаг (полцикла), при масштабе 1."""
    return leg_side(0)[2][0] - leg_side(FRAMES // 2)[2][0]


def main():
    root = os.path.dirname(os.path.abspath(__file__))
    proj = os.path.abspath(os.path.join(root, "..", ".."))
    svg_dir = os.path.join(root, "svg")
    os.makedirs(svg_dir, exist_ok=True)
    preview = None
    if "--preview" in sys.argv:
        preview = os.path.abspath(sys.argv[sys.argv.index("--preview") + 1])
        os.makedirs(preview, exist_ok=True)
    jobs = []

    def out(cv, name, png_rel, scale, viewbox=None, size=None):
        path = os.path.join(svg_dir, name + ".svg")
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(cv.svg(viewbox or (0, 0, W, H), size))
        png = os.path.join(preview, name + ".png") if preview else os.path.join(proj, png_rel)
        jobs.append((path, png, scale))

    # Разрешение подобрано под размер на экране: клиент ростом 1.0 занимает в игре
    # ~460 px (холст 420 → ×1.5 = 630 px картинки), бариста ~300 px (×1.25).
    # Слишком крупные картинки при сильном уменьшении «рябят» тонкими контурами.
    cust_k, bar_k = 1.5, 1.25
    face_box = (48, 16, 124, 124)
    cust = "assets/art/characters/customers/"
    for cid, s in CHARACTERS.items():
        for expr in ("neutral", "happy", "angry"):
            cv = front_figure(s, expr)
            out(cv, f"{cid}_{expr}", cust + f"{cid}_{expr}.png", cust_k)
            # иконка лица — без масштаба фигуры, чтобы все лица были одного размера
            fs = dict(s, scale=1.0)
            out(front_figure(fs, expr), f"face_{cid}_{expr}", cust + f"faces/{cid}_{expr}.png", 1.0, face_box, (96, 96))
        out(front_figure(s, "blink", pose="neutral"), f"{cid}_blink", cust + f"{cid}_blink.png", cust_k)
        if not preview:
            os.makedirs(os.path.join(proj, cust, cid), exist_ok=True)
        for f in range(FRAMES):
            out(side_figure(s, f), f"{cid}_walk_{f}", cust + f"{cid}/walk_{f}.png", cust_k)
            out(side_figure(s, f, "angry"), f"{cid}_walk_angry_{f}", cust + f"{cid}/walk_angry_{f}.png", cust_k)
        out(side_figure(s, 0), f"{cid}_walk", cust + f"{cid}_walk.png", cust_k)

    bar = "assets/art/characters/barista/"
    for pose in ("idle", "work", "happy"):
        out(front_figure(BARISTA, pose, "barista"), f"barista_{pose}", bar + f"barista_{pose}.png", bar_k)
    out(front_figure(BARISTA, "blink", "barista", pose="idle"), "barista_idle_blink", bar + "barista_idle_blink.png", bar_k)
    out(front_figure(BARISTA, "talk", "barista", pose="idle"), "barista_idle_talk", bar + "barista_idle_talk.png", bar_k)
    # позы для реплик: машет, «класс!», радуется, «ой!», грустит, показывает, «люблю», вдыхает аромат, думает
    for name, (pose, face, tilt) in BARISTA_ACTS.items():
        out(front_figure(BARISTA, face, "barista", pose=pose, tilt_override=tilt),
            f"barista_act_{name}", bar + f"barista_act_{name}.png", bar_k)
    for expr, name in (("neutral", "neutral"), ("happy", "smile"), ("surprise", "surprise"), ("sad", "sad")):
        out(front_figure(BARISTA, expr, "barista", pose="idle"), f"barista_face_{name}",
            bar + f"barista_face_{name}.png", 1.0, face_box, (128, 128))

    manifest = os.path.join(svg_dir, "manifest.txt")
    with open(manifest, "w", encoding="utf-8") as fh:
        for svg, png, sc in jobs:
            fh.write(f"{svg}|{png}|{sc}\n")
    print(f"SVG: {len(jobs)}; manifest: {manifest}")
    print(f"canvas {W}x{H}, ground {GROUND}; stride per step (scale 1): {stride_px():.1f} px")
    for cid, s in CHARACTERS.items():
        print(f"  {cid}: scale {s.get('scale', 1.0)}, stride {stride_px() * s.get('scale', 1.0):.1f}")
    print("barista apron bottom: 300 / 420")


if __name__ == "__main__":
    main()
