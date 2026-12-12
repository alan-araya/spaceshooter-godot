"""Sprites da fase F (Desembarque na Praia Ferrugem): lancha, aranha arqueira, poleiro, casamata da colmeia e
bandeira de avanço. A grade de quadros é o contrato de autoload/art.gd.

Uso: python -I tools/build_landing_assets.py [nomes]   (depois: godot --headless --path . --import)

Arte do Codex (prompts originais em art_src/codex/<nome>/prompt.md, com a folha de um asset do jogo como referência
de estilo: a sentinela para a arqueira, os ninhos para poleiro e casamata, os veículos para a lancha): se
art_src/codex/<nome>/<nome>_sheet.png existe, vira o sprite (recorte do magenta, redução e paleta pelo
tools/process_art.py, relevo pelo tools/build_normals.py). Sem a folha, cai no desenho por código abaixo (cada quadro
desenhado em 4× e reduzido com filtro BOX). A bandeira é sempre por código.
"""
import math
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(TOOLS))  # -I não põe a pasta do script no sys.path

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import build_normals as bn  # noqa: E402
import process_art as pa  # noqa: E402

ROOT = TOOLS.parent
OUT = ROOT / "assets" / "sprites"
SRC = ROOT / "art_src" / "codex"
K = 4  # supersampling


def sheet(w, h, frames, draw_fn, name):
    out = Image.new("RGBA", (w * frames, h), (0, 0, 0, 0))
    for f in range(frames):
        big = Image.new("RGBA", (w * K, h * K), (0, 0, 0, 0))
        d = ImageDraw.Draw(big)
        draw_fn(d, big, f, w * K, h * K)
        out.alpha_composite(big.resize((w, h), Image.BOX), (f * w, 0))
    out.save(OUT / f"{name}.png")
    print("ok", name, out.size)


def S(v):
    return v * K


def poly(d, pts, fill, outline=None, width=1):
    d.polygon([(S(x), S(y)) for x, y in pts], fill=fill, outline=outline, width=S(width) if outline else 0)


def ell(d, x0, y0, x1, y1, fill, outline=None, width=1):
    d.ellipse((S(x0), S(y0), S(x1), S(y1)), fill=fill, outline=outline, width=S(width) if outline else 0)


def line(d, pts, fill, width=1):
    d.line([(S(x), S(y)) for x, y in pts], fill=fill, width=S(width), joint="curve")


# ------------------------------------------------------------------ lancha (80×40, olhando para a direita)
def boat(d, img, f, W, H):
    hull = (92, 106, 118, 255)
    hull_d = (54, 64, 74, 255)
    deck = (70, 80, 88, 255)
    # espuma atrás (popa à esquerda)
    for k in range(4):
        ell(d, 0 + k * 2, 13 + k, 10 + k * 2, 27 - k, (225, 235, 240, 150 - k * 25))
    # casco
    poly(d, [(6, 6), (64, 6), (70, 10), (70, 30), (64, 34), (6, 34), (3, 30), (3, 10)], hull_d)
    poly(d, [(7, 8), (63, 8), (68, 11), (68, 29), (63, 32), (7, 32), (5, 29), (5, 11)], hull)
    # convés de carga
    poly(d, [(12, 11), (60, 11), (60, 29), (12, 29)], deck)
    for x in range(16, 60, 8):
        line(d, [(x, 12), (x, 28)], (60, 68, 74, 255), 1)
    # casa do piloto na popa
    poly(d, [(8, 13), (16, 13), (16, 27), (8, 27)], (120, 132, 140, 255), (40, 46, 52, 255), 1)
    ell(d, 10, 16, 14, 20, (150, 190, 210, 255))
    # número pintado
    line(d, [(30, 15), (34, 15), (34, 25), (30, 25), (30, 15)], (230, 226, 210, 255), 1)
    line(d, [(37, 15), (41, 15), (39, 25)], (230, 226, 210, 255), 1)
    # rampa na proa: fechada (quadro 0) ou baixada sobre a areia (quadro 1)
    if f == 0:
        poly(d, [(64, 7), (72, 10), (72, 30), (64, 33)], (110, 122, 132, 255), (40, 46, 52, 255), 1)
    else:
        poly(d, [(68, 10), (79, 8), (79, 32), (68, 30)], (120, 112, 96, 255), (50, 44, 36, 255), 1)
        for y in range(11, 31, 4):
            line(d, [(70, y), (78, y)], (90, 82, 70, 255), 1)


# ------------------------------------------------------------------ arqueira (48×48, olhando para a direita)
def archer(d, img, f, W, H):
    body = (122, 58, 34, 255)
    dark = (60, 26, 18, 255)
    light = (186, 104, 56, 255)
    # patas agachadas: 4 de cada lado, saindo do tórax, joelho alto e pé voltando para perto do corpo
    bx, by = 29, 24
    for side in (-1, 1):
        for off in (-55, -20, 15, 50):
            a = math.radians(90 * side - off * side)
            kx, ky = bx + math.cos(a) * 12, by + math.sin(a) * 12
            fa = a + math.radians(35 * side)
            fx, fy = kx + math.cos(fa) * 9, ky + math.sin(fa) * 9
            line(d, [(bx, by), (kx, ky), (fx, fy)], dark, 2)
            line(d, [(kx, ky), (fx, fy)], light, 1)
    # abdômen longo atrás (esquerda), listrado
    ell(d, 3, 16, 25, 32, dark)
    ell(d, 4, 17, 24, 31, body)
    for x in (8, 13, 18):
        line(d, [(x, 18), (x + 1, 30)], dark, 1)
    # tórax e cabeça
    ell(d, 22, 17, 36, 31, dark)
    ell(d, 23, 18, 35, 30, light)
    ell(d, 33, 19, 43, 29, dark)
    ell(d, 34, 20, 42, 28, body)
    # olhos
    for (ex, ey) in ((39, 21), (39, 25), (41, 23)):
        ell(d, ex - 1, ey - 1, ex + 1, ey + 1, (255, 220, 120, 255))
    # glândula de cuspe: apagada (0) ou brilhando antes da rajada (1)
    glow = (255, 150, 40, 255) if f == 1 else (150, 80, 40, 255)
    if f == 1:
        ell(d, 38, 17, 48, 31, (255, 160, 60, 90))
    ell(d, 41, 21, 46, 27, glow)


# ------------------------------------------------------------------ poleiro (56×56)
def perch(d, img, f, W, H):
    resin = (84, 52, 66, 255)
    resin_d = (44, 26, 36, 255)
    bone = (214, 200, 170, 255)
    # monte de resina com escoras de osso
    poly(d, [(4, 50), (10, 22), (22, 8), (36, 8), (48, 22), (53, 50)], resin_d)
    poly(d, [(7, 48), (12, 24), (23, 11), (35, 11), (46, 24), (50, 48)], resin)
    for (x0, y0, x1, y1) in ((10, 46, 18, 18), (46, 46, 38, 18), (28, 50, 28, 10)):
        line(d, [(x0, y0), (x1, y1)], bone, 3)
        line(d, [(x0 + 1, y0), (x1 + 1, y1)], (150, 136, 110, 255), 1)
    # aberturas de tiro (brilho laranja)
    for (cx, cy) in ((20, 28), (36, 28), (28, 38)):
        ell(d, cx - 5, cy - 3, cx + 5, cy + 3, (20, 10, 14, 255))
        ell(d, cx - 3, cy - 2, cx + 3, cy + 2, (255, 140, 50, 200 if f == 0 else 90))
    if f == 1:  # danificado: rachaduras e lascas
        for (a, b) in (((16, 14), (24, 30)), ((40, 16), (32, 34)), ((12, 40), (22, 46))):
            line(d, [a, b], (20, 10, 14, 255), 2)
        poly(d, [(36, 8), (44, 12), (40, 18)], (0, 0, 0, 0))


# ------------------------------------------------------------------ casamata da colmeia (112×96)
def bunker(d, img, f, W, H):
    plate = (96, 62, 58, 255)
    plate_d = (46, 26, 28, 255)
    plate_l = (150, 104, 88, 255)
    flesh = (170, 60, 110, 255)
    # base e cúpula de placas de quitina
    ell(d, 6, 40, 106, 94, plate_d)
    ell(d, 10, 18, 102, 88, plate_d)
    ell(d, 13, 21, 99, 85, plate)
    for k in range(5):
        a0 = 200 + k * 28
        cx, cy = 56, 54
        x0 = cx + math.cos(math.radians(a0)) * 30
        y0 = cy + math.sin(math.radians(a0)) * 22
        x1 = cx + math.cos(math.radians(a0)) * 44
        y1 = cy + math.sin(math.radians(a0)) * 32
        line(d, [(x0, y0), (x1, y1)], plate_d, 2)
    ell(d, 30, 28, 82, 60, plate_l)
    ell(d, 34, 31, 78, 57, plate)
    # seteiras (fendas com brilho)
    for (cx, cy) in ((28, 64), (56, 70), (84, 64)):
        poly(d, [(cx - 9, cy - 2), (cx + 9, cy - 2), (cx + 7, cy + 3), (cx - 7, cy + 3)], (16, 8, 10, 255))
        line(d, [(cx - 6, cy), (cx + 6, cy)], (255, 120, 60, 230), 1)
    # espinhos
    for (x, y, s) in ((18, 30, 1), (94, 30, -1), (56, 14, 0)):
        poly(d, [(x - 4, y + 6), (x + s * 6, y - 12), (x + 4, y + 6)], (200, 186, 156, 255), plate_d, 1)
    # coração pulsando no topo (quadro 0 vivo, 1 danificado)
    if f == 0:
        ell(d, 46, 34, 66, 50, flesh)
        ell(d, 50, 37, 58, 43, (230, 120, 170, 255))
    else:
        ell(d, 46, 34, 66, 50, (110, 40, 70, 255))
        for (a, b) in (((22, 40), (40, 66)), ((90, 42), (74, 70)), ((52, 24), (60, 46))):
            line(d, [a, b], (20, 10, 12, 255), 3)


# ------------------------------------------------------------------ bandeira (32×48)
def flag(d, img, f, W, H):
    ell(d, 5, 42, 17, 47, (60, 54, 48, 200))
    line(d, [(10, 44), (10, 4)], (70, 64, 58, 255), 2)
    ell(d, 8, 2, 12, 6, (200, 190, 160, 255))
    if f == 0:  # enrolada no mastro
        poly(d, [(11, 8), (15, 9), (14, 26), (11, 25)], (60, 150, 200, 255), (20, 60, 90, 255), 1)
    else:  # fincada e aberta
        poly(d, [(11, 6), (30, 10), (27, 16), (30, 22), (11, 20)], (80, 200, 255, 255), (20, 60, 90, 255), 1)
        line(d, [(14, 12), (24, 14)], (220, 245, 255, 255), 1)


# ------------------------------------------------------------------ arte do Codex
def normals(name, cols, radius=6.0, detail=3.5):
    img = np.array(Image.open(OUT / f"{name}.png").convert("RGBA")).astype(np.float64)
    H, W = img.shape[:2]
    fw = W // cols
    out = np.zeros((H, W, 3))
    out[..., 2] = 1.0
    for c in range(cols):
        out[:, c * fw:(c + 1) * fw] = bn.frame_normals(img[:, c * fw:(c + 1) * fw], radius, detail)
    Image.fromarray(bn.encode(out), "RGBA").save(OUT / f"{name}_n.png")


def _crop(sub):
    b = pa.bbox(sub[..., 3])
    return sub[b[1]:b[3], b[0]:b[2]]


def _split(a, n, axis):
    """n sprites lado a lado (axis=1) ou empilhados (axis=0): corta nos vãos vazios maiores."""
    occ = (a[..., 3].max(axis=0) if axis == 1 else a[..., 3].max(axis=1)) > 0.5
    L = len(occ)
    gaps, x = [], 0
    while x < L:
        if not occ[x]:
            x0 = x
            while x < L and not occ[x]:
                x += 1
            if x0 > 0 and x < L:
                gaps.append((x - x0, (x0 + x) // 2))
        x += 1
    cuts = sorted(c for _, c in sorted(gaps, reverse=True)[:n - 1])
    if len(cuts) < n - 1:
        cuts = [int(i * L / n) for i in range(1, n)]
    edges = [0] + cuts + [L]
    if axis == 1:
        return [_crop(a[:, edges[i]:edges[i + 1]]) for i in range(n)]
    return [_crop(a[edges[i]:edges[i + 1], :]) for i in range(n)]


def _canvas(crops, align_x="center", align_y="bottom"):
    W = max(c.shape[1] for c in crops)
    H = max(c.shape[0] for c in crops)
    out = []
    for c in crops:
        cv = np.zeros((H, W, 4), np.float32)
        y = H - c.shape[0] if align_y == "bottom" else (H - c.shape[0]) // 2
        x = 0 if align_x == "left" else (W - c.shape[1]) // 2
        cv[y:y + c.shape[0], x:x + c.shape[1]] = c
        out.append(cv)
    return out


def codex(name, frame, axis=1, align_x="center", align_y="bottom", anchor="center", colors=48, ref=1, trim=False):
    p = SRC / name / f"{name}_sheet.png"
    if not p.exists():
        return False
    a = pa.chroma_key(pa.load_rgba(p))
    crops = _split(a, 2, axis)
    if trim:  # quadro danificado com fumaça subindo: corta pela altura do inteiro (a fumaça é efeito do jogo)
        h0 = crops[0].shape[0]
        crops = [_crop(c[max(0, c.shape[0] - h0):]) for c in crops]
    fr = _canvas(crops, align_x, align_y)
    pa.save(pa.sheet(pa.build_frames(fr, frame, anchor=anchor, colors=colors, scale_from=fr[ref]), 2), name)
    normals(name, 2)
    return True


want = set(sys.argv[1:]) or {"boat", "archer", "perch", "bunker", "flag"}
# arqueira: olha para a direita (gira pelo ângulo); poleiro e casamata em 3/4, apoiados pela base; lancha com a
# popa no mesmo lugar nos dois quadros (a rampa baixada estica a proa para a direita)
if "archer" in want and not codex("archer", (56, 56), align_y="center"):
    sheet(48, 48, 2, archer, "archer")
if "perch" in want and not codex("perch", (56, 56), anchor="bottom", colors=40, trim=True):
    sheet(56, 56, 2, perch, "perch")
if "bunker" in want and not codex("bunker", (112, 96), anchor="bottom", trim=True):
    sheet(112, 96, 2, bunker, "bunker")
if "boat" in want and not codex("boat", (120, 48), axis=0, align_x="left", align_y="center", colors=40):
    sheet(80, 40, 2, boat, "boat")
if "flag" in want:
    sheet(32, 48, 2, flag, "flag")
