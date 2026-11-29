"""Render the Quilt explainer from its scene timings and Qt screenshots."""

import argparse
import json
import math
import shutil
import subprocess
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

W, H = 1920, 1080
INK = "#edf4fc"
MUTED = "#a2b5c9"
DIM = "#7990a9"
BLUE = "#87b9ff"
MINT = "#79ecd2"
GOLD = "#ffcc85"
VIOLET = "#c3b2ff"
BORDER = "#2d435d"
SURFACE = "#101b2b"
WELL = "#0c1523"
SECTIONS = ("The editor", "Docking", "Layout engine", "Panel state",
            "Value edits", "Parameters", "Getting started", "Try Quilt")
ACCENTS = (MINT, BLUE, BLUE, MINT, GOLD, VIOLET, BLUE, MINT)


def clamp(value):
    return max(0, min(1, value))


def smooth(value):
    value = clamp(value)
    return value * value * (3 - 2 * value)


def ease(t, begin, duration):
    return smooth((t - begin) / duration)


def mix(a, b, amount):
    return a + (b - a) * amount


def tween(a, b, amount):
    return tuple(mix(x, y, amount) for x, y in zip(a, b))


def rgb(hex_color):
    return tuple(bytes.fromhex(hex_color.lstrip("#")))


@lru_cache
def font_path(kind):
    query = {"display": "Aptos:style=Display Bold", "body": "Aptos:style=Regular",
             "bold": "Aptos:style=Bold", "mono": "Noto Sans Mono"}
    return subprocess.check_output(["fc-match", "-f", "%{file}", query[kind]], text=True)


@lru_cache
def font(kind, size):
    return ImageFont.truetype(font_path(kind), size)


@lru_cache(maxsize=768)
def type_mask(value, kind, size):
    f = font(kind, size)
    left, top, right, bottom = f.getbbox(value, anchor="lt")
    mask = Image.new("L", (max(1, right - left), max(1, bottom - top)))
    ImageDraw.Draw(mask).text((-left, -top), value, font=f, fill=255, anchor="lt")
    return mask


@lru_cache(maxsize=12)
def background(index):
    x, y = np.linspace(0, 1, W)[None, :], np.linspace(0, 1, H)[:, None]
    glow = np.exp(-(((x - (0.74 if index % 2 == 0 else 0.55)) * 1.8) ** 2 + ((y - 0.42) * 1.9) ** 2) * 2)
    edge = np.exp(-(((x - 0.14) * 2.0) ** 2 + ((y - 1.15) * 1.8) ** 2) * 2)
    noise = np.random.default_rng(711).normal(0, 0.62, (H, W))
    color = rgb(ACCENTS[index])
    grid = np.zeros((H, W))
    grid[::48, :] = 1
    grid[:, ::48] = 1
    channels = [
        np.uint8(np.clip(base + glow * a / 15 + edge * b + grid * (1.2 + glow * 3.2) + noise, 0, 255))
        for base, a, b in zip((8, 14, 24), color, (2, 5, 9))
    ]
    return Image.fromarray(np.stack(channels, axis=2))


@lru_cache(maxsize=40)
def screenshot(path, width, height):
    with Image.open(path) as source:
        image = source.convert("RGB")
        image.thumbnail((width, height), Image.Resampling.LANCZOS)
        mask = Image.new("L", image.size)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.width - 1, image.height - 1), radius=15, fill=255)
        return image, mask


class Canvas:
    def __init__(self, image):
        self.image = image
        self.draw = ImageDraw.Draw(image)

    def text(self, x, y, value, size=32, color=INK, kind="body", align="left", alpha=1):
        if not value or alpha <= 0:
            return
        mask = type_mask(value, kind, size)
        x -= {"left": 0, "center": mask.width / 2, "right": mask.width}[align]
        if alpha < 1:
            mask = mask.point(lambda n: round(n * alpha))
        self.image.paste(rgb(color), (round(x), round(y), round(x) + mask.width, round(y) + mask.height), mask)

    def box(self, x, y, w, h, fill, outline=None, radius=15, width=1):
        if w > 1 and h > 1:
            self.draw.rounded_rectangle((x, y, x + w, y + h), radius=radius, fill=fill, outline=outline, width=width)

    def line(self, points, color=BORDER, width=2):
        self.draw.line(points, color, width=width, joint="curve")

    def dot(self, x, y, r, color, outline=None, width=1):
        self.draw.ellipse((x - r, y - r, x + r, y + r), fill=color, outline=outline, width=width)

    def pill(self, x, y, label, accent=MINT, size=24, fill="#173030"):
        w = font("mono", size).getlength(label) + 34
        self.box(x, y, w, size + 22, fill, radius=9)
        self.text(x + 17, y + 10, label, size, accent, "mono")
        return w

    def card(self, x, y, w, h, outline=BORDER, fill=SURFACE):
        self.box(x + 8, y + 13, w, h, "#080e18", radius=20)
        self.box(x, y, w, h, fill, outline, radius=20, width=2)

    def tint(self, x, y, w, h, color, opacity, radius=12):
        width, height = round(w), round(h)
        if width < 1 or height < 1:
            return
        mask = Image.new("L", (width, height))
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, width - 1, height - 1), radius, fill=round(opacity * 255))
        left, top = round(x), round(y)
        self.image.paste(rgb(color), (left, top, left + width, top + height), mask)

    def shot(self, path, x, y, w, h):
        im, mask = screenshot(str(path), w, h)
        self.card(x - 1, y - 1, im.width + 2, im.height + 2, "#49647e")
        self.image.paste(im, (round(x), round(y)), mask)
        return im.width, im.height

    def arrow(self, a, b, color=BLUE, width=3, progress=1):
        if progress <= 0:
            return
        end = tween(a, b, progress)
        self.line([a, end], color, width)
        theta = math.atan2(end[1] - a[1], end[0] - a[0])
        wing = 13
        self.draw.polygon([end, (end[0] - wing * math.cos(theta - 0.51), end[1] - wing * math.sin(theta - 0.51)),
                           (end[0] - wing * math.cos(theta + 0.51), end[1] - wing * math.sin(theta + 0.51))], fill=color)

    def reveal(self, x, y, value, t, at, size=28, color=INK, kind="body"):
        amount = ease(t, at, 0.38)
        self.text(x, y + 17 * (1 - amount), value, size, color, kind, alpha=amount)


def masthead(c, index, local, total):
    c.text(122, 62, "QUILT", 21, INK, "bold")
    c.line([(208, 62), (208, 83)], BORDER, 2)
    c.text(229, 62, SECTIONS[index], 21, MUTED, "mono")
    for j in range(len(SECTIONS)):
        x = 1511 + 36 * j
        c.box(x, 71, 27, 3, "#263b54", radius=1)
        amount = 1 if j < index else clamp(local / total) if j == index else 0
        c.box(x, 71, 27 * amount, 3, ACCENTS[index], radius=1)


def header(c, t, line, detail=None):
    c.reveal(120, 136, line, t, 0.04, 72, INK, "display")
    if detail:
        c.reveal(124, 222, detail, t, 0.14, 29, MUTED)


def logo(c, x, y, t):
    for i, (dx, dy, w, h, color) in enumerate([
        (0, 0, 41, 62, MINT), (49, 0, 56, 24, BLUE), (49, 32, 56, 30, "#588ecb"),
        (0, 70, 65, 34, "#5c9bac"), (73, 70, 32, 34, "#5475b6"),
    ]):
        p = ease(t, 0.08 + i * 0.105, 0.55)
        if p > 0:
            c.box(x + dx + (1 - p) * (22 if i % 2 else -22), y + dy + 26 * (1 - p),
                  w * p, h * p, color, radius=6)


def intro(c, t, cues, out):
    p = ease(t, 0, 0.9)
    q = ease(t, 0.24, 0.96)
    x, y = 746 + 90 * (1 - q), 152 + 28 * (1 - q)
    frame_w, frame_h = c.shot(out / "sandbox.png", x, y, 1080, 698)
    c.text(x, y + frame_h + 24, "QUILT SANDBOX  /  Qt Quick", 21, MUTED, "mono", alpha=q)
    c.line([(122, 165), (642, 165)], BORDER, 2)
    logo(c, 122, 236, t)
    c.reveal(115, 365, "Quilt", t, 0.21, 175, INK, "display")
    c.reveal(125, 552, "A Qt Quick toolkit", t, 0.36, 54, INK, "bold")
    c.reveal(125, 619, "for desktop editors", t, 0.49, 54, INK, "bold")
    c.reveal(125, 718, "Docking · Inspectors · Value editing", t, 0.65, 26, MUTED)
    # Graphic callouts follow the sections of the opening voiceover.
    for (fx, fy, fw, fh, at) in [(0.764, 0.045, 0.231, 0.690, 1.13), (0.205, 0.045, 0.549, 0.690, 4.12)]:
        age = t - at
        pulse = smooth(age / 0.42) * (1 - smooth((age - 1.20) / 0.8))
        if pulse > 0.05:
            color = tuple(round(mix(a, b, pulse)) for a, b in zip(rgb("#26394c"), rgb(MINT)))
            c.box(x + frame_w * fx, y + frame_h * fy, frame_w * fw, frame_h * fh, None, color, 10, 4)
    c.line([(123, 808), (123 + 520 * p, 808)], "#365279", 2)


def cursor(c, x, y, pressed=False, glow=BLUE):
    if pressed:
        c.dot(x + 2, y + 3, 16, None, glow, 2)
    points = [(x, y), (x + 4, y + 31), (x + 11, y + 22),
              (x + 20, y + 31), (x + 25, y + 27), (x + 17, y + 18), (x + 29, y + 15)]
    c.draw.polygon(points, fill=INK)
    c.line(points + [points[0]], "#080f1b", 2)


def move_path(c, a, b, p, lift=85):
    def point(t):
        x, y = tween(a, b, t)
        return x, y - math.sin(t * math.pi) * lift
    for i in range(1, 18):
        if i / 18 < p:
            c.dot(*point(i / 18), 2.6, "#588cc1")
    return point(p)


def chrome(c, rect, title, accent=BLUE):
    x, y, w, h = rect
    c.card(x, y, w, h, "#405c79")
    c.line([(x + 1, y + 45), (x + w - 1, y + 45)], BORDER, 2)
    c.box(x + 19, y + 15, 13, 13, accent, radius=3)
    c.text(x + 42, y + 14, title, 19, MUTED, "mono")
    for i in range(3):
        c.dot(x + w - 29 - 17 * i, y + 22, 3, "#617b97")


def solid(c, x, y, scale, t, hue=BLUE):
    r = scale
    lean = math.sin(t * 1.15) * 0.15
    top = [(x, y - .80*r), (x + (.79+lean)*r, y - .34*r), (x, y + .12*r), (x - (.79-lean)*r, y - .34*r)]
    side = [top[3], top[2], (x, y + .99*r), (top[3][0], y + .51*r)]
    far = [top[2], top[1], (top[1][0], y + .51*r), (x, y + .99*r)]
    c.draw.ellipse((x-1.3*r, y+.73*r, x+1.3*r, y+1.12*r), fill="#111f35", outline="#25405b", width=2)
    dark = "#2a548b" if hue == BLUE else "#427d6c" if hue == MINT else "#884f32"
    mid = "#548ed0" if hue == BLUE else "#57a790" if hue == MINT else "#bf8250"
    for points, color in ((side, dark), (far, mid), (top, hue)):
        c.draw.polygon(points, fill=color)
        c.line(points + points[:1], "#c0dcf6", 2)


def panel(c, x, y, w, h, tabs, t, active=None):
    if w < 68 or h < 47:
        return
    active = active or tabs[0]
    tone = MINT if active == "Notes" else BLUE
    c.box(x, y, w, h, WELL, BORDER, radius=10)
    c.line([(x + 1, y + 39), (x + w - 1, y + 39)], BORDER)
    tx = x + 15
    for name in tabs:
        tab_w = font("bold", 20).getlength(name)
        if tx + tab_w < x + w - 6:
            c.text(tx, y + 11, name, 20, INK if active == name else MUTED, "bold")
            if active == name:
                c.box(tx, y + 36, tab_w, 3, tone, radius=1)
        tx += tab_w + 23
    if h < 93:
        return
    if active == "Viewport":
        for dx in range(32, round(w), 32):
            c.line([(x + dx, y + 41), (x + dx, y + h - 8)], "#141f32", 1)
        for dy in range(67, round(h), 29):
            c.line([(x + 8, y + dy), (x + w - 8, y + dy)], "#151f34", 1)
        solid(c, x + w * .53, y + 38 + (h - 38) * .46, min(w, h - 40) * .23, t)
    elif active == "Notes":
        c.text(x + 17, y + 56, "Working draft", 19, DIM, "mono")
        if h > 124 and w > 177:
            c.text(x + 17, y + 87, "Camera move B", 23, MINT, "body")
            if int(t * 2.2) % 2 == 0:
                c.line([(x + 166, y + 87), (x + 166, y + 110)], MINT, 2)
    elif active == "Inspector":
        for i, (label, value) in enumerate((("Width", "160 px"), ("Angle", "15°"), ("Fill", "Blue"))):
            top = y + 57 + i * 49
            if top + 35 < y + h and w > 143:
                c.text(x + 17, top + 8, label, 20, MUTED)
                c.box(x + w * .49, top, w * .46, 35, "#17283d", radius=6)
                c.text(x + w * .52, top + 7, value, 20, INK, "mono")
    elif active == "Timeline":
        for k in range(3):
            yy = y + 54 + (h - 64) * k / 3
            c.line([(x + 18, yy), (x + w - 17, yy)], "#22364f", 1)
        points = [(x + 19 + (w - 40) * i / 35,
                   y + 52 + (h - 67) * (0.54 + 0.34 * math.sin(i / 4 + 1))) for i in range(36)]
        c.line(points, "#6699d7", 2)
        px = x + 24 + (w - 48) * ((t * .14) % 1)
        c.line([(px, y + 43), (px, y + h - 6)], BLUE)


def docking(c, t, cues, out):
    header(c, t, "Make the workspace yours", "Split, tab and tear off panels")
    split = cues[0][0] + 4.4
    tab = cues[1][0] + 2.3
    tear = cues[2][0] + 2.0
    join = cues[2][1] - 1.35
    k_split = ease(t, split, 0.62) * (1 - ease(t, tab, .62))
    k_tear = ease(t, tear, .82)
    k_join = ease(t, join, .54)
    mw = mix(1630, 1062, k_tear)
    main = (142, 300, mw, 560)
    chrome(c, main, "EDITOR")
    x, y, w = main[0] + 12, main[1] + 56, mw - 24
    top_h = mix(350, 492, k_join)
    left = w * .71
    share = left / 2
    panel(c, x, y, left - 7 - k_split * share, top_h, ["Viewport"], t)
    panel(c, x + left, y, w - left, top_h, ["Inspector", "Notes"] if tab + .19 < t < tear + .30 else ["Inspector"],
          t, "Notes" if tab + .19 < t < tear + .30 else "Inspector")
    if k_split > .085:
        panel(c, x + left - share * k_split, y, share * k_split - 7, top_h, ["Notes"], t)
    if k_join < .86:
        panel(c, x, y + 360 + k_join * 130, w, 131 * (1 - k_join),
              ["Timeline", "Notes"] if t < split + .1 else ["Timeline"], t)
    if k_tear > .02:
        xx = mix(1641, 1248, k_tear)
        wy = mix(423, 370, k_tear)
        ww = 526 * k_tear
        if ww > 110:
            chrome(c, (xx, wy, ww, 401), "POP-OUT", MINT)
            panel(c, xx + 12, wy + 56, ww - 24, 332, ["Notes", "Timeline"] if k_join > .45 else ["Notes"],
                  t, "Timeline" if k_join > .80 else "Notes")
    if t < split:
        a, b, at, event, name = (287, 739), (1183, 488), cues[0][0] + .50, split, "Notes"
        target = (x + share, y + 43, share - 14, top_h - 51)
    elif t < tab:
        a, b, at, event, name = (x + share + 39, 371), (1473, 523), cues[1][0] - .18, tab, "Notes"
        target = (x + left + 8, y + 44, w - left - 16, top_h - 52)
    elif t < tear:
        a, b, at, event, name = (1429, 373), (1805, 461), cues[2][0] - .32, tear, "Notes"
        target = None
    else:
        a, b, at, event, name = (209, 737), (1512, 558), join - 1.22, join, "Timeline"
        target = (1270, 474, 482, 278) if k_tear > .86 else None
    if at < t < event:
        p = ease(t, at, event - at)
        cx, cy = move_path(c, a, b, p)
        if target and p > .62:
            tx, ty, tw, th = target
            c.tint(tx, ty, tw, th, BLUE, 0.10 * smooth((p - .62) / .22))
            c.box(tx, ty, tw, th, None, "#659ee8", radius=10, width=4)
            c.box(tx + 6, ty + 6, tw - 12, th - 12, None, "#315578", radius=8, width=2)
        c.pill(cx + 22, cy - 54, name, MINT, 20)
        cursor(c, cx, cy, True)
    labels = [("EDGE DROP", "Split a stack"), ("CENTER DROP", "Join as a tab"), ("TEAR-OFF", "Create another docking area")]
    active = 0 if t < cues[1][0] - .25 else 1 if t < cues[2][0] - .3 else 2
    for i, (action, effect) in enumerate(labels):
        xx = 143 + i * 543
        accent = BLUE if i == active else DIM
        c.line([(xx, 897), (xx + 470, 897)], accent if i == active else BORDER, 2)
        c.text(xx, 916, action, 18, accent, "mono")
        c.text(xx + 157, 912, effect, 24, INK if i == active else MUTED)


def node(c, x, y, w, label, detail, accent):
    c.card(x, y, w, 95, "#3b5875")
    c.box(x + 17, y + 17, 4, 58, accent, radius=2)
    c.text(x + 36, y + 17, label, 29, INK, "bold")
    c.text(x + 37, y + 59, detail, 20, MUTED, "mono")


def code_lines(c, x, y, lines, size=27, spacing=47, highlight=()):
    for i, line in enumerate(lines):
        if i in highlight:
            c.box(x - 13, y + i * spacing - 7, 803, spacing - 2, "#182d46", radius=7)
        xx = x
        for segment, color in line:
            c.text(xx, y + i * spacing, segment, size, color, "mono")
            xx += font("mono", size).getlength(segment)


def tree(c, t, cues, out):
    header(c, t, "A tree becomes a workspace", "LayoutTree.js")
    w = mix(.68, .53, ease(t, cues[1][0] + 1.9, 1.95))
    x, y = 140, 320
    c.card(x, y, 770, 563)
    c.text(x + 26, y + 27, "LAYOUT MODEL", 23, BLUE, "mono")
    c.text(x + 26, y + 64, "Plain JavaScript", 27, MUTED)
    split_p = ease(t, cues[0][0] + 1.1, .61)
    leaf_p = ease(t, cues[0][0] + 4.3, .88)
    if split_p > 0:
        node(c, x + 254, y + 134 - 21*(1-split_p), 262, "Row", "split node", BLUE)
    if leaf_p > 0:
        c.line([(x + 385, y + 229), (x + 385, y + 272)], "#4a78ae", 3)
        c.dot(x + 385, y + 272, 5, BLUE)
        for branch_x, name, accent, value, dx in (
            (197, "Viewport", MINT, w, 31), (572, "Inspector, Notes", VIOLET, 1-w, 405)
        ):
            branch = mix(x + 385, x + branch_x, leaf_p)
            ny = y + 328 + 22*(1-leaf_p)
            c.line([(x + 385, y + 272), (branch, y + 272), (branch, ny)], "#4a78ae", 3)
            node(c, x + dx, ny, 334, name, f"tabs   size {value:.2f}", accent)
    c.reveal(x + 28, y + 493, "Sibling weights sum to 1", t, cues[1][0], 27, MUTED)
    rx = 1050
    c.card(rx, y, 770, 563)
    save = cues[3][0] - .1
    if t >= save:
        c.text(rx + 27, y + 28, "SAVED LAYOUT", 23, BLUE, "mono")
        c.text(rx + 28, y + 68, "JSON excerpt", 27, MUTED)
        lines = [
            [("{", MUTED)],
            [('  "version"', BLUE), (": 1,", GOLD)],
            [('  "main"', BLUE), (': { "row": [', MUTED)],
            [('    { "tabs": ', MUTED), ('["viewport"]', MINT), (', "size": 0.53 },', MUTED)],
            [('    { "tabs": ', MUTED), ('["inspector", "notes"]', VIOLET), (', "size": 0.47 }', MUTED)],
            [("  ] },", MUTED)],
            [('  "windows"', BLUE), (': [{ "layout": { "tabs": ', MUTED), ('["timeline"]', MINT), (" } }]", MUTED)],
            [("}", MUTED)],
        ]
        code_lines(c, rx + 29, y + 133, lines, 22, 43)
        c.text(rx + 27, y + 510, "Each pop-out saves its own layout", 25, MINT)
    else:
        active = ease(t, cues[2][0] - .1, 0.75)
        c.text(rx + 27, y + 28, "WINDOW GEOMETRY", 23, BLUE, "mono")
        c.text(rx + 27, y + 66, "Rectangles for one QML Repeater", 27, MUTED, alpha=max(.1, active))
        px, py, pw, ph = rx + 27, y + 145, 715, 319
        divider = px + pw*w
        panel(c, px, py, pw*w-4, ph, ["Viewport"], t)
        panel(c, divider+4, py, pw*(1-w)-4, ph, ["Inspector", "Notes"], t)
        c.line([(divider, py+1), (divider, py+ph-1)], BLUE, 3)
        c.box(divider - 10, py + ph/2 - 29, 20, 58, "#274969", BLUE, radius=5, width=2)
        if active > .15:
            c.box(px+4, py+4, pw*w-8, ph-8, None, MINT, radius=9, width=2)
            c.box(divider+7, py+4, pw*(1-w)-10, ph-8, None, VIOLET, radius=9, width=2)
            pulse = (t - cues[2][0]) % 1.4
            if pulse < .75:
                dot_x = mix(930, 1030, pulse/.75)
                c.dot(dot_x, 580, 5, MINT)
        if cues[1][0] + 1.7 < t < cues[1][1] - .22:
            cursor(c, divider - 3, py + ph/2 + 9, True)
        c.text(rx + 27, y + 510, "Stacks are placed by ID", 25, MUTED, alpha=max(.1, active))
    arrow_color = BLUE if t >= cues[2][0] - .1 else "#416083"
    c.arrow((930, 580), (1030, 580), arrow_color, 4)
    c.text(980, 615, "layout", 20, MUTED, "mono", "center")


def move(c, t, cues, out):
    header(c, t, "The panel stays alive", "A shared manager across windows")
    lx, rx, y = 142, 1134, 479
    for xx in (lx + 305, rx + 321):
        c.line([(960, 396), (960, 433), (xx, 433), (xx, y)], "#3e648e", 3)
        c.dot(xx, y, 5, MINT)
    node(c, 754, 305, 412, "DockManager", "Panels · windows · drag state", MINT)
    chrome(c, (lx, y, 652, 310), "MAIN DOCKAREA")
    chrome(c, (rx, y, 644, 310), "SECOND DOCKAREA", MINT)
    native = cues[1][0] - .08
    end_drag = cues[2][0] - .04
    reparent = cues[2][0] + (cues[2][1] - cues[2][0]) * .53
    remove = cues[2][0] + (cues[2][1] - cues[2][0]) * .80
    land = ease(t, reparent, .82)
    expand = ease(t, remove, .70)
    p = ease(t, native, max(.1, end_drag-native-.16))
    open_stack = ease(t, end_drag + 0.65, .6)
    panel(c, lx+12, y+56, 355 + 271*expand, 240, ["Viewport"], t)
    if expand < .97:
        left_fill = lx+373 + 258*expand
        panel(c, left_fill, y+56, 265*(1-expand), 240, ["Notes"] if t < reparent else ["Empty"], t)
    panel(c, rx+12 + 296*open_stack, y+56, 620 - 296*open_stack, 240, ["Inspector"], t)
    if open_stack > .24:
        panel(c, rx+12, y+56, 287*open_stack, 240, ["Notes"] if land >= 0.99 else ["New stack"], t)
    if native <= t < end_drag:
        cx, cy = move_path(c, (lx+457, y+73), (rx+93, y+151), p, lift=29)
        c.pill(cx + 18, cy - 52, "Notes", MINT, 21)
        cursor(c, cx, cy, True, MINT)
        c.box(rx+15, y+105, 283, 183, None, BLUE, radius=9, width=3)
    if 0 < land < .99:
        tx, ty = move_path(c, (lx+438, y+145), (rx+43, y+145), land, lift=120)
        c.pill(tx - 38, ty - 45, "Same DockPanel", MINT, 21)
    if t >= cues[3][0] - .22:
        c.box(rx+14, y+58, 283, 236, None, MINT, radius=9, width=3)
        c.pill(rx+104, y+202, "Draft retained", MINT, 20)
    if native <= t < end_drag:
        c.text(960, 841, "Native Qt drag and drop", 33, INK, "bold", "center")
        c.text(960, 891, "The target window hit-tests its local drop position", 24, MUTED, "body", "center")
    elif t >= end_drag:
        for i, (label, at) in enumerate((("Create the destination stack", end_drag+.55),
                                         ("Reparent the panel", reparent),
                                         ("Remove the empty stack", remove))):
            x = 143 + i * 555
            active_color = MINT if t >= at else DIM
            c.dot(x+6, 855, 5, active_color)
            c.text(x+22, 844, label, 28, INK if t >= at else DIM, "bold")
            c.line([(x, 902), (x+478, 902)], active_color if t >= at else BORDER, 2)
    else:
        c.text(960, 850, "Each DockArea renders a separate layout", 32, MUTED, "body", "center")


def edit(c, t, cues, out):
    header(c, t, "The app owns the value", "A drag sends proposals. The binding reads the accepted value.")
    request = cues[1][0] + 1.02
    accepted = cues[1][0] + 2.60
    began = cues[0][0] + 3.42
    finished = cues[2][0] + 2.13
    undo = cues[2][1] - 1.37
    gesture = ease(t, began, max(.1, request-began))
    settle = ease(t, request, max(.1, accepted-request))
    reverted = ease(t, undo, .70)
    proposed = round(mix(160, 250, gesture))
    width = round(mix(mix(160, min(proposed, 240), min(1, gesture * 1.2)), 160, reverted))
    if request <= t < accepted:
        width = round(mix(width, 240, settle))
    cards = [(141, "NumberField", "value: box.width"), (716, "App model", "box.width"), (1291, "Viewport", "width: box.width")]
    y = 336
    for x, name, binding in cards:
        c.card(x, y, 488, 385)
        c.text(x + 28, y + 25, name, 34, INK, "bold")
        c.text(x + 30, y + 80, binding, 23, MUTED, "mono")
    c.box(171, 484, 427, 94, "#172a43", "#473f3e", radius=11, width=2)
    c.box(174, 488, mix(125, 384, (width - 160)/80), 86, "#244573", radius=9)
    c.text(195, 506, f"{width} px", 48, INK, "mono")
    if began <= t < request:
        cursor(c, mix(305, 536, gesture), 552, True, GOLD)
    c.text(171, 618, "Field follows the binding", 24, MUTED)
    c.text(747, 481, f"{width}", 76, GOLD, "mono")
    c.text(751, 589, "App rule caps width at 240 px", 24, MUTED)
    if t >= request and t < undo:
        c.pill(744, 637, "250 requested  →  240 accepted", GOLD, 18, "#36302e")
    for i in range(1, 5):
        c.line([(1319, 487 + i*43), (1752, 487+i*43)], "#1c2b40", 1)
    for i in range(1, 10):
        c.line([(1319+i*43, 487), (1319+i*43, 690)], "#1c2b40", 1)
    solid(c, 1534, 567, mix(50, 98, (width-160)/80), t * .8, GOLD)
    c.arrow((635, 518), (709, 518), GOLD if t >= began else BORDER,
            3, ease(t, began-.26, .57) if t >= began-.26 else 1)
    c.arrow((1210, 518), (1285, 518), GOLD if t >= began else BORDER, 3)
    if t >= accepted:
        c.arrow((711, 565), (634, 565), MINT, 3, ease(t, accepted, .38))
    tx, ty = 142, 763
    c.card(tx, ty, 1637, 143)
    c.text(tx+26, ty+20, "ONE GESTURE", 19, GOLD, "mono")
    sx, sy = tx+30, ty+69
    c.line([(sx, sy), (sx+1180, sy)], BORDER, 4)
    bar_progress = clamp((t-began)/(finished-began))
    if bar_progress:
        c.line([(sx, sy), (sx+1180*bar_progress, sy)], GOLD, 4)
    for label, x, moment in [("editStarted()", sx, began), ("edited(value)", sx+448, request),
                              ("editFinished(true)", sx+963, finished)]:
        color = GOLD if t >= moment else DIM
        c.dot(x, sy, 6, color)
        c.text(x, sy+24, label, 21, INK if t >= moment else DIM, "mono")
    if t >= finished:
        c.pill(1456, 800, "Undo ×1" if t < undo else "Undo → 160 px", MINT, 24)


def params(c, t, cues, out):
    header(c, t, "An inspector can build itself", "Parameters can drive rows, expressions and multi-selection.")
    show_expr = cues[1][0] - .15
    show_selection = cues[2][0] - .15
    x, y = 141, 321
    if t < show_selection:
        c.card(x, y, 620, 545)
        c.text(x+27, y+28, "PARAMETER OBJECTS", 23, VIOLET, "mono")
        shift = ease(t, show_expr + 3.03, 1.25)
        base = round(mix(160, 200, shift))
        depend = base // 2
        node(c, x+30, y+119, 555, "cube.width", f"value   {base}", BLUE)
        c.arrow((x+310, y+222), (x+310, y+289), VIOLET if show_expr < t else BORDER, 3)
        node(c, x+30, y+299, 555, "cube.height", "=cube.width / 2", VIOLET)
        c.text(x+30, y+472, "Optional Quilt.Params", 27, MUTED)
        c.arrow((781, 571), (954, 571), VIOLET, 4, ease(t, .43, .53))
        rx = 977
        c.card(rx, y, 801, 545)
        c.text(rx+29, y+28, "GENERATED INSPECTOR", 23, VIOLET, "mono")
        c.text(rx+29, y+79, "Cube", 45, INK, "display")
        for i, (label, value, accent) in enumerate([("Width", f"{base} px", BLUE), ("Height", f"{depend} px", VIOLET)]):
            yy = y+154+i*102
            c.text(rx+31, yy+25, label, 32, INK)
            c.box(rx+359, yy, 398, 74, "#1d2942", BORDER, radius=10)
            c.text(rx+384, yy+22, value, 33, accent, "mono")
        c.pill(rx+360, y+374, "ƒ  Driven by width", VIOLET, 23, "#27253e")
        cycle = cues[1][1] - 1.60
        c.reveal(rx+31, y+470, "Circular references are flagged", t, cycle, 25, MUTED)
    else:
        settled = ease(t, cues[2][1] - 2.5, .66)
        vp = [(x, round(mix(160, 180, settled)), "Cube A"),
              (x + 507, round(mix(200, 180, settled)), "Cube B")]
        for xx, value, label in vp:
            c.card(xx, y, 462, 545)
            c.text(xx+28, y+29, label, 36, INK, "bold")
            solid(c, xx+231, y+236, value * .56, t, BLUE if label == "Cube A" else MINT)
            c.text(xx+231, y+417, f"{value} px", 48, INK, "mono", "center")
        c.arrow((1123, 572), (1202, 572), VIOLET, 3)
        c.card(1216, y, 562, 545)
        c.text(1246, y+29, "MERGED PARAMETER", 23, VIOLET, "mono")
        c.text(1246, y+108, "Width", 45, INK, "display")
        c.box(1246, y+195, 504, 89, "#252539", "#655d97", radius=10)
        c.text(1272, y+218, "180 px" if settled > .6 else "— Mixed", 37, VIOLET, "mono")
        if settled > 0:
            cursor(c, 1498 + settled*48, y+245, settled < .96, VIOLET)
        c.text(1246, y+420, "One edit updates both objects", 28, MUTED)


def start(c, t, cues, out):
    header(c, t, "Build your first Quilt window", "Qt 6.8 or newer with Qt Quick")
    stage = (0 if t < cues[1][0] - .14 else 1 if t < cues[2][0] - .14 else 2)
    x, y = 142, 315
    if stage < 2:
        c.card(x, y, 811, 533)
        if stage == 0:
            c.text(x+31, y+29, "FROM THE REPOSITORY ROOT", 23, BLUE, "mono")
            c.text(x+31, y+95, "Run the minimal example", 43, INK, "display")
            c.box(x+31, y+181, 748, 87, "#0b1525", BORDER, radius=11, width=2)
            c.text(x+51, y+211, "$ qml6 -I . examples/minimal.qml", 29, MINT, "mono")
            c.text(x+32, y+309, "Drag a divider, move a tab, or edit Size.", 27, MUTED)
            c.text(x+32, y+368, "Some Qt installs call the runtime qml.", 26, DIM)
        else:
            c.text(x+31, y+29, "IN YOUR OWN PROJECT", 23, BLUE, "mono")
            c.text(x+31, y+95, "Copy the Quilt/ folder", 43, INK, "display")
            c.text(x+32, y+158, "Add its parent directory to the QML import path.", 28, MUTED)
            c.box(x+31, y+222, 748, 207, "#0b1525", BORDER, radius=11, width=2)
            code_lines(c, x+51, y+252, [
                [("import ", BLUE), ("QtQuick", INK)],
                [("import ", BLUE), ("Quilt", MINT)],
                [("import ", BLUE), ("Quilt.Controls", MINT)]
            ], size=29, spacing=47)
        sx = 1007
        sw, sh = c.shot(out / "minimal.png", sx, y+4, 769, 513)
        c.text(sx, y+sh+27, "examples/minimal.qml", 23, MUTED, "mono")
    else:
        c.card(x, y, 955, 599)
        c.text(x+28, y+20, "Main.qml", 24, BLUE, "mono")
        c.line([(x+2, y+56), (x+953, y+56)], BORDER)
        lines = [
            [("import ", BLUE), ("QtQuick", INK)],
            [("import ", BLUE), ("Quilt", MINT)],
            [("import ", BLUE), ("Quilt.Controls", MINT)],
            [("ApplicationWindow ", BLUE), ("{", INK)],
            [("  width: 640; height: 480; visible: true", INK)],
            [("  QtObject ", BLUE), ("{ id: box; property real size: 160 }", INK)],
            [("  DockArea ", BLUE), ("{ anchors.fill: parent", INK)],
            [("    DockPanel ", BLUE), ("{ panelId: \"inspector\"; title: \"Inspector\"", INK)],
            [("      NumberField ", BLUE), ("{", INK)],
            [("        value: ", BLUE), ("box.size", GOLD)],
            [("        onEdited: ", BLUE), ("v => box.size = v", GOLD)],
            [("      }", INK)],
            [("    }", INK)],
            [("  }", INK)],
            [("}", INK)],
        ]
        beat = t-cues[2][0]
        highlight = (7,) if beat < 4.0 else (6,) if beat < 6.0 else (9,10)
        code_lines(c, x+27, y+76, lines, 24, 33, highlight)
        xx = 1152
        c.card(xx, y, 626, 599)
        for i, (item, description) in enumerate([
            ("DockPanel", "Wrap a view and give it a stable panelId."),
            ("DockArea", "Add your panels to a docking surface."),
            ("NumberField", "Bind to your model and handle onEdited."),
        ]):
            yy = y + 37 + i*174
            current = i == 0 if beat < 4 else i == 1 if beat < 6 else i == 2
            c.text(xx+30, yy, item, 39, BLUE if current else INK, "display")
            c.text(xx+32, yy+61, description, 26, MUTED)
            c.line([(xx+30, yy+123), (xx+591, yy+123)], BLUE if current else BORDER, 2)


def outro(c, t, cues, out):
    logo(c, 128, 217, t)
    c.reveal(116, 353, "Try the sandbox", t, .12, 98, INK, "display")
    c.reveal(125, 490, "Dock panels, link values and undo edits.", t, .32, 34, MUTED)
    reveal = ease(t, .33, .57)
    if reveal:
        c.card(125, 576+20*(1-reveal), 759, 87, "#376761", "#102626")
        c.text(150, 603+20*(1-reveal), "$ qml6 -I . examples/sandbox.qml", 30, MINT, "mono", alpha=reveal)
    c.reveal(127, 719, "Getting started  /  docs/getting-started.md", t, .62, 22, MUTED, "mono")
    drift = 24 * (1-ease(t, .05, 1.15))
    sx, sy = 982+drift, 250+drift
    sw, sh = c.shot(out / "sandbox.png", sx, sy, 818, 547)
    c.text(sx, sy+sh+26, "QUILT  /  SANDBOX", 21, MUTED, "mono")


PAINTERS = (intro, docking, tree, move, edit, params, start, outro)


def draw_frame(scene, index, t, out):
    c = Canvas(background(index).copy())
    duration = scene["end"] - scene["start"]
    masthead(c, index, t, duration)
    PAINTERS[index](c, t, scene["cues"], out)
    # Wipe at scene boundaries with the same tiled pattern as the opening mark.
    age = t if index > 0 else 2
    remaining = duration-t if index < len(PAINTERS)-1 else 2
    if min(age, remaining) < .28:
        for j in range(4):
            fraction = max(1-smooth((age-j*.019)/.21), 1-smooth((remaining-(3-j)*.019)/.21))
            ww = round((W+1)*fraction)
            if ww:
                start = 0 if j % 2 else W-ww
                c.box(start, j*270, ww+1, 271, ("#142e43", "#1b3d57", "#21465f", "#17344a")[j], radius=0)
    return c.image


def ffmetadata(timeline):
    parts = [";FFMETADATA1", "title=Quilt Explained", "comment=An animated guide to the Quilt Qt Quick toolkit"]
    for item in timeline:
        parts.extend(("[CHAPTER]", "TIMEBASE=1/1000", f"START={round(item['start']*1000)}",
                      f"END={round(item['end']*1000)}", f"title={item['title']}"))
    return "\n".join(parts) + "\n"


def render(out, timeline, fps):
    metadata = out / "chapters.ffmeta"
    metadata.write_text(ffmetadata(timeline))
    tmp = out / "quilt-explained.rendering.mp4"
    ffmpeg = [
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(fps), "-i", "pipe:0",
        "-i", str(out / "mix.wav"), "-i", str(out / "quilt-explained.en.srt"), "-f", "ffmetadata", "-i", str(metadata),
        "-map", "0:v", "-map", "1:a", "-map", "2:s", "-map_metadata", "3", "-map_chapters", "3",
        "-c:v", "libx264", "-crf", "17", "-preset", "fast", "-threads", "5", "-pix_fmt", "yuv420p",
        "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
        "-vf", "scale=out_color_matrix=bt709,format=yuv420p",
        "-c:a", "aac", "-ar", "48000", "-b:a", "192k", "-c:s", "mov_text",
        "-metadata:s:a:0", "language=eng", "-metadata:s:s:0", "language=eng", "-metadata:s:s:0", "handler_name=English captions",
        "-disposition:s:0", "default", "-movflags", "+faststart", str(tmp),
    ]
    with subprocess.Popen(ffmpeg, stdin=subprocess.PIPE) as process:
        count = math.ceil(timeline[-1]["end"] * fps)
        index = 0
        print(f"Rendering {count} frames at {fps} fps", flush=True)
        for frame in range(count):
            at = frame / fps
            if index+1 < len(timeline) and at >= timeline[index]["end"]:
                index += 1
                print(f"{at:6.2f}s  {timeline[index]['title']}", flush=True)
            scene = timeline[index]
            process.stdin.write(draw_frame(scene, index, at-scene["start"], out).tobytes())
        process.stdin.close()
        if process.wait() != 0:
            raise RuntimeError("FFmpeg failed to create the video")
    tmp.replace(out / "quilt-explained.mp4")


def previews(out, timeline):
    frames = [(0, 3.1), (1, 5.0), (1, 14.0), (2, 13.0), (2, 25.0), (3, 21.0), (4, 16.0),
              (5, 11.0), (5, 18.5), (6, 3.4), (6, 19.1), (7, 4.0)]
    sheet = Image.new("RGB", (1440, 1080))
    for i, (scene, seconds) in enumerate(frames):
        frame = draw_frame(timeline[scene], scene, seconds, out)
        sheet.paste(frame.resize((480, 270), Image.Resampling.LANCZOS), ((i%3)*480, (i//3)*270))
    sheet.save(out / "review.jpg", quality=92)
    draw_frame(timeline[0], 0, 3.95, out).save(out / "quilt-explained-cover.png")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--out", type=Path, default=Path("build/quilt-video"))
    cli.add_argument("--fps", type=int, default=30)
    cli.add_argument("--previews", action="store_true")
    args = cli.parse_args()
    out = args.out
    if not (out / "sandbox.png").exists():
        shutil.copy(Path(__file__).resolve().parents[2] / "docs/img/sandbox.png", out / "sandbox.png")
    timeline = json.loads((out / "timeline.json").read_text())
    if args.previews:
        previews(out, timeline)
    else:
        render(out, timeline, args.fps)


if __name__ == "__main__":
    main()
