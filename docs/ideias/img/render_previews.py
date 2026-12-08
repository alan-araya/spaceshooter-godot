"""Prévia (aproximada, sem luz) das fases D e E montadas com os assets novos, para conferir emendas e leitura."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(sys.argv[1])
SPR = ROOT / "assets" / "sprites"
OUT = Path(sys.argv[2])
T = 32


def im(n):
    return Image.open(SPR / f"{n}.png").convert("RGBA")


def tile(tex, x, y):
    ox, oy = (x * T) % tex.width, (y * T) % tex.height
    return tex.crop((ox, oy, ox + T, oy + T))


def fr(img, w, h, i):
    return img.crop((i * w, 0, (i + 1) * w, h))


def read_maps(md):
    blocks, cur = [], None
    for line in md.read_text(encoding="utf-8").split("\n"):
        if line.strip().startswith("```"):
            if cur is None:
                cur = [] if line.strip() == "```" else "x"
            else:
                if cur != "x" and len(cur) == 20:
                    blocks.append(cur)
                cur = None
        elif cur not in (None, "x"):
            cur.append(line)
    return blocks


def scene(m, floor, vein, rock, cliff, outside=None, slab=None):
    W, H = 40 * T, 20 * T
    g = Image.new("RGBA", (W, H))
    for y in range(20):
        for x in range(40):
            ch = m[y][x]
            base = floor
            if outside is not None:  # dentro dos muros do templo: lajes; fora: areia
                base = slab if (x >= 18 and 1 <= y <= 18) else outside
            g.alpha_composite(tile(base, x, y), (x * T, y * T))
            if ch == "," and vein is not None and (outside is None or base is slab):
                g.alpha_composite(tile(vein, x, y), (x * T, y * T))
    d = ImageDraw.Draw(g)
    for y in range(20):
        for x in range(40):
            if m[y][x] != "#":
                continue
            below = m[y + 1][x] if y + 1 < 20 else "#"
            face = 0 if below == "#" else (22 if (y > 0 and m[y - 1][x] == "#") else 16)
            top = tile(rock, x, y).crop((0, 0, T, T - face))
            g.alpha_composite(top, (x * T, y * T))
            if face:
                c = cliff.crop(((x * T) % cliff.width, 0, (x * T) % cliff.width + T, min(cliff.height, face + 8)))
                g.alpha_composite(c, (x * T, y * T + T - face))
                d.line((x * T, y * T + T - face, x * T + T - 1, y * T + T - face), fill=(0, 0, 0, 120))
    return g


def put(g, spr, x, y, anchor="center", oy=0):
    cx, cy = x * T + T // 2, y * T + T // 2
    if anchor == "bottom":
        g.alpha_composite(spr, (cx - spr.width // 2, y * T + T - spr.height + oy))
    else:
        g.alpha_composite(spr, (cx - spr.width // 2, cy - spr.height // 2 + oy))


maps = read_maps(ROOT / "docs" / "ideias" / "NOVAS_FASES_2.md")
D, E = maps
web, sent, altar, cry = im("web"), im("sentinel"), im("altar"), im("crystal_cluster")
nest, heart, robot, soldier = im("nest"), im("heart"), im("robot"), im("soldier")
bags = im("sandbags")

# ---- D
g = scene(D, im("ground_cave"), im("ground_cave_vein"), im("rock_cave"), im("cliff_cave"))
k = 0
for y in range(20):
    for x in range(40):
        ch = D[y][x]
        if ch == "w":
            put(g, fr(web, 32, 32, (x + y) % 3 if x > 30 else 0), x, y)
        elif ch == "^":
            put(g, fr(cry, 32, 40, k % 3), x, y, "bottom")
            k += 1
for y in range(20):
    for x in range(40):
        ch = D[y][x]
        if ch == "N":
            put(g, fr(nest, 56, 48, 0), x, y, oy=-8)
        elif ch == "H":
            put(g, fr(heart, 96, 80, 0), x, y, oy=-14)
        elif ch == "R":
            put(g, fr(robot, 48, 48, 0), x, y)
        elif ch == "s":
            put(g, soldier.crop((0, 0, 32, 40)), x, y, "bottom")
g.resize((g.width * 2, g.height * 2), Image.NEAREST).crop((960, 0, 2560, 800)).save(OUT / "previa_fase_d.png")

# ---- E
sand = im("ground_sand")
g = scene(E, sand, im("ground_temple_vein"), im("rock_temple"), im("cliff_temple"), outside=sand, slab=im("ground_temple"))
for y in range(20):
    for x in range(40):
        ch = E[y][x]
        if ch == "w":
            put(g, fr(web, 32, 32, 0), x, y)
        elif ch == "D":
            put(g, fr(sent, 56, 56, 0 if x < 30 else 1), x, y)
        elif ch == "K":
            put(g, fr(altar, 48, 64, 0), x, y, "bottom")
        elif ch == "^" and x > 30:
            put(g, fr(cry, 32, 40, y % 3), x, y, "bottom")
        elif ch == "R":
            put(g, fr(robot, 48, 48, 0), x, y)
# um perímetro de sacos de exemplo em volta da extração (3 linhas)
for (x, y) in [(1, 13), (2, 13), (3, 13), (5, 15), (5, 16), (5, 17)]:
    top = bags.crop(((x * T) % 128, (y * T) % 128, (x * T) % 128 + T, (y * T) % 128 + T))
    g.alpha_composite(top, (x * T, y * T - 18))
    g.alpha_composite(bags.crop((128 + (x * T) % 96, 0, 128 + (x * T) % 96 + T, 18)), (x * T, y * T + T - 18))
g.resize((g.width * 2, g.height * 2), Image.NEAREST).crop((960, 0, 2560, 800)).save(OUT / "previa_fase_e.png")
print("ok")
