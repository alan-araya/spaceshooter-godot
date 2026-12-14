"""Planta baixa de uma fase planejada: imagem do mapa em escala, com legenda, pontos importantes numerados,
zonas, rotas e bordas das hordas.

Uso: python -I tools/render_plan.py <plano.md> [saída.png]

O plano (docs/ideias/*.md) traz dois blocos de código:
- ```mapa  : 20 linhas de 40 caracteres, sem números (a legenda de scripts/sim/missions.gd; caracteres novos
             da fase também valem: o mar, P poleiro, Q casamata, B bandeira, A arqueira);
- ```planta: JSON com titulo, subtitulo, tema, saida (nome do .png em docs/ideias/img/), pontos
             [[col, lin, texto, [dx, dy]]], notas [[cor, texto]], hordas ("nsew"), setas [[col, lin, "n|s|e|w"]],
             zonas [[c0, l0, c1, l1, cor, rótulo, (direita)]], rotas [[[col, lin], ...]] e, em mapas com
             rolagem, telas [[col, lin, rótulo]] (enquadramento da câmera, 40×20 casas, tracejado).
             Cores: azul, vermelho, verde, roxo, ambar, cinza.
             O mapa pode ter qualquer tamanho (rolagem): a imagem encolhe para caber.
Lê os sprites de assets/sprites (só leitura). Base: docs/ideias/img/render_plans_2.py (fases D e E)."""
import json
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

PLAN = Path(sys.argv[1]).resolve()
ROOT = Path(__file__).resolve().parent.parent
SPR = ROOT / "assets" / "sprites"
OUT = ROOT / "docs" / "ideias" / "img"
OUT.mkdir(parents=True, exist_ok=True)

def _map_rows(md: Path):
    """Linhas do primeiro bloco ```mapa do plano (o tamanho do mapa sai dele)."""
    cur = None
    for line in md.read_text(encoding="utf-8").split("\n"):
        st = line.strip()
        if st.startswith("```"):
            if cur is None and st[3:].strip() == "mapa":
                cur = []
            elif cur is not None:
                return [r.rstrip() for r in cur if r.strip()]
        elif cur is not None:
            cur.append(line)
    return []


_M0 = _map_rows(PLAN)
T = 32                    # tile do jogo
COLS, ROWS = (len(_M0[0]), len(_M0)) if _M0 else (40, 20)
# escala: a tela clássica (40×20) sai com 48 px por casa; mapas maiores (com rolagem) encolhem para caber
S = min(1.5, 2400.0 / (COLS * T), 1500.0 / (ROWS * T))
TS = int(T * S)           # tile na imagem (48 na tela clássica)
S = TS / T
MW, MH = COLS * TS, ROWS * TS
PAD_L, PAD_T = 44, 120    # coordenadas à esquerda; título + régua no topo
PANEL = 560               # painel lateral de rótulos
LEG_H = 340               # legenda de símbolos embaixo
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

_rb = load("robot")
_r = frame(_rb, 48, 48, 0, 2).copy()
_r.alpha_composite(frame(_rb, 48, 48, 1, 2), (0, -6))
SPRITES["R"] = up(_r)
_bug = frame(load("bug"), 42, 42, 0, 4).rotate(90, expand=True)
_bt = Image.blend(_bug, Image.new("RGBA", _bug.size, (90, 40, 110, 255)), 0.45)
_bt.putalpha(_bug.getchannel("A"))
SPRITES["D"] = up(ImageEnhance.Brightness(_bt).enhance(0.8), S * 1.15)
_k = Image.new("RGBA", (32, 40), (0, 0, 0, 0))
_kd = ImageDraw.Draw(_k)
_kd.rectangle((6, 30, 25, 37), fill=(110, 96, 80), outline=(40, 34, 28))
_kd.polygon([(16, 2), (24, 14), (20, 30), (12, 30), (8, 14)], fill=(110, 230, 255), outline=(20, 70, 110))
_kd.line((16, 4, 16, 28), fill=(220, 255, 255))
SPRITES["K"] = up(_k)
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


# --- desembarque: arqueira (aracnídeo alaranjado), poleiro (ninho escuro com a arqueira em cima), casamata
# (coração escurecido e maior) e bandeira de avanço (desenhada)
_arch = tint(frame(load("bug"), 42, 42, 0, 4), (235, 120, 40), 0.45)
SPRITES["A"] = up(_arch, S * 0.9)
_p = Image.new("RGBA", (56, 64), (0, 0, 0, 0))
_p.alpha_composite(tint(frame(load("nest"), 56, 48, 0, 2), (70, 50, 40), 0.45), (0, 16))
_p.alpha_composite(_arch.resize((34, 34), Image.NEAREST), (11, 0))
SPRITES["P"] = up(_p)
SPRITES["Q"] = up(tint(frame(load("heart"), 96, 80, 0, 2), (90, 60, 45), 0.4), S * 1.15)
_b = Image.new("RGBA", (32, 44), (0, 0, 0, 0))
_bd = ImageDraw.Draw(_b)
_bd.rectangle((5, 4, 7, 42), fill=(70, 64, 58))
_bd.polygon([(8, 4), (29, 9), (8, 16)], fill=(80, 200, 255), outline=(20, 60, 90))
_bd.ellipse((1, 38, 12, 43), fill=(60, 54, 48))
SPRITES["B"] = up(_b)
# com a arte final do desembarque no projeto, a planta usa ela (arqueira à frente do poleiro, como no jogo)
if (SPR / "archer.png").exists():
    SPRITES["A"] = up(frame(load("archer"), 56, 56, 0, 2).rotate(180), S * 0.8)
if (SPR / "perch.png").exists():
    _pp = Image.new("RGBA", (84, 56), (0, 0, 0, 0))
    _pp.alpha_composite(frame(load("perch"), 56, 56, 0, 2), (28, 0))
    _pp.alpha_composite(frame(load("archer"), 56, 56, 0, 2).rotate(180).resize((40, 40), Image.NEAREST), (0, 14))
    SPRITES["P"] = up(_pp)
if (SPR / "bunker.png").exists():
    SPRITES["Q"] = up(frame(load("bunker"), 112, 96, 0, 2), S * 0.95)


def floor_map(m):
    """Entidade vira o chão vizinho mais comum ('_' ou '.')."""
    out = []
    for y in range(ROWS):
        row = ""
        for x in range(COLS):
            ch = m[y][x]
            if ch in ENTITY:
                n = [m[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                     if 0 <= x + dx < COLS and 0 <= y + dy < ROWS]
                ch = "_" if n.count("_") >= 2 else "."
            row += ch
        out.append(row)
    return out


ENTITY = set("CsbMNHFSGET123456RDKPQBA")


def build_ground(m, theme):
    """Terreno em escala do jogo (32 px), ampliado depois."""
    m = floor_map(m)
    g = Image.new("RGBA", (COLS * T, ROWS * T))
    rnd = random.Random(7)
    for y in range(ROWS):
        for x in range(COLS):
            g.alpha_composite(tile_of(sand, x, y), (x * T, y * T))
    if theme == "swamp":
        g = tint(g, (90, 120, 60), 0.18)
    if theme == "canyon":
        g = tint(g, (200, 110, 70), 0.10)
    if theme == "cave":  # NOVO: chão de pedra escura
        g = tint(g, (34, 40, 62), 0.84)
    if theme == "temple":  # NOVO: areia clara com lajes
        g = tint(g, (215, 190, 150), 0.20)
    if theme == "beach":  # areia úmida, mais clara e acinzentada
        g = tint(g, (205, 190, 160), 0.30)
    d = ImageDraw.Draw(g)
    for y in range(ROWS):
        for x in range(COLS):
            ch = m[y][x]
            px, py = x * T, y * T
            box = (px, py, px + T - 1, py + T - 1)
            if ch == ",":
                if theme == "cave":  # veio de cristal no chão de pedra
                    for _ in range(3):
                        rx, ry = px + rnd.randint(3, 24), py + rnd.randint(3, 24)
                        d.line((rx, ry, rx + 5, ry + 4), fill=(120, 220, 255, 255), width=2)
                else:
                    g.alpha_composite(tint(tile_of(sand, x + 3, y + 5), (120, 80, 40), 0.25), (px, py))
            elif ch == ":":
                g.alpha_composite(tint(tile_of(sand, x, y), (255, 240, 210), 0.35), (px, py))
                for _ in range(3):
                    rx, ry = px + rnd.randint(4, 27), py + rnd.randint(4, 27)
                    d.ellipse((rx, ry, rx + 2, ry + 1), fill=(150, 120, 80, 160))
            elif ch == "_":
                if theme == "temple":
                    g.alpha_composite(tint(METAL, (190, 160, 120), 0.35), (px, py))
                else:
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
            elif ch == "o":  # mar: azul-acinzentado com ondas
                d.rectangle(box, fill=(46, 78, 104, 255))
                for _ in range(3):
                    rx, ry = px + rnd.randint(2, 20), py + rnd.randint(4, 26)
                    d.arc((rx, ry, rx + 10, ry + 5), 200, 340, fill=(120, 160, 185, 255), width=1)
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
            if ch == "o":  # espuma da arrebentação na beira
                if x + 1 < COLS and m[y][x + 1] != "o":
                    for k in range(0, T, 6):
                        d.ellipse((px + T - 7, py + k, px + T - 1, py + k + 6), fill=(225, 235, 240, 255))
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
            if ch == "=" and CUR_THEME == "beach":
                draw_hedgehog(d, px, py)
            elif ch == "=":
                d.rectangle((px, py, px + TS - 1, py + TS - 1), fill=(120, 112, 100))
                img.alpha_composite(brick, (px, py + TS - brick.height))
                d.rectangle((px, py, px + TS - 1, py + TS - brick.height - 1), fill=(168, 158, 140))
                d.rectangle((px, py, px + TS - 1, py + TS - 1), outline=(40, 36, 32), width=2)
            elif ch == "+":
                img.alpha_composite(gate.resize((TS, TS), Image.NEAREST), (px, py))
                d.rectangle((px, py, px + TS - 1, py + TS - 1), outline=(40, 36, 32), width=2)
            elif ch == "w":
                draw_web(d, px, py)


def draw_hedgehog(d, px, py, s=TS):
    """Ouriço de praia: duas vigas cruzadas enferrujadas (cobertura: o cuspe para nele)."""
    d.ellipse((px + 6, py + s - 12, px + s - 6, py + s - 2), fill=(120, 108, 88))
    for (a, b) in (((px + 6, py + 8), (px + s - 6, py + s - 8)), ((px + s - 6, py + 8), (px + 6, py + s - 8)),
                   ((px + s // 2, py + 4), (px + s // 2, py + s - 6))):
        d.line((a, b), fill=(40, 26, 18), width=9)
        d.line((a, b), fill=(150, 82, 44), width=5)


def draw_web(d, px, py, s=TS):
    """Teia: raios + espiral, branca, sobre o chão."""
    cx, cy = px + s / 2, py + s / 2
    d.rectangle((px, py, px + s - 1, py + s - 1), fill=(205, 200, 215))
    d.rectangle((px + 2, py + 2, px + s - 3, py + s - 3), fill=(120, 116, 135))
    for k in range(8):
        a = math.pi * k / 4
        d.line((cx, cy, cx + math.cos(a) * s * 0.7, cy + math.sin(a) * s * 0.7), fill=(245, 245, 250), width=2)
    for rr in (5, 10, 15, 20):
        pts = [(cx + math.cos(math.pi * k / 4) * rr, cy + math.sin(math.pi * k / 4) * rr) for k in range(9)]
        d.line(pts, fill=(235, 235, 245), width=1)
    d.rectangle((px, py, px + s - 1, py + s - 1), outline=(60, 50, 70), width=2)


def wake_rings(img, m, radius_tiles=4.0):
    """Alcance de despertar das aranhas dormentes (tracejado roxo)."""
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    r = radius_tiles * TS
    for y in range(ROWS):
        for x in range(COLS):
            if m[y][x] == "D":
                cx, cy = PAD_L + x * TS + TS // 2, PAD_T + y * TS + TS // 2
                d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(200, 80, 255, 16))
                for k in range(0, 360, 12):
                    d.arc((cx - r, cy - r, cx + r, cy + r), k, k + 6, fill=(220, 120, 255, 200), width=3)
    clip = Image.new("L", img.size, 0)
    ImageDraw.Draw(clip).rectangle((PAD_L, PAD_T, PAD_L + MW - 1, PAD_T + MH - 1), fill=255)
    a = ov.getchannel("A")
    ov.putalpha(Image.composite(a, Image.new("L", img.size, 0), clip))
    img.alpha_composite(ov)


def custom_arrows(img, arrows):
    """Setas de horda em pontos exatos: (coluna, linha, 'n'|'s'|'e'|'w')."""
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for x, y, side in arrows:
        cx, cy = PAD_L + x * TS + TS, PAD_T + y * TS + TS // 2
        if side == "n":
            p0, p1 = (cx, PAD_T - 2), (cx, PAD_T + 80)
        elif side == "s":
            p0, p1 = (cx, PAD_T + MH + 2), (cx, PAD_T + MH - 80)
        elif side == "w":
            p0, p1 = (PAD_L - 2, cy), (PAD_L + 80, cy)
        else:
            p0, p1 = (PAD_L + MW + 2, cy), (PAD_L + MW - 80, cy)
        arrow(d, p0, p1, (255, 70, 60, 235), width=8, head=22)
    img.alpha_composite(ov)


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
    step = 1 if TS >= 30 else 5  # mapa grande: régua de 5 em 5
    for x in range(0, COLS, step):
        d.text((PAD_L + x * TS + TS // 2, PAD_T - 14), str(x), font=F_COORD,
               fill=INK if x % 5 == 0 else MUTED, anchor="mm")
    for y in range(0, ROWS, step):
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
            sub = build_ground([ch * COLS] * ROWS, CUR_THEME).crop((0, 0, T, T))
            img.alpha_composite(up(sub), (x, y))
            if ch in "=+":
                pass
        return f

    for ch, label in ((".", "chão"), (":", "trilha / estrada"), ("_", "piso / lajes"), ("f", "solo fértil"),
                      ("#", "rocha (bloqueia tudo)"), ("^", "formação alienígena"), ("~", "ácido (tiro passa)"),
                      ("o", "mar (ninguém anda, tiro passa)"),
                      ("x", "escombros")):
        if ch in present or ch == ".":
            sw(tile_sw(ch), label)
    if "=" in present and CUR_THEME == "beach":
        sw(lambda x, y: draw_hedgehog(d, x, y), "ouriço (cobertura: o cuspe para)")
    elif "=" in present:
        def fw(x, y):
            d.rectangle((x, y, x + TS - 1, y + TS - 1), fill=(168, 158, 140), outline=(40, 36, 32), width=2)
            b = up(BRICK)
            img.alpha_composite(b, (x, y + TS - b.height))
        sw(fw, "muro / barricada (40 PV)")
    if "+" in present:
        sw(lambda x, y: img.alpha_composite(up(GATE).resize((TS, TS), Image.NEAREST), (x, y)),
           "portão (humano passa)")
    if "w" in present:
        sw(lambda x, y: draw_web(d, x, y), "teia (bloqueia humanos)")
    names = {"R": "tanque aliado (segue)", "D": "aranha dormente", "K": "cristal no altar", "N": "ninho", "F": "flor (vira matriarca)", "s": "soldado aliado", "S": "relé / antena",
             "T": "metralhadora de ponto", "G": "gerador / transporte", "H": "coração", "b": "aracnídeo",
             "M": "matriarca", "A": "aranha arqueira", "P": "poleiro (2 arqueiras)", "Q": "casamata (alvo)",
             "B": "bandeira de avanço"}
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
    per_col = 5
    for i, (fn, label) in enumerate(entries):
        cx = PAD_L + (i // per_col) * col_w
        cy = y0 + 40 + (i % per_col) * (TS + 2)
        fn(cx, cy)
        d.text((cx + TS + 12, cy + TS // 2), label, font=F_LEG, fill=INK, anchor="lm")


# ---------------------------------------------------------------- montagem
CUR_THEME = "desert"


def screens(img, telas, w=40, h=20):
    """Enquadramentos da câmera (mapas com rolagem): retângulo tracejado de w×h casas com rótulo no canto."""
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    col = (255, 255, 255, 210)
    for x, y, label in telas:
        x0, y0 = PAD_L + x * TS, PAD_T + y * TS
        x1, y1 = x0 + w * TS - 1, y0 + h * TS - 1
        for (a, b) in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
            L = math.dist(a, b)
            n = max(1, int(L // 14))
            for k in range(0, n, 2):
                t0, t1 = k / n, min(1.0, (k + 1) / n)
                d.line(((a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0),
                        (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)), fill=col, width=3)
        tw = d.textlength(label, font=F_SMALL)
        d.rounded_rectangle((x0 + 6, y0 + 6, x0 + 18 + tw, y0 + 32), radius=6, fill=(20, 22, 28, 220))
        d.text((x0 + 12, y0 + 19), label, font=F_SMALL, fill=col, anchor="lm")
    img.alpha_composite(ov)


def render(m, theme, title, subtitle, notes, extra, edges, out, routes=(), zones=(), arrows=(), telas=()):
    global CUR_THEME
    CUR_THEME = theme
    img = Image.new("RGBA", (W, H), BG + (255,))
    ground = build_ground(m, theme)
    img.alpha_composite(up(ground), (PAD_L, PAD_T))
    draw_structures(img, m)
    for z in zones:
        zone(img, *z)
    if telas:
        screens(img, telas)
    for r in routes:
        route(img, r)
    wake_rings(img, m)
    draw_landing(img, m)
    draw_entities(img, m)
    grid_and_rulers(img)
    horde_arrows(img, edges)
    custom_arrows(img, arrows)
    tags(img, notes)
    d = ImageDraw.Draw(img)
    d.text((PAD_L, 18), title, font=F_TITLE, fill=INK)
    sx = PAD_L + d.textlength(title, font=F_TITLE) + 24
    if sx + d.textlength(subtitle, font=F_SUB) > W - 20:  # imagem estreita (mapa vertical): subtítulo embaixo
        d.text((PAD_L, 72), subtitle, font=F_SUB, fill=MUTED)
    else:
        d.text((sx, 38), subtitle, font=F_SUB, fill=MUTED)
    d.rectangle((PAD_L - 2, PAD_T - 2, PAD_L + MW + 1, PAD_T + MH + 1), outline=(90, 96, 110), width=2)
    panel(img, "PONTOS IMPORTANTES", notes, extra)
    legend(img, m)
    img.convert("RGB").save(out, optimize=True)
    print("ok", out, img.size)




# ---------------------------------------------------------------- leitura do plano
COLORS = {"azul": (120, 200, 255), "vermelho": (255, 110, 100), "verde": (140, 230, 140), "roxo": (215, 140, 255),
          "ambar": ACCENT, "cinza": MUTED}


def read_block(md: Path, lang: str):
    out, cur, cl = [], None, None
    for line in md.read_text(encoding="utf-8").split("\n"):
        st = line.strip()
        if st.startswith("```"):
            if cur is None:
                cur, cl = [], st[3:].strip()
            else:
                if cl == lang:
                    out.append(cur)
                cur = None
        elif cur is not None:
            cur.append(line)
    return out


def main():
    maps = read_block(PLAN, "mapa")
    specs = read_block(PLAN, "planta")
    assert maps and specs, "o plano precisa de um bloco ```mapa e um bloco ```planta"
    m = [ln.rstrip() for ln in maps[0] if ln.strip()]
    assert len(m) == ROWS and all(len(r) == COLS for r in m), "todas as linhas do mapa precisam ter %d casas" % COLS
    sp = json.loads("\n".join(specs[0]))
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else OUT / sp["saida"]
    notes = [(int(x), int(y), str(t), tuple(off)) for x, y, t, off in sp.get("pontos", [])]
    extra = [(COLORS.get(c, INK), t) for c, t in sp.get("notas", [])]
    zones = []
    for z in sp.get("zonas", []):
        zones.append((z[0], z[1], z[2], z[3], COLORS.get(z[4], INK), z[5]) + ((True,) if len(z) > 6 and z[6] else ()))
    routes = [[tuple(p) for p in r] for r in sp.get("rotas", [])]
    arrows = [tuple(a) for a in sp.get("setas", [])]
    render(m, sp.get("tema", "desert"), sp["titulo"], sp.get("subtitulo", ""), notes, extra, sp.get("hordas", ""),
           out, routes=routes, zones=zones, arrows=arrows, telas=[tuple(t) for t in sp.get("telas", [])])


main()
