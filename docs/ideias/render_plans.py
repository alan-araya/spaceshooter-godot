"""Renderiza as plantas de docs/ideias/NOVAS_FASES.md como imagens legíveis.
Uso: python -I render_plans.py <raiz do projeto>
Lê os mapas do .md (fonte da verdade) e os sprites de assets/sprites (só leitura)."""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(sys.argv[1])
SPR = ROOT / "assets" / "sprites"
OUT = ROOT / "docs" / "ideias" / "img"
OUT.mkdir(parents=True, exist_ok=True)

T = 32                    # tile do jogo
S = 1.5                   # escala da imagem
TS = int(T * S)           # tile na imagem (48)
COLS, ROWS = 40, 20
MW, MH = COLS * TS, ROWS * TS
PAD_L, PAD_T = 44, 120    # coordenadas à esquerda; título + régua no topo
PANEL = 560               # painel lateral de rótulos
LEG_H = 300               # legenda de símbolos embaixo
W = PAD_L + MW + 24 + PANEL
H = PAD_T + MH + 24 + LEG_H

FONT = "C:/Windows/Fonts/segoeui.ttf"
FONT_B = "C:/Windows/Fonts/segoeuib.ttf"
FONT_SB = "C:/Windows/Fonts/seguisb.ttf"


def font(path, size):
    return ImageFont.truetype(path, size)


F_TITLE = font(FONT_B, 40)
F_SUB = font(FONT, 22)
F_COORD = font(FONT_SB, 15)
F_TAG = font(FONT_B, 20)
F_PANEL_H = font(FONT_B, 24)
F_PANEL = font(FONT, 19)
F_PANEL_B = font(FONT_SB, 19)
F_LEG = font(FONT, 18)
F_SMALL = font(FONT_SB, 16)

BG = (24, 26, 32)
INK = (236, 238, 242)
MUTED = (160, 166, 178)
ACCENT = (255, 196, 64)


# ---------------------------------------------------------------- leitura do .md
def read_maps(md: Path):
    blocks, cur, lang = [], None, None
    for line in md.read_text(encoding="utf-8").split("\n"):
        s = line.strip()
        if s.startswith("```"):
            if cur is None:
                cur, lang = [], s[3:]
            else:
                blocks.append((lang, cur))
                cur = None
        elif cur is not None:
            cur.append(line)
    return [b for (l, b) in blocks if l == "" and len(b) == ROWS]


# ---------------------------------------------------------------- sprites
def load(name):
    return Image.open(SPR / f"{name}.png").convert("RGBA")


def frame(img, w, h, i, cols):
    x, y = (i % cols) * w, (i // cols) * h
    return img.crop((x, y, x + w, y + h))


def up(img, k=S):
    return img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.NEAREST)


sand = load("ground_sand")
rock = load("rock_top")
creep = load("creep_ground")
walls = load("walls")
METAL = walls.crop((0, 0, 32, 32))
GATE = walls.crop((128, 24, 160, 56))
BRICK = walls.crop((128, 0, 160, 16))

SPRITES = {
    "N": up(frame(load("nest"), 56, 48, 0, 2)),
    "H": up(frame(load("heart"), 96, 80, 0, 2)),
    "F": up(frame(load("flower"), 20, 20, 1, 2), S * 1.6),
    "s": up(frame(load("soldier"), 32, 40, 0, 5)),
    "b": up(frame(load("bug"), 42, 42, 0, 4)),
    "M": up(frame(load("mother"), 72, 72, 0, 2)),
    "S": up(load("relay")),
    "G": up(load("generator")),
}
_tb = load("turret_base")
_tg = load("turret_gun")
_t = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
_t.alpha_composite(_tb, (2, 2))
_t.alpha_composite(_tg, (14, 12))
SPRITES["T"] = up(_t)
pk = load("pickups")
for i, ch in enumerate("123456"):
    SPRITES[ch] = up(frame(pk, 37, 37, i, 6), S * 0.95)

PICKUP_NAMES = {"1": "Reforço", "2": "Ataque aéreo", "3": "Blindado", "4": "Lança-chamas", "5": "Plasma", "6": "Granadas"}


# ---------------------------------------------------------------- terreno
def tile_of(tex, x, y, size=T):
    ox, oy = (x * size) % tex.width, (y * size) % tex.height
    return tex.crop((ox, oy, ox + size, oy + size))


def tint(img, rgb, k):
    over = Image.new("RGBA", img.size, rgb + (255,))
    out = Image.blend(img, over, k)
    out.putalpha(img.getchannel("A"))
    return out


def build_ground(m, theme):
    """Terreno em escala do jogo (32 px), ampliado depois."""
    g = Image.new("RGBA", (COLS * T, ROWS * T))
    rnd = random.Random(7)
    for y in range(ROWS):
        for x in range(COLS):
            g.alpha_composite(tile_of(sand, x, y), (x * T, y * T))
    if theme == "swamp":
        g = tint(g, (90, 120, 60), 0.18)
    if theme == "canyon":
        g = tint(g, (200, 110, 70), 0.10)
    d = ImageDraw.Draw(g)
    for y in range(ROWS):
        for x in range(COLS):
            ch = m[y][x]
            px, py = x * T, y * T
            box = (px, py, px + T - 1, py + T - 1)
            if ch == ",":
                g.alpha_composite(tint(tile_of(sand, x + 3, y + 5), (120, 80, 40), 0.25), (px, py))
            elif ch == ":":
                g.alpha_composite(tint(tile_of(sand, x, y), (255, 240, 210), 0.35), (px, py))
                for _ in range(3):
                    rx, ry = px + rnd.randint(4, 27), py + rnd.randint(4, 27)
                    d.ellipse((rx, ry, rx + 2, ry + 1), fill=(150, 120, 80, 160))
            elif ch == "_":
                g.alpha_composite(METAL, (px, py))
            elif ch in "fF":
                g.alpha_composite(tint(tile_of(creep, x, y), (110, 60, 140), 0.25), (px, py))
            elif ch == "x":
                for _ in range(5):
                    rx, ry = px + rnd.randint(3, 25), py + rnd.randint(3, 25)
                    r = rnd.randint(2, 5)
                    d.polygon([(rx, ry + r), (rx + r, ry), (rx + 2 * r, ry + r), (rx + r, ry + 2 * r)],
                              fill=(110, 100, 92, 255), outline=(60, 52, 46, 255))
            elif ch == "~":
                c = (70, 200, 60, 255)
                d.rectangle(box, fill=c)
                for _ in range(3):
                    rx, ry = px + rnd.randint(3, 24), py + rnd.randint(3, 24)
                    d.ellipse((rx, ry, rx + 5, ry + 4), fill=(170, 255, 120, 255))
            elif ch == "#":
                g.alpha_composite(tile_of(rock, x, y), (px, py))
            elif ch == "^":
                g.alpha_composite(tint(tile_of(creep, x + 2, y), (90, 40, 120), 0.4), (px, py))
    # bordas: ácido com margem escura, rocha com paredão na face sul
    for y in range(ROWS):
        for x in range(COLS):
            ch = m[y][x]
            px, py = x * T, y * T
            if ch == "~":
                for dx, dy, edge in ((0, -1, "n"), (0, 1, "s"), (-1, 0, "w"), (1, 0, "e")):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < COLS and 0 <= ny < ROWS and m[ny][nx] != "~":
                        if edge == "n": d.line((px, py, px + T, py), fill=(30, 90, 30, 255), width=2)
                        if edge == "s": d.line((px, py + T - 1, px + T, py + T - 1), fill=(30, 90, 30, 255), width=2)
                        if edge == "w": d.line((px, py, px, py + T), fill=(30, 90, 30, 255), width=2)
                        if edge == "e": d.line((px + T - 1, py, px + T - 1, py + T), fill=(30, 90, 30, 255), width=2)
            if ch == "#":
                below = m[y + 1][x] if y + 1 < ROWS else "#"
                if below != "#":
                    d.rectangle((px, py + 20, px + T - 1, py + T - 1), fill=(150, 92, 50, 255))
                    for k in range(0, T, 8):
                        d.arc((px + k - 2, py + 22, px + k + 8, py + 34), 180, 360, fill=(110, 62, 32, 255))
                for dx, dy in ((-1, 0), (1, 0), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < COLS and 0 <= ny < ROWS and m[ny][nx] != "#":
                        if dx == -1: d.line((px, py, px, py + T), fill=(70, 60, 52, 255), width=2)
                        if dx == 1: d.line((px + T - 1, py, px + T - 1, py + T), fill=(70, 60, 52, 255), width=2)
                        if dy == -1: d.line((px, py, px + T, py), fill=(70, 60, 52, 255), width=2)
            if ch == "^":
                cx = px + 16
                for i, (ox, hgt) in enumerate(((-9, 20), (0, 28), (8, 17))):
                    d.polygon([(cx + ox - 5, py + 30), (cx + ox, py + 30 - hgt), (cx + ox + 5, py + 30)],
                              fill=(120, 60, 160, 255), outline=(50, 20, 70, 255))
                    d.line((cx + ox, py + 30 - hgt + 3, cx + ox, py + 26), fill=(230, 100, 210, 255))
    return g


def draw_structures(img, m):
    """Muros e portões (já na escala final)."""
    d = ImageDraw.Draw(img)
    brick = up(BRICK)
    gate = up(GATE)
    for y in range(ROWS):
        for x in range(COLS):
            ch = m[y][x]
            px, py = PAD_L + x * TS, PAD_T + y * TS
            if ch == "=":
                d.rectangle((px, py, px + TS - 1, py + TS - 1), fill=(120, 112, 100))
                img.alpha_composite(brick, (px, py + TS - brick.height))
                d.rectangle((px, py, px + TS - 1, py + TS - brick.height - 1), fill=(168, 158, 140))
                d.rectangle((px, py, px + TS - 1, py + TS - 1), outline=(40, 36, 32), width=2)
            elif ch == "+":
                img.alpha_composite(gate.resize((TS, TS), Image.NEAREST), (px, py))
                d.rectangle((px, py, px + TS - 1, py + TS - 1), outline=(40, 36, 32), width=2)


def shadow_of(spr):
    a = spr.getchannel("A").point(lambda v: 90 if v > 0 else 0)
    sh = Image.new("RGBA", spr.size, (0, 0, 0, 0))
    sh.putalpha(a)
    return sh.filter(ImageFilter.GaussianBlur(2))


def draw_entities(img, m):
    items = []
    for y in range(ROWS):
        for x in range(COLS):
            ch = m[y][x]
            if ch in SPRITES:
                items.append((y, x, ch))
    items.sort()  # y-sort
    for y, x, ch in items:
        spr = SPRITES[ch]
        cx = PAD_L + x * TS + TS // 2
        base = PAD_T + y * TS + TS - 4
        if ch in "123456F":
            base = PAD_T + y * TS + TS // 2 + spr.height // 2
        px, py = cx - spr.width // 2, base - spr.height
        if ch not in "123456":
            img.alpha_composite(shadow_of(spr), (px + 4, py + 3))
        if ch in "123456":
            d = ImageDraw.Draw(img)
            r = TS // 2 + 2
            d.ellipse((cx - r, PAD_T + y * TS + TS // 2 - r, cx + r, PAD_T + y * TS + TS // 2 + r),
                      outline=(255, 230, 120), width=3)
        img.alpha_composite(spr, (px, py))
        if ch == "C":
            pass


def draw_landing(img, m):
    d = ImageDraw.Draw(img)
    for y in range(ROWS):
        for x in range(COLS):
            if m[y][x] == "C":
                cx, cy = PAD_L + x * TS + TS // 2, PAD_T + y * TS + TS // 2
                r = int(TS * 0.9)
                d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(80, 200, 255), width=4)
                d.ellipse((cx - r + 8, cy - r + 8, cx + r - 8, cy + r - 8), outline=(80, 200, 255), width=2)
                d.text((cx, cy), "C", font=F_TAG, fill=(80, 200, 255), anchor="mm", stroke_width=3,
                       stroke_fill=(10, 20, 30))
            if m[y][x] == "E":
                cx, cy = PAD_L + x * TS + TS // 2, PAD_T + y * TS + TS // 2
                r = int(TS * 0.8)
                d.rectangle((cx - r, cy - r, cx + r, cy + r), outline=(90, 255, 140), width=4)
                d.text((cx, cy), "E", font=F_TAG, fill=(90, 255, 140), anchor="mm", stroke_width=3,
                       stroke_fill=(10, 30, 10))


# ---------------------------------------------------------------- sobreposições
def tile_center(x, y):
    return PAD_L + x * TS + TS // 2, PAD_T + y * TS + TS // 2


def arrow(d, p0, p1, color, width=6, head=18):
    d.line((p0, p1), fill=color, width=width)
    ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    a1 = (p1[0] - head * math.cos(ang - 0.45), p1[1] - head * math.sin(ang - 0.45))
    a2 = (p1[0] - head * math.cos(ang + 0.45), p1[1] - head * math.sin(ang + 0.45))
    d.polygon([p1, a1, a2], fill=color)


def horde_arrows(img, edges):
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    red = (255, 70, 60, 230)
    x0, y0, x1, y1 = PAD_L, PAD_T, PAD_L + MW, PAD_T + MH
    spots = {
        "n": [((x0 + MW * f, y0 - 2), (x0 + MW * f, y0 + 70)) for f in (0.22, 0.5, 0.78)],
        "s": [((x0 + MW * f, y1 + 2), (x0 + MW * f, y1 - 70)) for f in (0.22, 0.5, 0.78)],
        "w": [((x0 - 2, y0 + MH * f), (x0 + 74, y0 + MH * f)) for f in (0.3, 0.7)],
        "e": [((x1 + 2, y0 + MH * f), (x1 - 74, y0 + MH * f)) for f in (0.3, 0.7)],
    }
    for e in edges:
        for p0, p1 in spots[e]:
            arrow(d, p0, p1, red, width=7, head=20)
    img.alpha_composite(ov)


def route(img, pts, color=(255, 255, 255, 235)):
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    P = [tile_center(*p) for p in pts]
    for i in range(len(P) - 1):
        a, b = P[i], P[i + 1]
        dist = math.dist(a, b)
        n = max(1, int(dist // 22))
        for k in range(n):
            if k % 2 == 0:
                t0, t1 = k / n, min(1, (k + 1) / n)
                d.line(((a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0),
                        (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)), fill=(0, 0, 0, 160), width=9)
                d.line(((a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0),
                        (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)), fill=color, width=5)
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        tip = (mid[0] + 10 * math.cos(ang), mid[1] + 10 * math.sin(ang))
        arrow(d, (mid[0] - 6 * math.cos(ang), mid[1] - 6 * math.sin(ang)), tip, color, width=1, head=20)
    img.alpha_composite(ov)


def zone(img, x0, y0, x1, y1, color, label, right=False):
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    a = (PAD_L + x0 * TS - 6, PAD_T + y0 * TS - 6)
    b = (PAD_L + (x1 + 1) * TS + 6, PAD_T + (y1 + 1) * TS + 6)
    d.rounded_rectangle((a, b), radius=12, outline=color + (255,), width=4)
    tw = d.textlength(label, font=F_SMALL)
    lx = b[0] - 20 - tw if right else a[0] + 8
    d.rounded_rectangle((lx, b[1] - 13, lx + 12 + tw, b[1] + 13), radius=6, fill=(20, 22, 28, 235),
                        outline=color + (255,), width=2)
    d.text((lx + 6, b[1]), label, font=F_SMALL, fill=color + (255,), anchor="lm")
    img.alpha_composite(ov)


def tags(img, notes):
    d = ImageDraw.Draw(img)
    for i, (x, y, _txt, off) in enumerate(notes, 1):
        cx, cy = tile_center(x, y)
        tx, ty = cx + off[0] * TS, cy + off[1] * TS
        if off != (0, 0):
            L = math.hypot(tx - cx, ty - cy)
            sx, sy = cx + (tx - cx) / L * TS * 0.62, cy + (ty - cy) / L * TS * 0.62
            d.line((sx, sy, tx, ty), fill=(20, 20, 20), width=5)
            d.line((sx, sy, tx, ty), fill=ACCENT, width=2)
        r = 15
        d.ellipse((tx - r, ty - r, tx + r, ty + r), fill=(20, 22, 28), outline=ACCENT, width=3)
        d.text((tx, ty + 1), str(i), font=F_TAG if i < 10 else F_SMALL, fill=ACCENT, anchor="mm")


def grid_and_rulers(img):
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for x in range(COLS + 1):
        X = PAD_L + x * TS
        d.line((X, PAD_T, X, PAD_T + MH), fill=(0, 0, 0, 40 if x % 5 else 90), width=1)
    for y in range(ROWS + 1):
        Y = PAD_T + y * TS
        d.line((PAD_L, Y, PAD_L + MW, Y), fill=(0, 0, 0, 40 if y % 5 else 90), width=1)
    img.alpha_composite(ov)
    d = ImageDraw.Draw(img)
    for x in range(COLS):
        d.text((PAD_L + x * TS + TS // 2, PAD_T - 14), str(x), font=F_COORD,
               fill=INK if x % 5 == 0 else MUTED, anchor="mm")
    for y in range(ROWS):
        d.text((PAD_L - 10, PAD_T + y * TS + TS // 2), str(y), font=F_COORD,
               fill=INK if y % 5 == 0 else MUTED, anchor="rm")


def wrap(d, text, fnt, width):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=fnt) <= width:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def panel(img, title, notes, extra):
    d = ImageDraw.Draw(img)
    x0 = PAD_L + MW + 24
    y = PAD_T
    d.text((x0, y), title, font=F_PANEL_H, fill=INK)
    y += 40
    for i, (x, yy, txt, _off) in enumerate(notes, 1):
        r = 14
        d.ellipse((x0, y + 2, x0 + 2 * r, y + 2 + 2 * r), fill=(20, 22, 28), outline=ACCENT, width=3)
        d.text((x0 + r, y + r + 3), str(i), font=F_SMALL, fill=ACCENT, anchor="mm")
        lines = wrap(d, txt + f"  ({x},{yy})", F_PANEL, PANEL - 50)
        for j, ln in enumerate(lines):
            d.text((x0 + 40, y + 4 + j * 25), ln, font=F_PANEL, fill=INK)
        y += max(34, 25 * len(lines) + 9)
    y += 8
    for ln in extra:
        color, txt = ln
        for j, w in enumerate(wrap(d, txt, F_PANEL_B, PANEL - 10)):
            d.text((x0, y), w, font=F_PANEL_B, fill=color)
            y += 25
        y += 6


def legend(img, m):
    d = ImageDraw.Draw(img)
    y0 = PAD_T + MH + 34
    d.text((PAD_L, y0), "LEGENDA", font=F_PANEL_H, fill=INK)
    present = set("".join(m))
    entries = []

    def sw(fn, label):
        entries.append((fn, label))

    def tile_sw(ch):
        def f(x, y):
            sub = build_ground([ch * COLS] * ROWS, "desert").crop((0, 0, T, T))
            img.alpha_composite(up(sub), (x, y))
            if ch in "=+":
                pass
        return f

    for ch, label in ((".", "chão"), (":", "trilha / estrada"), ("_", "piso metálico"), ("f", "solo fértil"),
                      ("#", "rocha (bloqueia tudo)"), ("^", "formação alienígena"), ("~", "ácido (tiro passa)"),
                      ("x", "escombros")):
        if ch in present or ch == ".":
            sw(tile_sw(ch), label)
    if "=" in present:
        def fw(x, y):
            d.rectangle((x, y, x + TS - 1, y + TS - 1), fill=(168, 158, 140), outline=(40, 36, 32), width=2)
            b = up(BRICK)
            img.alpha_composite(b, (x, y + TS - b.height))
        sw(fw, "muro / barricada (40 PV)")
    if "+" in present:
        sw(lambda x, y: img.alpha_composite(up(GATE).resize((TS, TS), Image.NEAREST), (x, y)),
           "portão (humano passa)")
    names = {"N": "ninho", "F": "flor (vira matriarca)", "s": "soldado aliado", "S": "relé / antena",
             "T": "metralhadora de ponto", "G": "gerador / transporte", "H": "coração", "b": "aracnídeo",
             "M": "matriarca"}
    for ch, label in names.items():
        if ch in present:
            spr = SPRITES[ch]
            k = min(1.0, (TS + 6) / spr.height, (TS + 30) / spr.width)
            small = spr.resize((max(1, int(spr.width * k)), max(1, int(spr.height * k))), Image.NEAREST)
            sw(lambda x, y, s=small: img.alpha_composite(s, (x + (TS - s.width) // 2, y + TS - s.height)), label)
    for ch in "123456":
        if ch in present:
            sw(lambda x, y, s=SPRITES[ch]: img.alpha_composite(s, (x + (TS - s.width) // 2, y + (TS - s.height) // 2)),
               "item: " + PICKUP_NAMES[ch])

    def fc(x, y):
        d.ellipse((x + 2, y + 2, x + TS - 2, y + TS - 2), outline=(80, 200, 255), width=3)
        d.text((x + TS // 2, y + TS // 2), "C", font=F_TAG, fill=(80, 200, 255), anchor="mm")
    sw(fc, "pouso (comandantes)")
    if "E" in present:
        def fe(x, y):
            d.rectangle((x + 4, y + 4, x + TS - 4, y + TS - 4), outline=(90, 255, 140), width=3)
            d.text((x + TS // 2, y + TS // 2), "E", font=F_TAG, fill=(90, 255, 140), anchor="mm")
        sw(fe, "chegada / extração")

    def fh(x, y):
        arrow(d, (x + 4, y + TS // 2), (x + TS - 2, y + TS // 2), (255, 70, 60), width=6, head=16)
    sw(fh, "borda de onde vêm hordas")

    col_w = 330
    per_col = 4
    for i, (fn, label) in enumerate(entries):
        cx = PAD_L + (i // per_col) * col_w
        cy = y0 + 40 + (i % per_col) * (TS + 2)
        fn(cx, cy)
        d.text((cx + TS + 12, cy + TS // 2), label, font=F_LEG, fill=INK, anchor="lm")


# ---------------------------------------------------------------- montagem
def render(m, theme, title, subtitle, notes, extra, edges, out, routes=(), zones=()):
    img = Image.new("RGBA", (W, H), BG + (255,))
    ground = build_ground(m, theme)
    img.alpha_composite(up(ground), (PAD_L, PAD_T))
    draw_structures(img, m)
    for z in zones:
        zone(img, *z)
    for r in routes:
        route(img, r)
    draw_landing(img, m)
    draw_entities(img, m)
    grid_and_rulers(img)
    horde_arrows(img, edges)
    tags(img, notes)
    d = ImageDraw.Draw(img)
    d.text((PAD_L, 18), title, font=F_TITLE, fill=INK)
    d.text((PAD_L + d.textlength(title, font=F_TITLE) + 24, 38), subtitle, font=F_SUB, fill=MUTED)
    d.rectangle((PAD_L - 2, PAD_T - 2, PAD_L + MW + 1, PAD_T + MH + 1), outline=(90, 96, 110), width=2)
    panel(img, "PONTOS IMPORTANTES", notes, extra)
    legend(img, m)
    img.convert("RGB").save(out, optimize=True)
    print("ok", out, img.size)


maps = read_maps(ROOT / "docs" / "ideias" / "NOVAS_FASES.md")
assert len(maps) == 3, len(maps)
A, B, C = maps

RED = (255, 110, 100)
GREEN = (140, 230, 140)
BLUE = (120, 200, 255)

render(
    A, "swamp", "Fase A · Brejo das Rainhas",
    "objetivo: destruir os 5 ninhos · tema swamp · clima dawn · entra depois da M1",
    [
        (20, 17, "Pouso com 4 soldados; a trilha sobe até a bacia", (-3, 0)),
        (19, 4, "Ninho central, dentro da bacia de ácido", (-3, -2)),
        (19, 6, "Flor colada no ninho central: arrancar primeiro", (2, 1)),
        (9, 3, "Ninho norte-oeste, com flor (4,3) ao lado", (0, 2)),
        (30, 3, "Ninho norte-leste, com flor (35,3) ao lado", (0, 2)),
        (2, 9, "Ninho oeste", (2, 1)),
        (37, 9, "Ninho leste", (-2, 1)),
        (19, 2, "Passarela norte: única entrada pelo topo da bacia", (3, 0)),
        (24, 17, "Granadas: caem por cima do ácido", (2, -1)),
        (8, 15, "Lança-chamas contra os filhotes", (0, 2)),
        (31, 15, "Plasma: atravessa e alcança ninho do outro lado do ácido", (0, 2)),
    ],
    [(GREEN, "Ácido bloqueia quem anda, mas não os tiros."),
     (MUTED, "7 flores abrem juntas (~28 s com bloom_rate 0,5). Cada uma tocada por um aracnídeo vira matriarca."),
     (RED, "Hordas leves pelo leste e oeste, só enquanto houver ninhos.")],
    "ew", OUT / "fase_a_brejo_das_rainhas.png",
)

road = [(2, 10), (9, 10), (9, 5), (17, 5), (17, 14), (27, 14), (27, 8), (37, 8)]
render(
    B, "canyon", "Fase B · Travessia Rubra",
    "objetivo novo escort: levar o transporte de G até E · tema canyon · clima afternoon · entra depois da M3",
    [
        (2, 10, "Transporte com o gerador (só anda com escolta)", (0, 2)),
        (2, 8, "Pouso com 4 soldados de escolta", (0, -3)),
        (13, 5, "Barricada 1, junto do ninho (13,3)", (0, -3)),
        (17, 11, "Barricada 2, no meio do corredor central", (-3, 0)),
        (27, 10, "Barricada 3, na subida final", (2, 0)),
        (37, 8, "Chegada: Linha de Trincheiras", (0, -3)),
        (5, 4, "Ninho do primeiro trecho", (0, -2)),
        (22, 16, "Ninho do trecho sul, 2 tiles da estrada", (0, 2)),
        (34, 5, "Ninho perto da chegada", (2, -2)),
        (22, 7, "Flor entre as duas pernas da estrada", (0, -3)),
        (35, 12, "Flor a 4 tiles da chegada", (2, 1)),
        (6, 12, "Granadas para a 1ª barricada", (0, 2)),
        (15, 7, "Reforço na primeira curva", (-2, 2)),
        (24, 6, "Plasma, fora da estrada (risco)", (2, -2)),
        (30, 9, "Blindado: escolta extra na reta final", (2, 2)),
    ],
    [(BLUE, "Linha tracejada branca = estrada do transporte (54 tiles, ~65 s sem paradas)."),
     (MUTED, "O transporte para sem humano a ~3,5 tiles, com inseto encostado ou diante de barricada."),
     (RED, "Hordas pelo norte e pelo sul até o fim; sem ninhos ficam mais leves.")],
    "ns", OUT / "fase_b_travessia_rubra.png", routes=[road],
)

render(
    C, "desert", "Fase C · Vigília das Antenas",
    "objetivo novo uplink: 3 antenas, 180 s com 2+ ligadas · clima night (novo) · entra depois da M5",
    [
        (19, 8, "Posto de comando com 6 soldados", (0, -3)),
        (7, 4, "Antena noroeste", (0, 2)),
        (32, 4, "Antena nordeste", (0, 2)),
        (20, 15, "Antena sul", (3, 1)),
        (5, 3, "Metralhadora do abrigo NO", (-2, -2)),
        (30, 3, "Metralhadora do abrigo NE", (-1, -2)),
        (18, 14, "Metralhadora do abrigo sul", (-3, 1)),
        (20, 2, "Ninho entre os abrigos do norte", (0, -2)),
        (2, 16, "Ninho sudoeste", (0, -2)),
        (37, 16, "Ninho sudeste", (0, -2)),
        (9, 12, "Flor no caminho NO-sul", (-2, 2)),
        (31, 12, "Flor no caminho NE-sul", (2, 2)),
        (11, 7, "Granadas, a caminho do NO", (-2, 2)),
        (30, 7, "Lança-chamas, a caminho do NE", (2, 2)),
        (24, 11, "Ataque aéreo, a caminho do sul", (2, 1)),
    ],
    [(BLUE, "Retângulos azuis = abrigos de sacos de areia, cada um com portão virado para o centro."),
     (MUTED, "Aracnídeo parado 3 s numa antena ligada a desliga; matriarca desliga na hora. Religar: 2 s parado."),
     (RED, "Hordas por todas as bordas, 2 grupos por onda; sem ninhos, 3 grupos.")],
    "nsew", OUT / "fase_c_vigilia_das_antenas.png",
    zones=[(4, 2, 10, 6, BLUE, "Abrigo NO"), (29, 2, 35, 6, BLUE, "Abrigo NE", True), (17, 13, 23, 17, BLUE, "Abrigo sul")],
)
